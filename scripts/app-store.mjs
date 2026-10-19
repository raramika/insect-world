/**
 * App Store 上「昆虫世界」的数字 Apple ID（App Store Connect → App 信息 → Apple ID）。
 *
 * 填上之后，构建会给物种壳页和官网首页加 Smart App Banner：iPhone/iPad 的 Safari
 * 顶部出现「在 App 中打开」，已装 App 的访客点一下直接跳到同一只虫（壳页地址就是
 * Universal Link）。留空则不加横幅 —— App 还没上架时加了横幅只会显示一条打不开的空条。
 */
export const APP_STORE_ID = '6802111841'

/** Smart App Banner 的 meta 标签；没有 ID 时返回 null */
export function smartAppBannerTag(pageUrl) {
  if (!/^\d{6,12}$/.test(APP_STORE_ID)) return null
  return `<meta name="apple-itunes-app" content="app-id=${APP_STORE_ID}, app-argument=${pageUrl}" />`
}
