import { readFileSync } from 'node:fs'
import { runInNewContext } from 'node:vm'
import { describe, expect, it, vi } from 'vitest'

/**
 * public/sw.js 的路由行为。
 *
 * Service Worker 出错的代价是隐形的：缓存策略写反了，访客会被困在旧版本上，
 * 或者断网时看到浏览器的恐龙页，而开发者在线调试时一切正常。这里把真实的
 * sw.js 放进 vm 沙箱，配上内存版 caches / fetch，逐条验证路由。
 */

const ORIGIN = 'https://insect-world.xinghebit.com'
const SOURCE = readFileSync('public/sw.js', 'utf8')

/** vary：模拟服务器回了 `Vary: Origin` —— 真实 Cache API 不带 ignoreVary 时对不上 */
type Res = { ok: boolean; type: string; status?: number; body: string; vary?: boolean; clone: () => Res }
const res = (body: string, ok = true): Res => {
  const r: Res = { ok, type: 'basic', body, clone: () => r }
  return r
}
type Req = { method: string; url: string; mode: string }
const nav = (path: string): Req => ({ method: 'GET', url: ORIGIN + path, mode: 'navigate' })
const get = (url: string): Req => ({ method: 'GET', url, mode: 'cors' })

function setup(initial: Record<string, Record<string, Res>> = {}) {
  const stores = new Map<string, Map<string, Res>>(
    Object.entries(initial).map(([k, v]) => [k, new Map(Object.entries(v))]),
  )
  const strip = (u: string) => u.split('?')[0]
  const open = async (name: string) => {
    if (!stores.has(name)) stores.set(name, new Map())
    const m = stores.get(name)!
    // 真实的 Cache API 键既可以是 Request 也可以是 URL 字符串
    const key = (r: Req | string) => (typeof r === 'string' ? r : r.url)
    return {
      put: async (r: Req | string, v: Res) => void m.set(key(r), v),
      match: async (r: Req | string, opts?: { ignoreSearch?: boolean; ignoreVary?: boolean }) => {
        const ok = (v: Res | undefined) => (v && v.vary && !opts?.ignoreVary ? undefined : v)
        if (!opts?.ignoreSearch) return ok(m.get(key(r)))
        for (const [k, v] of m) if (strip(k) === strip(key(r))) return ok(v)
        return undefined
      },
      keys: async () => [...m.keys()].map((url) => ({ url, method: 'GET', mode: 'cors' })),
    }
  }
  const listeners: Record<string, (e: unknown) => void> = {}
  const fetchMock = vi.fn<(r: Req | string) => Promise<Res>>()
  const self = {
    location: new URL(ORIGIN + '/'),
    addEventListener: (type: string, fn: (e: unknown) => void) => void (listeners[type] = fn),
    skipWaiting: vi.fn(),
    clients: { claim: vi.fn(async () => {}) },
  }
  const caches = {
    open,
    keys: async () => [...stores.keys()],
    delete: async (k: string) => stores.delete(k),
  }
  class FakeResponse {
    constructor(
      public body: string,
      public init: { status: number },
    ) {}
  }
  runInNewContext(SOURCE, { self, caches, fetch: fetchMock, URL, Response: FakeResponse, Set })

  /** 派发一次 fetch 事件；SW 没接管就返回 undefined（交给浏览器默认处理） */
  const dispatch = async (req: Req) => {
    let out: Promise<unknown> | undefined
    listeners.fetch({ request: req, respondWith: (p: Promise<unknown>) => (out = p) })
    return out ? await out : undefined
  }
  /** 页面发来的补存消息，等 SW 处理完 */
  const message = async (data: unknown) => {
    let done: Promise<unknown> = Promise.resolve()
    listeners.message({ data, waitUntil: (p: Promise<unknown>) => (done = p) })
    await done
  }
  const version = /const VERSION = '([^']+)'/.exec(SOURCE)![1]
  return { stores, listeners, fetchMock, dispatch, message, PAGES: `pages-${version}`, ASSETS: `assets-${version}` }
}

const offline = (f: ReturnType<typeof setup>['fetchMock']) => f.mockRejectedValue(new TypeError('Failed to fetch'))

