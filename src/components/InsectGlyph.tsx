/**
 * 昆虫剪影图标集 —— 每个物种一枚俯视（背面）剪影，统一 24x24 视窗。
 * 全部手写路径坐标，不引外部依赖，实心填充为主，不用描边。
 *
 * 视角约定：头在上（y 小），尾在下（y 大），左右沿 x=12 中轴对称。
 */
import type { ReactNode } from 'react'
import { Limb, Pair } from './glyphs/kit'
import { COLEOPTERA } from './glyphs/coleoptera'
import { LEPIDOPTERA } from './glyphs/lepidoptera'
import { HYMENOPTERA } from './glyphs/hymenoptera'
import { DIPTERA } from './glyphs/diptera'
import { HEMIPTERA } from './glyphs/hemiptera'
import { ODONATA } from './glyphs/odonata'
import { NEUROPTERIDA } from './glyphs/neuropterida'
import { POLYNEOPTERA } from './glyphs/polyneoptera'

/*
 * 各物种的剪影按目分文件放在 ./glyphs/ 下：单文件两千多行时，并行加新物种
 * 必撞合并冲突，找一只虫也得翻半天。这里只留分发表、兜底剪影和对外组件。
 */

export type InsectGlyphProps = { id: string; size?: number; color?: string }

// ---------------------------------------------------------------------------
// 兜底：未知 id 时的通用六足昆虫剪影
// ---------------------------------------------------------------------------
const GenericBug = (): ReactNode => (
  <>
    {/* 头部 */}
    <circle cx={12} cy={5} r={1.6} />
    {/* 胸部 */}
    <ellipse cx={12} cy={9} rx={2.4} ry={2.6} />
    {/* 腹部 */}
    <path d="M8.6,11.5 C8,15 8.5,18.6 12,20.6 C15.5,18.6 16,15 15.4,11.5 C13.8,12.3 10.2,12.3 8.6,11.5 Z" />
    <Pair>
      {/* 触角（长度收在页边距内） */}
      <Limb x={11} y={4.5} angle={145} length={2} width={0.5} club />
    </Pair>
    <Pair>
      {/* 前足 */}
      <Limb x={9.7} y={7.6} angle={135} length={3.6} width={0.8} />
    </Pair>
    <Pair>
      {/* 中足 */}
      <Limb x={9.4} y={9.2} angle={95} length={3.8} width={0.8} />
    </Pair>
    <Pair>
      {/* 后足 */}
      <Limb x={9.6} y={10.8} angle={60} length={4} width={0.8} />
    </Pair>
  </>
)

