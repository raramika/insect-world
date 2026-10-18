/**
 * @vitest-environment jsdom
 *
 * 左栏名录：选中项必须留在视野里，而且只许滚列表自己。
 *
 * 第一条 bug 的形态很有欺骗性 —— 方向键**是**生效的，activeId 一路在变，
 * 3D 展台也跟着换标本；只有左栏那个高亮悄悄滑出了可视区。实测按 9 下
 * 之后选中项在列表下边缘之外 143px 处，用户看到的是「列表纹丝不动」，
 * 于是以为方向键坏了。
 *
 * 第二条是修第一条时留下的：原生 scrollIntoView 连整页一起滚。手机上名录
 * 排在展台下面，一打开物种页整页就被拽下去 113px，顶栏滚出视野。
 *
 * jsdom 没有布局，这里给列表和选中项装上假的几何尺寸，量列表自己的
 * scrollTop / scrollLeft；同时给 scrollIntoView 装探针，确认它一次都没被调用。
 */
import { cleanup } from '@testing-library/react'
import { renderZh } from '../../i18n/testing'
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { LibraryPanel } from '../LibraryPanel'
import { nearestScroll } from '../scrollWithin'
import { INSECTS } from '../../data/insects.zh'

afterEach(cleanup)

type Rect = { top: number; bottom: number; left: number; right: number }
const rect = (top: number, bottom: number, left = 0, right = 100): Rect => ({ top, bottom, left, right })

describe('nearestScroll：nearest 语义，只算容器自己的滚动量', () => {
  const view = rect(100, 400, 0, 300)

  it('已经完全可见：一动不动', () => {
    expect(nearestScroll({ top: 50, left: 20 }, view, rect(150, 200, 10, 90))).toEqual({ top: 50, left: 20 })
  })

  it('在下方看不见：滚到刚好贴住下边缘', () => {
    expect(nearestScroll({ top: 0, left: 0 }, view, rect(543, 600, 10, 90)).top).toBe(200)
  })

  it('在上方看不见：滚到刚好贴住上边缘', () => {
    expect(nearestScroll({ top: 300, left: 0 }, view, rect(40, 90, 10, 90)).top).toBe(240)
  })

  it('横轴同理（手机上名录是横向滑条）', () => {
    expect(nearestScroll({ top: 0, left: 0 }, view, rect(150, 200, 320, 406)).left).toBe(106)
    expect(nearestScroll({ top: 0, left: 500 }, view, rect(150, 200, -86, 0)).left).toBe(414)
  })

  it('项比视口还大：对齐起点，至少名字那头看得见', () => {
    expect(nearestScroll({ top: 0, left: 0 }, view, rect(450, 900, 10, 90)).top).toBe(350)
  })
})

/**
 * 原生 scrollIntoView 的探针：调用一次就是「整页被拽了」。
 * 记的是元素本身而不是它的文字 —— jsdom 不实现 innerText（取到的是空串）。
 */
let pageScrolls: HTMLElement[]

beforeEach(() => {
  pageScrolls = []
  Element.prototype.scrollIntoView = function () {
    pageScrolls.push(this as HTMLElement)
  }
})

const props = {
  insects: INSECTS,
  onSelect: vi.fn(),
  onViewAll: vi.fn(),
  totalCount: INSECTS.length,
  filterLabel: null,
  onClearFilter: vi.fn(),
  notedOnly: false,
  onToggleNotedOnly: vi.fn(),
  noteCount: 0,
}

/**
 * 给列表装上「视口 0–300 高」、每行 50 高的假几何，行的位置随列表 scrollTop 变化。
 * 返回列表元素，供断言它自己的 scrollTop。
 */
function fakeLayout(container: HTMLElement): HTMLElement {
  // 顶上的书签按钮也带 data-active，从选中行往上找才是列表
  const list = container.querySelector('button[data-active="true"]')!.parentElement as HTMLElement
  // jsdom 的 scrollTop / scrollLeft 写了也不记，换成普通可写属性
  for (const key of ['scrollTop', 'scrollLeft']) {
    Object.defineProperty(list, key, { value: 0, writable: true, configurable: true })
  }
  list.getBoundingClientRect = () => ({ ...rect(0, 300, 0, 260), x: 0, y: 0, width: 260, height: 300, toJSON() {} })
  const rows = [...list.querySelectorAll<HTMLElement>(':scope > button')]
  rows.forEach((row, i) => {
    row.getBoundingClientRect = () => {
      const top = i * 50 - list.scrollTop
      return { ...rect(top, top + 50, 0, 260), x: 0, y: top, width: 260, height: 50, toJSON() {} }
    }
  })
  return list
}

describe('左栏名录的选中项跟随', () => {
  it('选中项换到列表深处时，滚列表把它带进视野', () => {
    const { container, rerender } = renderZh(<LibraryPanel {...props} activeId={INSECTS[0].id} />)
    const list = fakeLayout(container)
    // 方向键连按的效果：activeId 一路往下（第 12 行在 550–600，视口只到 300）
    rerender(<LibraryPanel {...props} activeId={INSECTS[11].id} />)
    expect(list.scrollTop, '选中项变了却没滚').toBe(300)
  })

  it('已经可见时不许动', () => {
    const { container, rerender } = renderZh(<LibraryPanel {...props} activeId={INSECTS[0].id} />)
    const list = fakeLayout(container)
    rerender(<LibraryPanel {...props} activeId={INSECTS[2].id} />)
    expect(list.scrollTop).toBe(0)
  })

  it('从不调用原生 scrollIntoView —— 它会连整页一起滚，手机上顶栏被拽出视野', () => {
    const { rerender } = renderZh(<LibraryPanel {...props} activeId={INSECTS[0].id} />)
    rerender(<LibraryPanel {...props} activeId={INSECTS[11].id} />)
    rerender(<LibraryPanel {...props} activeId={INSECTS[30].id} />)
    expect(pageScrolls).toEqual([])
  })
})