describe('Service Worker：页面导航（网络优先）', () => {
  it('在线时返回网络结果，并顺手存进缓存', async () => {
    const sw = setup()
    sw.fetchMock.mockResolvedValue(res('ladybird-online'))
    expect(await sw.dispatch(nav('/s/ladybird/'))).toMatchObject({ body: 'ladybird-online' })
    expect(sw.stores.get(sw.PAGES)!.get(ORIGIN + '/s/ladybird/')?.body).toBe('ladybird-online')
  })

  it('在线时即使有旧缓存也拿新的 —— 发新版后访客立刻看到', async () => {
    const sw = setup()
    sw.stores.set(sw.PAGES, new Map([[ORIGIN + '/s/ladybird/', res('old')]]))
    sw.fetchMock.mockResolvedValue(res('new'))
    expect(await sw.dispatch(nav('/s/ladybird/'))).toMatchObject({ body: 'new' })
  })

  it('断网时给这一页的缓存（带查询参数也认）', async () => {
    const sw = setup()
    sw.stores.set(sw.PAGES, new Map([[ORIGIN + '/s/ladybird/', res('ladybird-cached')]]))
    offline(sw.fetchMock)
    expect(await sw.dispatch(nav('/s/ladybird/?utm=x'))).toMatchObject({ body: 'ladybird-cached' })
  })

  it('断网且这一页没缓存：借同语言任一物种壳页，SPA 会按地址栏显示正确物种', async () => {
    const sw = setup()
    sw.stores.set(
      sw.PAGES,
      new Map([
        [ORIGIN + '/en/s/monarch-butterfly/', res('en-shell')],
        [ORIGIN + '/s/ladybird/', res('zh-shell')],
      ]),
    )
    offline(sw.fetchMock)
    expect(await sw.dispatch(nav('/s/honeybee/'))).toMatchObject({ body: 'zh-shell' })
    expect(await sw.dispatch(nav('/en/s/honeybee/'))).toMatchObject({ body: 'en-shell' })
  })

  it('断网且一张壳页都没有：给一句对应语言的说明，而不是浏览器的断网页', async () => {
    const sw = setup()
    offline(sw.fetchMock)
    const zh = (await sw.dispatch(nav('/s/honeybee/'))) as { body: string; init: { status: number } }
    expect(zh.init.status).toBe(503)
    expect(zh.body).toMatch(/离线/)
    const en = (await sw.dispatch(nav('/en/s/honeybee/'))) as { body: string }
    expect(en.body).toMatch(/offline/)
  })

  it('出错的响应不入缓存，免得断网时端出一张 404', async () => {
    const sw = setup()
    sw.fetchMock.mockResolvedValue(res('not found', false))
    await sw.dispatch(nav('/s/nope/'))
    expect(sw.stores.get(sw.PAGES)?.size ?? 0).toBe(0)
  })
})

describe('Service Worker：静态产物与其他请求', () => {
  it('/assets/* 缓存优先：第二次不再走网络', async () => {
    const sw = setup()
    sw.fetchMock.mockResolvedValue(res('chunk'))
    const url = ORIGIN + '/assets/ladybird-abc123.js'
    await sw.dispatch(get(url))
    offline(sw.fetchMock)
    expect(await sw.dispatch(get(url))).toMatchObject({ body: 'chunk' })
    expect(sw.fetchMock).toHaveBeenCalledTimes(1)
  })

  it('跨域请求（统计、字体）不接管', async () => {
    const sw = setup()
    expect(await sw.dispatch(get('https://analytics.fojin.app/script.js'))).toBeUndefined()
    expect(await sw.dispatch(get('https://fonts.gstatic.com/x.woff2'))).toBeUndefined()
  })

  it('主题引导脚本网络优先，断网读缓存（少了它离线会闪一下错主题）', async () => {
    const sw = setup()
    sw.fetchMock.mockResolvedValue(res('boot-v1'))
    await sw.dispatch(get(ORIGIN + '/theme-boot.js'))
    sw.fetchMock.mockResolvedValue(res('boot-v2'))
    expect(await sw.dispatch(get(ORIGIN + '/theme-boot.js'))).toMatchObject({ body: 'boot-v2' })
    offline(sw.fetchMock)
    expect(await sw.dispatch(get(ORIGIN + '/theme-boot.js'))).toMatchObject({ body: 'boot-v2' })
  })

  it('非 GET 与不在名单里的同源请求不接管', async () => {
    const sw = setup()
    expect(await sw.dispatch({ method: 'POST', url: ORIGIN + '/api', mode: 'cors' })).toBeUndefined()
    expect(await sw.dispatch(get(ORIGIN + '/og.png'))).toBeUndefined()
  })
})

