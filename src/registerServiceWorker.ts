/**
 * 本页地址加上已经加载过的同源产物。首次访问时它们先于 SW 接管就下完了，
 * SW 的 fetch 事件看不到，得由页面报给它补存（public/sw.js 的 warm）。
 * 之后在 SW 接管下加载的东西它自己会存，重复报上去也只是跳过。
 */
function loadedUrls(): string[] {
  const assets = performance
    .getEntriesByType('resource')
    .map((e) => e.name)
    .filter((u) => u.startsWith(`${location.origin}/assets/`) || u === `${location.origin}/theme-boot.js`)
  return [location.origin + location.pathname, ...assets]
}

/**
 * 注册离线缓存（public/sw.js）。
 *
 * 只在生产构建、且是安全来源（https 或本机预览）时注册：开发服务器的模块是
 * 实时转译的，被缓存住只会让人对着旧代码调试半天。
 */
export function registerServiceWorker(): void {
  if (!import.meta.env.PROD) return
  if (!('serviceWorker' in navigator)) return
  const secure = location.protocol === 'https:' || location.hostname === 'localhost'
  if (!secure) return
  // 等页面加载完再注册：别跟首屏抢带宽
  window.addEventListener('load', () => {
    navigator.serviceWorker
      .register('/sw.js')
      .then(() => navigator.serviceWorker.ready)
      .then((reg) => {
        const warm = () => reg.active?.postMessage({ type: 'warm', urls: loadedUrls() })
        warm()
        // 物种模型分包常常在 SW 接管前就发出、接管后才下完，第一次报的时候还不在
        // 资源清单里。过一会儿再报一次兜住它们；已经存过的 SW 会跳过，不会重复下载。
        window.setTimeout(warm, 8000)
      })
      .catch(() => {
        // 注册失败只是没有离线能力，站点照常可用，不打扰访客
      })
  })
}
