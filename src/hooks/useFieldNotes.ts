/**
 * 观察笔记 —— 顶栏「笔记」背后的数据。
 *
 * 存在 localStorage 里而不是内存里：博物学的笔记本，关掉页面就没了就没有意义。
 * 结构刻意扁平（id → 文本），这样将来要导出、要同步都不用先迁移一次数据。
 *
 * 读写都包了 try/catch —— 隐私模式下 localStorage 会直接抛异常，
 * 笔记记不下来是小事，整个应用白屏是大事。
 */
import { useCallback, useEffect, useState } from 'react'

const KEY = 'insect-world.field-notes.v1'

export interface FieldNote {
  /** 笔记正文 */
  text: string
  /** 最后修改时间，用于「最近记的」排序 */
  at: number
}

export type FieldNotes = Record<string, FieldNote>

/**
 * 把 localStorage 里的原始字符串解析成笔记。
 *
 * 逐条校验而不是直接 `JSON.parse` 后当成对象用 —— localStorage 是用户能随手改的，
 * 版本换代后残留的旧结构也会留在那里。一条坏数据不该让整个图鉴白屏，
 * 所以坏的那条丢掉、好的那些留下。
 */
export function parseNotes(raw: string | null): FieldNotes {
  if (!raw) return {}
  let parsed: unknown
  try {
    parsed = JSON.parse(raw)
  } catch {
    return {}
  }
  if (!parsed || typeof parsed !== 'object' || Array.isArray(parsed)) return {}
  const out: FieldNotes = {}
  for (const [id, v] of Object.entries(parsed as Record<string, unknown>)) {
    if (!v || typeof v !== 'object') continue
    const { text, at } = v as { text?: unknown; at?: unknown }
    if (typeof text !== 'string' || !text.trim()) continue
    out[id] = { text, at: typeof at === 'number' && Number.isFinite(at) ? at : 0 }
  }
  return out
}

function read(): FieldNotes {
  try {
    return parseNotes(window.localStorage.getItem(KEY))
  } catch {
    // 隐私模式下连 getItem 都会抛
    return {}
  }
}

export function useFieldNotes() {
  const [notes, setNotes] = useState<FieldNotes>(read)

  useEffect(() => {
    try {
      window.localStorage.setItem(KEY, JSON.stringify(notes))
    } catch {
      /* 存不下就算了，本次会话内仍然可用 */
    }
  }, [notes])

  /** 写入一条；正文清空即视为删除，省得再给一个删除按钮 */
  const write = useCallback((id: string, text: string, now = Date.now()) => {
    setNotes((cur) => {
      const trimmed = text.trim()
      if (!trimmed) {
        if (!(id in cur)) return cur
        const next = { ...cur }
        delete next[id]
        return next
      }
      return { ...cur, [id]: { text: trimmed, at: now } }
    })
  }, [])

  const clear = useCallback(() => setNotes({}), [])

  /**
   * 别的标签页改了笔记就跟着更新。不听的话，两个标签页各自拿着打开时读到的那份，
   * 谁后写谁把整份覆盖回去 —— 在 A 里刚记的一条，在 B 里随手写一句就没了。
   * 同值写回不会再触发 storage 事件，所以不会两边来回弹。
   */
  useEffect(() => {
    const onStorage = (e: StorageEvent) => {
      if (e.key === KEY) setNotes(parseNotes(e.newValue))
      // key 为 null：另一页调用了 localStorage.clear()
      else if (e.key === null) setNotes({})
    }
    window.addEventListener('storage', onStorage)
    return () => window.removeEventListener('storage', onStorage)
  }, [])

  return { notes, write, clear }
}

/**
 * 导出成 Markdown —— 「复制笔记」用的就是它，纯函数方便测。
 * 标题文案由调用方按当前语言传进来：写死中文的话，英文站复制出来的笔记顶着中文标题。
 */
export function notesToMarkdown(
  notes: FieldNotes,
  nameOf: (id: string) => string | undefined,
  copy: { title: string; empty: string },
): string {
  const rows = Object.entries(notes).sort((a, b) => b[1].at - a[1].at)
  if (rows.length === 0) return `# ${copy.title}\n\n${copy.empty}\n`
  const lines = [`# ${copy.title}`, '']
  for (const [id, note] of rows) {
    lines.push(`## ${nameOf(id) ?? id}`, '', note.text, '')
  }
  return lines.join('\n')
}
