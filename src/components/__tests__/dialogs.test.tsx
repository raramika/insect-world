/**
 * @vitest-environment jsdom
 *
 * 三个弹层的对话框语义与焦点。
 *
 * 原先它们只是几个 div：读屏听不出「打开了一个对话框」，键盘焦点还留在背后
 * 的页面上（Tab 一下就跑到被遮住的按钮），关掉后焦点掉回 body，键盘用户得从
 * 页面顶端重新 Tab 过来。
 */
import { cleanup, fireEvent, screen } from '@testing-library/react'
import { useState } from 'react'
import { afterEach, describe, expect, it, vi } from 'vitest'
import { renderZh } from '../../i18n/testing'
import { Gallery } from '../Gallery'
import { NotesPanel } from '../NotesPanel'
import { Discovery } from '../Discovery'
import { INSECTS } from '../../data/insects.zh'
import { getGuide } from '../../data/guides.zh'

afterEach(cleanup)

/** 带一个「打开」按钮的外壳：用来验证关掉后焦点回到这个按钮 */
function WithOpener({ render }: { render: (close: () => void) => React.ReactNode }) {
  const [open, setOpen] = useState(false)
  return (
    <>
      <button onClick={() => setOpen(true)}>open</button>
      {open && render(() => setOpen(false))}
    </>
  )
}

const gallery = (close: () => void) => (
  <Gallery insects={INSECTS} activeId={INSECTS[0].id} onSelect={vi.fn()} onClose={close} />
)
const notes = (close: () => void) => (
  <NotesPanel insect={INSECTS[0]} insects={INSECTS} notes={{}} onWrite={vi.fn()} onSelect={vi.fn()} onClose={close} />
)

function openWith(render: (close: () => void) => React.ReactNode) {
  renderZh(<WithOpener render={render} />)
  const opener = screen.getByText('open')
  opener.focus()
  fireEvent.click(opener)
  return { opener, dialog: screen.getByRole('dialog') }
}

describe.each([
  ['图鉴总览', gallery],
  ['观察笔记', notes],
])('%s 是模态对话框', (_, render) => {
  it('有 dialog 角色、aria-modal 与可读的标题', () => {
    const { dialog } = openWith(render)
    expect(dialog.getAttribute('aria-modal')).toBe('true')
    const labelled = document.getElementById(dialog.getAttribute('aria-labelledby') ?? '')
    expect(labelled?.textContent?.trim()).toBeTruthy()
  })

  it('打开时焦点移进对话框', () => {
    const { dialog } = openWith(render)
    expect(dialog.contains(document.activeElement)).toBe(true)
  })

  it('Tab 在对话框里循环，不会跑到背后的页面', () => {
    const { dialog } = openWith(render)
    const focusable = dialog.querySelectorAll<HTMLElement>('button, textarea, a[href], input')
    const last = focusable[focusable.length - 1]
    last.focus()
    fireEvent.keyDown(document, { key: 'Tab' })
    expect(document.activeElement).toBe(focusable[0])
    fireEvent.keyDown(document, { key: 'Tab', shiftKey: true })
    expect(document.activeElement).toBe(last)
  })

  it('Esc 关掉后焦点回到打开它的按钮', () => {
    const { opener } = openWith(render)
    fireEvent.keyDown(document, { key: 'Escape' })
    expect(screen.queryByRole('dialog')).toBeNull()
    expect(document.activeElement).toBe(opener)
  })
})

describe('讲解弹层是非模态对话框', () => {
  it('有 dialog 角色与名字，但不困住焦点（开着时台面照样能转）', () => {
    const insect = INSECTS.find((i) => getGuide(i.id))!
    const { dialog } = openWith((close) => (
      <Discovery kind="lesson" insect={insect} guide={getGuide(insect.id)} onClose={close} onFocusAnchor={vi.fn()} onLifeStage={vi.fn()} source="card" />
    ))
    expect(dialog.getAttribute('aria-modal')).toBeNull()
    expect(dialog.getAttribute('aria-label')).toContain(insect.name)
    expect(dialog.contains(document.activeElement)).toBe(true)
    const opener = screen.getByText('open')
    opener.focus()
    fireEvent.keyDown(document, { key: 'Tab' })
    expect(document.activeElement, '非模态不该把焦点拽回来').toBe(opener)
  })
})
