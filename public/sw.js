/**
 * 离线缓存（Service Worker）。
 *
 * 只做运行时缓存，不在安装时预取整站：全站产物约 2.6MB，大多数访客只看一两只虫，
 * 替他们把 63 个模型全下一遍是浪费流量。看过的物种、讲解、田野笔记页面离线照样能开。
 *
 * - 页面导航：网络优先。拿到就顺手存一份；断网时先给这一页的缓存，没有就给
 *   同语言下任意一张已缓存的物种壳页 —— 壳页之间只差 <head> 元信息，SPA 按
 *   地址栏自己选物种，所以「用瓢虫的壳开蜜蜂的地址」照样显示蜜蜂。
 * - /assets/*：带内容哈希、永不改名，缓存优先。
 * - 跨域请求（统计脚本、Google Fonts）一律不碰，交给浏览器默认行为。
 *
 * VERSION 由构建后脚本 scripts/stamp-sw.mjs 换成产物清单的哈希；新版本激活时
 * 删掉旧版本的缓存，缓存不会无限长大。HTML 走网络优先，所以发新版后在线访客
 * 立刻拿到新页面，不存在「被旧缓存困住」的问题。
 */
const VERSION = '__BUILD_VERSION__'
const PAGES = `pages-${VERSION}`
const ASSETS = `assets-${VERSION}`
/**
 * 不在 /assets/ 下、也没带哈希的同源小文件：首帧前加载的主题与字体引导脚本。
 * 网络优先、断网读缓存 —— 它改动时要立刻生效，但离线时少了它会闪一下错主题。
 */
const STATIC = new Set(['/theme-boot.js', '/font-boot.js'])
const OFFLINE_TEXT = {
  zh: '离线状态下这一页还没有缓存。联网后打开过的物种，下次断网也能看。',
  en: 'This page has not been cached for offline use yet. Species you open while online stay available offline.',
}

self.addEventListener('install', () => {
  self.skipWaiting()
})

self.addEventListener('activate', (event) => {
  event.waitUntil(
    (async () => {
      const keep = new Set([PAGES, ASSETS])
      for (const key of await caches.keys()) {
        if (!keep.has(key)) await caches.delete(key)
      }
      await self.clients.claim()
    })(),
  )
})

self.addEventListener('fetch', (event) => {
  const req = event.request
  if (req.method !== 'GET') return
  const url = new URL(req.url)
  if (url.origin !== self.location.origin) return

  if (req.mode === 'navigate') {
    event.respondWith(navigate(req, url))
  } else if (url.pathname.startsWith('/assets/')) {
    event.respondWith(cacheFirst(req))
  } else if (STATIC.has(url.pathname)) {
    event.respondWith(networkFirst(req))
  }
})

/**
 * 首次访问时这一页和它的首屏产物是在 SW 接管之前加载的，fetch 事件看不到它们。
 * 页面在 SW 就绪后把它们报上来（见 src/registerServiceWorker.ts），这里补存一份，
 * 否则第一次看的那只虫反而是断网后唯一打不开的。
 * 只收同源的本页地址和 /assets/ 产物，别的一概不理。
 */
self.addEventListener('message', (event) => {
  const data = event.data
  if (!data || data.type !== 'warm' || !Array.isArray(data.urls)) return
  event.waitUntil(warm(data.urls))
})

async function warm(urls) {
  const pages = await caches.open(PAGES)
  const assets = await caches.open(ASSETS)
  await Promise.all(
    urls.map(async (raw) => {
      let url
      try {
        url = new URL(raw, self.location.origin)
      } catch {
        return
      }
      if (url.origin !== self.location.origin) return
      const isAsset = url.pathname.startsWith('/assets/')
      const isShell = /^\/(en\/)?s\/[a-z0-9-]+\/$/.test(url.pathname)
      if (!isAsset && !isShell && !STATIC.has(url.pathname)) return
      const cache = isAsset ? assets : pages
      if (await cache.match(url.href, { ignoreVary: true })) return
      try {
        const res = await fetch(url.href)
        if (res.ok && res.type === 'basic') await cache.put(url.href, res)
      } catch {
        // 补存是锦上添花，取不到就算了
      }
    }),
  )
}

async function navigate(req, url) {
  const cache = await caches.open(PAGES)
  try {
    const res = await fetch(req)
    if (res.ok && res.type === 'basic') await cache.put(req, res.clone())
    return res
  } catch {
    const hit = await cache.match(req, { ignoreSearch: true, ignoreVary: true })
    if (hit) return hit
    const en = url.pathname.startsWith('/en/')
    const shell = await anyShell(cache, en ? '/en/s/' : '/s/')
    if (shell) return shell
    return new Response(OFFLINE_TEXT[en ? 'en' : 'zh'], {
      status: 503,
      headers: { 'Content-Type': 'text/plain; charset=utf-8' },
    })
  }
}

/** 同语言下任意一张已缓存的物种壳页（/s/<id>/ 或 /en/s/<id>/） */
async function anyShell(cache, prefix) {
  for (const key of await cache.keys()) {
    if (new URL(key.url).pathname.startsWith(prefix)) return cache.match(key)
  }
  return undefined
}

async function networkFirst(req) {
  const cache = await caches.open(PAGES)
  try {
    const res = await fetch(req)
    if (res.ok && res.type === 'basic') await cache.put(req, res.clone())
    return res
  } catch (err) {
    const hit = await cache.match(req, { ignoreVary: true })
    if (hit) return hit
    throw err
  }
}

/**
 * ignoreVary：页面以 crossorigin 方式取模块脚本，请求头带 Origin；补存（warm）时
 * SW 自己发的请求不带。服务器回 `Vary: Origin` 的话，严格比对就永远对不上，
 * 缓存里明明有却当作没有。产物文件名带内容哈希，同一地址内容不会变，忽略 Vary 安全。
 */
async function cacheFirst(req) {
  const cache = await caches.open(ASSETS)
  const hit = await cache.match(req, { ignoreVary: true })
  if (hit) return hit
  const res = await fetch(req)
  if (res.ok && res.type === 'basic') await cache.put(req, res.clone())
  return res
}
