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
