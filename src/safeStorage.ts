/**
 * 不会抛异常的 localStorage 读写。
 *
 * 浏览器屏蔽站点数据（Chrome「阻止所有 Cookie」、部分隐私模式）时，连访问
 * `localStorage` 这个属性都会抛 SecurityError，`typeof localStorage` 也挡不住 ——
 * 它同样要先走一遍 getter。主题、语言提示这类偏好记不住是小事，
 * 在渲染里抛出来让整页白屏是大事。
 */
export function safeGet(key: string): string | null {
  try {
    return window.localStorage.getItem(key)
  } catch {
    return null
  }
}

export function safeSet(key: string, value: string): void {
  try {
    window.localStorage.setItem(key, value)
  } catch {
    /* 存不下就只在本次会话里生效 */
  }
}
