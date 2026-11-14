/**
 * @vitest-environment jsdom
 *
 * 一轮代码审计查出来的缺陷，各留一条回归测试。每条注释写的是原来的坏法。
 */
import { act, cleanup, fireEvent, render, renderHook, screen } from '@testing-library/react'
import { afterEach, describe, expect, it, vi } from 'vitest'
import { useDismiss } from '../hooks/useDismiss'
import { notesToMarkdown, parseNotes, useFieldNotes } from '../hooks/useFieldNotes'
import { safeGet, safeSet } from '../safeStorage'
import { renderZh } from '../i18n/testing'
import { NotesPanel } from '../components/NotesPanel'
import { Discovery } from '../components/Discovery'
import { INSECTS } from '../data/insects.zh'
import { getGuide } from '../data/guides.zh'

afterEach(() => {
  // 先还原 mock：屏蔽存储那条把 localStorage getter 换成了抛异常的版本
  vi.restoreAllMocks()
  cleanup()
  window.localStorage.clear()
  document.body.style.overflow = ''
})

function Overlay({ onClose }: { onClose: () => void }) {
  useDismiss(onClose)
  return null
}

describe('useDismiss：多个弹层叠开再关，背景滚动必须恢复', () => {
  it('后开先关、先开后关都能解锁（原先 body 会卡在 overflow:hidden，手机整页滚不动）', () => {
    const a = render(<Overlay onClose={() => {}} />)
    const b = render(<Overlay onClose={() => {}} />)
    expect(document.body.style.overflow).toBe('hidden')
    a.unmount()
    expect(document.body.style.overflow, '还有一个弹层开着').toBe('hidden')
    b.unmount()
    expect(document.body.style.overflow).toBe('')
  })

  it('父组件重渲染换了 onClose 也不反复上锁解锁；Esc 调的是最新的 onClose', () => {
    const first = vi.fn()
    const second = vi.fn()
    const view = render(<Overlay onClose={first} />)
    const other = render(<Overlay onClose={() => {}} />)
    view.rerender(<Overlay onClose={second} />)
    other.unmount()
    expect(document.body.style.overflow).toBe('hidden')
    fireEvent.keyDown(document, { key: 'Escape' })
    expect(first).not.toHaveBeenCalled()
    expect(second).toHaveBeenCalledTimes(1)
    view.unmount()
    expect(document.body.style.overflow).toBe('')
  })
})

describe('笔记面板：怎么关都先存草稿', () => {
  const insect = INSECTS[0]
  const mount = () => {
    const onWrite = vi.fn()
    const onClose = vi.fn()
    renderZh(
      <NotesPanel
        insect={insect}
        insects={INSECTS}
        notes={{}}
        onWrite={onWrite}
        onSelect={vi.fn()}
        onClose={onClose}
      />,
    )
    fireEvent.change(screen.getByRole('textbox'), { target: { value: '触角在动' } })
    return { onWrite, onClose }
  }

  it('按 Esc：先存后关（原先面板在失焦前就卸掉，笔记丢了）', () => {
    const { onWrite, onClose } = mount()
    fireEvent.keyDown(document, { key: 'Escape' })
    expect(onWrite).toHaveBeenCalledWith(insect.id, '触角在动')
    expect(onClose).toHaveBeenCalled()
  })

  it('点遮罩：同样先存', () => {
    const { onWrite } = mount()
    fireEvent.mouseDown(document.querySelector('[class*="backdrop"]')!)
    expect(onWrite).toHaveBeenCalledWith(insect.id, '触角在动')
  })
})

describe('useFieldNotes：别的标签页改了笔记要跟上', () => {
  it('收到 storage 事件就换成新内容，之后的写入不会把另一页的笔记覆盖掉', () => {
    const KEY = 'insect-world.field-notes.v1'
    const { result } = renderHook(() => useFieldNotes())
    const fromOtherTab = JSON.stringify({ mantis: { text: '另一页记的', at: 5 } })
    window.localStorage.setItem(KEY, fromOtherTab)
    act(() => {
      window.dispatchEvent(new StorageEvent('storage', { key: KEY, newValue: fromOtherTab }))
    })
    expect(result.current.notes.mantis?.text).toBe('另一页记的')
    act(() => result.current.write('ladybird', '这一页记的'))
    const saved = parseNotes(window.localStorage.getItem(KEY))
    expect(Object.keys(saved).sort()).toEqual(['ladybird', 'mantis'])
  })
})

describe('safeStorage：站点数据被屏蔽时不许抛', () => {
  it('访问 localStorage 本身就抛 SecurityError 时，读回 null、写静默失败', () => {
    vi.spyOn(window, 'localStorage', 'get').mockImplementation(() => {
      throw new DOMException('blocked', 'SecurityError')
    })
    expect(safeGet('k')).toBeNull()
    expect(() => safeSet('k', 'v')).not.toThrow()
  })
})

describe('notesToMarkdown：标题跟着语言走', () => {
  it('英文站复制出来的是英文标题（原先写死中文）', () => {
    const md = notesToMarkdown({}, () => undefined, { title: 'Insect World · Field notes', empty: '(No notes yet)' })
    expect(md).toBe('# Insect World · Field notes\n\n(No notes yet)\n')
  })
})

describe('讲解弹窗：小测/动态/栖境不跟镜头', () => {
  it('非讲解类面板一打开就解除镜头锁（原先从讲解切过来，镜头一直停在讲过的部位）', () => {
    const insect = INSECTS.find((i) => getGuide(i.id))!
    const onFocusAnchor = vi.fn()
    renderZh(
      <Discovery kind="quiz" insect={insect} guide={getGuide(insect.id)} onClose={vi.fn()} onFocusAnchor={onFocusAnchor} onLifeStage={vi.fn()} source="card" />,
    )
    expect(onFocusAnchor).toHaveBeenCalledWith(null)
    expect(onFocusAnchor.mock.calls.every(([a]) => a === null)).toBe(true)
  })
})
