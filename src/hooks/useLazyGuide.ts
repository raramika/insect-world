import { useEffect, useState } from 'react'
import type { Guide } from '../data/types'

type Loaded = { id: string; guide: Guide | undefined }

/**
 * 课程面板的讲解是按需拉取的分包。
 *
 * - 挂载后趁空闲预取一次：等用户点开时模块早已在缓存里，面板照样秒开。
 *   故意只跑一次、不跟着物种变 —— 模块一到手，所有物种的讲解都在里面。
 * - `open` 为真才真正去取当前物种；取到之前返回 `ready: false`，调用方不渲染
 *   面板，免得先闪一下「暂无内容」。
 * - 取失败（离线、chunk 404）按「没有讲解」处理，交给面板自己的兜底文案，
 *   不至于点了按钮毫无反应。
 */
export function useLazyGuide(
  loadGuide: (id: string) => Promise<Guide | undefined>,
  id: string,
  open: boolean,
): { ready: boolean; guide: Guide | undefined } {
  const [loaded, setLoaded] = useState<Loaded | null>(null)

  useEffect(() => {
    const warm = () => void loadGuide(id).catch(() => {})
    // Safari 直到较新版本才有 requestIdleCallback，没有就退回定时器
    if (typeof window.requestIdleCallback === 'function') {
      const h = window.requestIdleCallback(warm, { timeout: 4000 })
      return () => window.cancelIdleCallback(h)
    }
    const h = window.setTimeout(warm, 2000)
    return () => window.clearTimeout(h)
    // 只在挂载时预热一次，见上方注释
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [loadGuide])

  const ready = loaded?.id === id
  useEffect(() => {
    if (!open || ready) return
    let live = true
    loadGuide(id).then(
      (guide) => live && setLoaded({ id, guide }),
      () => live && setLoaded({ id, guide: undefined }),
    )
    return () => {
      live = false
    }
  }, [open, ready, id, loadGuide])

  return { ready, guide: ready ? loaded.guide : undefined }
}
