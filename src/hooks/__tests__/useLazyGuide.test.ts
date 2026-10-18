/**
 * @vitest-environment jsdom
 *
 * 讲解按需加载：面板开之前不取、取到之前不渲染、失败交给兜底、换物种不串台。
 */
import { act, renderHook } from '@testing-library/react'
import { afterEach, describe, expect, it, vi } from 'vitest'
import type { Guide } from '../../data/types'
import { useLazyGuide } from '../useLazyGuide'

const guideOf = (id: string) => ({ lesson: [{ title: id, body: id }], quiz: [] }) as unknown as Guide

/** 手动决议的 loader：能断言「取到之前」那一刻的状态 */
function deferredLoader() {
  const pending = new Map<string, { resolve: (g: Guide | undefined) => void; reject: (e: Error) => void }>()
  const load = vi.fn(
    (id: string) =>
      new Promise<Guide | undefined>((resolve, reject) => {
        pending.set(id, { resolve, reject })
      }),
  )
  return { load, pending }
}

afterEach(() => {
  vi.useRealTimers()
})

describe('useLazyGuide', () => {
  it('面板没开就不为当前物种取讲解（预热除外）', () => {
    vi.useFakeTimers()
    const { load } = deferredLoader()
    const { result } = renderHook(() => useLazyGuide(load, 'ladybird', false))
    expect(result.current.ready).toBe(false)
    expect(load).not.toHaveBeenCalled()
  })

  it('取到之前 ready=false —— 不渲染面板，免得先闪一下「暂无内容」', async () => {
    const { load, pending } = deferredLoader()
    const { result } = renderHook(() => useLazyGuide(load, 'ladybird', true))
    expect(result.current.ready).toBe(false)
    await act(async () => pending.get('ladybird')!.resolve(guideOf('ladybird')))
    expect(result.current).toEqual({ ready: true, guide: guideOf('ladybird') })
  })

  it('取失败按「没有讲解」处理：照样 ready，让面板走自己的兜底文案', async () => {
    const { load, pending } = deferredLoader()
    const { result } = renderHook(() => useLazyGuide(load, 'ladybird', true))
    await act(async () => pending.get('ladybird')!.reject(new Error('chunk 404')))
    expect(result.current).toEqual({ ready: true, guide: undefined })
  })

  it('换物种后不沿用上一只的讲解，重新取', async () => {
    const { load, pending } = deferredLoader()
    const { result, rerender } = renderHook(({ id }) => useLazyGuide(load, id, true), {
      initialProps: { id: 'ladybird' },
    })
    await act(async () => pending.get('ladybird')!.resolve(guideOf('ladybird')))
    rerender({ id: 'honeybee' })
    expect(result.current.ready).toBe(false)
    await act(async () => pending.get('honeybee')!.resolve(guideOf('honeybee')))
    expect(result.current.guide).toEqual(guideOf('honeybee'))
  })

  it('迟到的旧结果不会盖掉新物种', async () => {
    const { load, pending } = deferredLoader()
    const { result, rerender } = renderHook(({ id }) => useLazyGuide(load, id, true), {
      initialProps: { id: 'ladybird' },
    })
    rerender({ id: 'honeybee' })
    await act(async () => pending.get('honeybee')!.resolve(guideOf('honeybee')))
    await act(async () => pending.get('ladybird')!.resolve(guideOf('ladybird')))
    expect(result.current.guide).toEqual(guideOf('honeybee'))
  })

  it('挂载后空闲时预取一次，之后不随物种重复预取', async () => {
    vi.useFakeTimers()
    const load = vi.fn(async (id: string) => guideOf(id))
    const { rerender } = renderHook(({ id }) => useLazyGuide(load, id, false), {
      initialProps: { id: 'ladybird' },
    })
    await act(async () => vi.advanceTimersByTime(5000))
    expect(load).toHaveBeenCalledTimes(1)
    rerender({ id: 'honeybee' })
    await act(async () => vi.advanceTimersByTime(5000))
    expect(load).toHaveBeenCalledTimes(1)
  })
})
