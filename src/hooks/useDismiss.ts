import { useEffect, useLayoutEffect, useRef, type RefObject } from 'react'

/** 当前锁住背景滚动的弹层数。按计数而不是「存旧值、还旧值」，见下方说明 */
let scrollLocks = 0

const FOCUSABLE =
  'a[href], button:not([disabled]), input:not([disabled]), textarea:not([disabled]), select:not([disabled]), [tabindex]:not([tabindex="-1"])'

/**
 * 弹层的通用行为：Esc 关闭、打开期间锁住背景滚动、管好键盘焦点。
 * 图鉴、笔记、讲解三个弹层共用。
 *
 * 滚动锁按计数：原先每个弹层各自「记下 body.overflow 旧值、卸载时还回去」。
 * 两个弹层一叠（讲解开着时还能点顶栏开图鉴），后开的那个记下的旧值就是
 * 'hidden'；再加上 onClose 是 App 里的内联箭头函数，effect 每次重渲染都重跑、
 * 反复改写「旧值」，最后全关掉时 body 停在 overflow:hidden，手机上整页滚不动。
 * 现在第一个弹层打开时上锁，最后一个关掉时解锁；onClose 存进 ref，effect 只在
 * 挂载/卸载时各跑一次。
 *
 * 焦点（传了 dialog 才管）：
 * - 打开时把焦点移到弹层本身，读屏与键盘用户才知道「现在在弹层里」。移到容器
 *   而不是第一个输入框：手机上一开笔记就弹键盘太冒失。
 * - 关掉时把焦点还给打开它的那个按钮，不让键盘用户掉回页面顶端从头 Tab。
 * - modal 时 Tab 在弹层内循环。讲解弹层故意不是模态的（开着时台面照样能转），
 *   所以不困住焦点。
 */
export function useDismiss(
  onClose: () => void,
  options: { dialog?: RefObject<HTMLElement | null>; modal?: boolean } = {},
): void {
  const close = useRef(onClose)
  useLayoutEffect(() => {
    close.current = onClose
  })
  const { dialog, modal = false } = options

  useEffect(() => {
    const opener = document.activeElement instanceof HTMLElement ? document.activeElement : null
    dialog?.current?.focus({ preventScroll: true })

    const onKey = (e: KeyboardEvent) => {
      if (e.key === 'Escape') {
        close.current()
        return
      }
      const root = dialog?.current
      if (!modal || e.key !== 'Tab' || !root) return
      const items = [...root.querySelectorAll<HTMLElement>(FOCUSABLE)]
      if (items.length === 0) {
        e.preventDefault()
        root.focus()
        return
      }
      const first = items[0]
      const last = items[items.length - 1]
      const at = document.activeElement
      if (e.shiftKey && (at === first || at === root)) {
        e.preventDefault()
        last.focus()
      } else if (!e.shiftKey && (at === last || !root.contains(at))) {
        e.preventDefault()
        first.focus()
      }
    }
    document.addEventListener('keydown', onKey)
    if (scrollLocks++ === 0) document.body.style.overflow = 'hidden'
    return () => {
      document.removeEventListener('keydown', onKey)
      if (--scrollLocks === 0) document.body.style.overflow = ''
      if (dialog && opener?.isConnected) opener.focus({ preventScroll: true })
    }
    // dialog 是 ref 对象本身，挂载期间不会换；modal 也是静态配置
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [])
}
