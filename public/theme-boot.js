// 主题引导：在首帧渲染前把 <html data-theme> 设好，双向消除主题闪变
// （默认浅色，选过深色的回深色）。CSP 定的是 script-src 'self' 且全站
// 无内联脚本 —— 所以这段必须是同源小文件、同步加载（放 <head> 里阻塞
// 解析正是目的：晚一步就闪）。App.tsx 挂载后接管同一份 localStorage 键。
document.documentElement.dataset.theme =
  (function () {
    try {
      return localStorage.getItem('iw-theme')
    } catch (e) {
      return null
    }
  })() === 'dark'
    ? 'dark'
    : 'light'

// 字体样式表异步切换：<head> 里的 Google Fonts 用 media="print" 旁路渲染，
// 加载完成后才切回 all。原先写在 onload="this.media='all'" 里，但内联事件
// 处理器同样被 CSP 拦下，样式表永远停在 print、网页字体从未生效。
// load 事件不冒泡但会经过捕获阶段，所以在 document 上挂捕获监听即可 ——
// 本脚本先于 <link> 执行，监听在它开始加载前就已就位，不存在漏接的竞态。
// 加载失败（大陆访客拿不到 fonts.googleapis.com）就保持 print，走系统兜底。
document.addEventListener(
  'load',
  function (e) {
    var el = e.target
    if (el && el.hasAttribute && el.hasAttribute('data-async-font')) el.media = 'all'
  },
  true,
)
