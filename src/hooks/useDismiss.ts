import { useEffect, useLayoutEffect, useRef } from 'react'

/** 当前锁住背景滚动的弹层数。按计数而不是「存旧值、还旧值」，见下方说明 */
let scrollLocks = 0

/**
 * 关掉弹层的通用行为：Esc 键 + 打开期间锁住背景滚动。图鉴、笔记、讲解三个弹层共用。
 *
 * 原先每个弹层各写一份「记下 body.overflow 旧值、卸载时还回去」。两个弹层一叠
 * （讲解开着时还能点顶栏开图鉴），后开的那个记下的旧值就是 'hidden'；再加上
 * onClose 是 App 里的内联箭头函数，effect 每次 App 重渲染都重跑一遍、反复改写
 * 「旧值」，最后两个都关掉时 body 停在 overflow:hidden —— 手机上整页再也滚不动，
 * 只能刷新。
 *
 * 现在用全局计数：第一个弹层打开时上锁，最后一个关掉时解锁。onClose 存进 ref，
 * effect 只在挂载/卸载时各跑一次，不随父组件重渲染反复上锁解锁。
 */
export function useDismiss(onClose: () => void): void {
  const close = useRef(onClose)
  useLayoutEffect(() => {
    close.current = onClose
  })

  useEffect(() => {
    const onKey = (e: KeyboardEvent) => {
      if (e.key === 'Escape') close.current()
    }
    document.addEventListener('keydown', onKey)
    if (scrollLocks++ === 0) document.body.style.overflow = 'hidden'
    return () => {
      document.removeEventListener('keydown', onKey)
      if (--scrollLocks === 0) document.body.style.overflow = ''
    }
  }, [])
}