describe('Service Worker：首访补存（SW 接管前已加载的东西）', () => {
  it('补存本页壳页与首屏产物，断网后第一次看的那只虫照样能开', async () => {
    const sw = setup()
    sw.fetchMock.mockImplementation(async (u) => res(`net:${typeof u === 'string' ? u : u.url}`))
    await sw.message({
      type: 'warm',
      urls: [ORIGIN + '/s/ladybird/', ORIGIN + '/assets/vendor-react-abc.js'],
    })
    offline(sw.fetchMock)
    expect(await sw.dispatch(nav('/s/ladybird/'))).toMatchObject({ body: `net:${ORIGIN}/s/ladybird/` })
    expect(await sw.dispatch(get(ORIGIN + '/assets/vendor-react-abc.js'))).toMatchObject({
      body: `net:${ORIGIN}/assets/vendor-react-abc.js`,
    })
  })

  it('服务器带 Vary: Origin 时补存的产物照样命中（页面的模块请求带 Origin，补存请求不带）', async () => {
    const sw = setup()
    sw.fetchMock.mockResolvedValue({ ...res('chunk'), vary: true, clone() { return this } })
    await sw.message({ type: 'warm', urls: [ORIGIN + '/assets/main-abc.js'] })
    offline(sw.fetchMock)
    expect(await sw.dispatch(get(ORIGIN + '/assets/main-abc.js'))).toMatchObject({ body: 'chunk' })
  })

  it('只收同源的物种壳页与 /assets/：外站地址、首页、乱写的字符串一概不取', async () => {
    const sw = setup()
    sw.fetchMock.mockResolvedValue(res('x'))
    await sw.message({
      type: 'warm',
      urls: ['https://evil.example/s/x/', ORIGIN + '/', ORIGIN + '/privacy/', 'http://[bad', 42],
    })
    expect(sw.fetchMock).not.toHaveBeenCalled()
  })

  it('已经在缓存里的不重复下载', async () => {
    const sw = setup()
    sw.stores.set(sw.ASSETS, new Map([[ORIGIN + '/assets/a.js', res('cached')]]))
    sw.fetchMock.mockResolvedValue(res('x'))
    await sw.message({ type: 'warm', urls: [ORIGIN + '/assets/a.js'] })
    expect(sw.fetchMock).not.toHaveBeenCalled()
  })

  it('别的消息格式不理', async () => {
    const sw = setup()
    await sw.message({ type: 'other', urls: [ORIGIN + '/assets/a.js'] })
    await sw.message(null)
    expect(sw.fetchMock).not.toHaveBeenCalled()
  })
})

describe('Service Worker：版本更替', () => {
  it('激活时删掉其他版本的缓存，只留本版本的两份', async () => {
    const sw = setup({ 'pages-old': {}, 'assets-old': {} })
    sw.stores.set(sw.PAGES, new Map())
    let done: Promise<unknown> = Promise.resolve()
    sw.listeners.activate({ waitUntil: (p: Promise<unknown>) => (done = p) })
    await done
    expect([...sw.stores.keys()].sort()).toEqual([sw.ASSETS, sw.PAGES].filter((k) => sw.stores.has(k)).sort())
    expect(sw.stores.has('pages-old')).toBe(false)
    expect(sw.stores.has('assets-old')).toBe(false)
  })

  it('源码里留着版本占位符，构建后脚本才有地方盖号', () => {
    expect(SOURCE).toContain("const VERSION = '__BUILD_VERSION__'")
  })
})