const GLYPHS: Record<string, () => ReactNode> = {
  mayfly: () => <>
    <path d="M12 3a1.3 1.3 0 1 0 0 2.6 1.3 1.3 0 0 0 0-2.6ZM11 5.5h2l.5 4L12 16l-1.5-6.5Z" />
    <Pair><path d="M11.6 8C8 8 4 7 2 3c5 .1 8 1.2 9.6 5ZM11 9C7 9.5 5 11 4 12.5c3 .5 5.6-.4 7.5-2.8ZM12 15l-5 8 1.2-.2 4.4-7.2Z" /></Pair>
    <path d="m11.7 15 .3 8 .4-8Z" />
  </>,
  silverfish: () => <>
    <path d="M12 5c-2.3 0-4 1.6-3.6 5 .5 4 2 7 3.6 9 1.6-2 3.1-5 3.6-9 .4-3.4-1.3-5-3.6-5Zm-.4 13.3.4 5 .4-5Z" />
    <Pair><path d="M10 6 5 1 4 1l5.5 6.2ZM9 8 4 9l.5.8L9 9Zm.1 2L4 12l.5.8 4.8-1.7Zm.6 2L5 15l.7.6 4.5-2.4ZM12 17l-5 5 .8.5 4.4-4.1Z" /></Pair>
  </>,
  'western-flower-thrips': () => <>
    <ellipse cx={12} cy={5} rx={1.5} ry={1.3} />
    <path d="M10.6 6.4h2.8l.6 3.2-1.1 10-1 2-1.1-2-1-10Z" />
    <Pair><path d="M11 4 8 1l-.7.5 3 3.4ZM11 7.5 4 16l-.5 2 2.1-.8L11 9.2ZM8 11l-4 2 .4.6 3.5-1.8ZM7 13l-4 2 .4.6 3.5-1.8ZM6 15l-4 2 .4.6 3.5-1.8Z" /></Pair>
  </>,
  'human-flea': () => <>
    <path d="M9 8Q8 3 12 3Q15 4 14 8Q19 10 18 16Q16 22 10 20Q6 18 7 13Z" />
    <Pair><path d="M10 9 5 6 3 8l2-.6 5 3ZM9 11l-5 1-2 3 2-1 5-1ZM9 14l-5 4 3 4-1-4 5-2Z" /></Pair>
  </>,
  stonefly: () => <>
    <path d="M10 5h4l1 3-1 12h-4L9 8Z" />
    <Pair><path d="M10 6 5 1 4 1l5 6ZM10 8 7 8Q6 16 9 21l2-1ZM11 18l-4 5 1 .2 4-5Z" /></Pair>
  </>,
  'snow-scorpionfly': () => <>
    <path d="M12 2 10 7Q7 9 9 12L10 18l2 3 2-3 1-6Q17 9 14 7Z" />
    <Pair><path d="M10 7 6 2l-1 .4 4 6ZM10 9 6 10l-3 5 1.2.5 3-4 3-.8ZM9 11q-5 3-3 8l1-1q-1-3 3-6Z" /></Pair>
  </>,
  'greenhouse-whitefly': () => <>
    <ellipse cx={12} cy={10} rx={1.8} ry={5.4} />
    <Pair><path d="M11.7 7Q7 6 3.2 14q-2 5 3 5 3.8-.2 5.5-5ZM11 5 8 2 7 2l3 4Z" /></Pair>
  </>,
  booklouse: () => <>
    <path d="M12 5q-3 0-3 3l1 2-1 2q-2 1-2 5t5 5q5-1 5-5t-2-5l-1-2 1-2q0-3-3-3Z" />
    <Pair><path d="M10 6 6 2 4 1l.3 1.3 5 4.5ZM10 11 6 9 3 10l.5 1 2.5-.8 4 2ZM9 13 5 13 2 16l1 .5 2.5-2 4 .3ZM8 15l-4 3-1 3 1.3-.2 1-2 4-2Z" /></Pair>
  </>,
  bristletail: () => <>
    <path d="M12 4q-2 0-2 2-3 1-3 4 0 5 5 9 5-4 5-9 0-3-3-4 0-2-2-2ZM11.4 17l.6 6.5.6-6.5Z" />
    <Pair><path d="M10 6 5 1H4l5 6ZM8 9 4 8 2 10l1 .5 1-1 4 1ZM8 11l-4 2-1 2 1 .5 1-1.8 4-1.2ZM9 14l-4 3 .7 1 4-3ZM11 17l-4 5 1 .3 4-5Z" /></Pair>
  </>,
  'black-soldier-fly': () => <>
    <path d="M12 4q-3 0-3 2.5L10 8l-1 2 1.3 2-1 3Q10 20 12 22q2-2 2.7-7l-1-3 1.3-2-1-2 1-1.5Q15 4 12 4Z" />
    <Pair><path d="M11 5 9 1 8 1l2 4ZM10 9Q5 10 2 17q-.5 3 2.5 2Q9 17 11 12Z" /></Pair>
  </>,
  ...COLEOPTERA,
  ...LEPIDOPTERA,
  ...HYMENOPTERA,
  ...DIPTERA,
  ...HEMIPTERA,
  ...ODONATA,
  ...NEUROPTERIDA,
  ...POLYNEOPTERA,
}

/** 供测试直接调用的纯函数：根据 id 取出对应剪影的元素树（未知 id 走通用兜底）。 */
export function insectBody(id: string): ReactNode {
  const Body = GLYPHS[id] ?? GenericBug
  return Body()
}

export function InsectGlyph({ id, size = 24, color = 'currentColor' }: InsectGlyphProps) {
  return (
    <svg width={size} height={size} viewBox="0 0 24 24" fill={color} aria-hidden="true">
      {insectBody(id)}
    </svg>
  )
}
