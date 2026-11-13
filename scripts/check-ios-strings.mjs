#!/usr/bin/env node
/**
 * 检查 iOS 界面文案在日/韩/西/阿语言包里是否都有译文。
 *
 * 原生界面写成 copy("中文", "English")，日韩西阿四种语言按中文原文去
 * ios/InsectWorld/Resources/Localization/ui.<lang>.json 里查；查不到就静默回退成英文。
 * 新加的文案没人补译，界面上就会冒出一块英文 —— 审计时一次查出 27 条。
 *
 * 键的写法要与运行时一致：插值保持 Swift 源码原样（"版本 \(version)"，运行时按模板匹配），
 * 而 \n 要还原成真正的换行 —— 运行时的字符串里是换行符，不是反斜杠加 n。
 *
 * 用法：node scripts/check-ios-strings.mjs   （有缺失时退出码 1 并列出来）
 */
import { readdir, readFile } from 'node:fs/promises'
import path from 'node:path'
import { fileURLToPath } from 'node:url'

const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..')
const SOURCES = path.join(ROOT, 'ios/InsectWorld')
const PACKS = path.join(SOURCES, 'Resources/Localization')
const LANGUAGES = ['ja', 'ko', 'es', 'ar', 'fr', 'de']

async function swiftFiles(dir) {
  const entries = await readdir(dir, { withFileTypes: true })
  const nested = await Promise.all(
    entries.map((e) => {
      const p = path.join(dir, e.name)
      return e.isDirectory() ? swiftFiles(p) : e.name.endsWith('.swift') ? [p] : []
    }),
  )
  return nested.flat()
}

/** Swift 字符串字面量里的转义还原成运行时的样子；插值 \( 原样保留作模板 */
function runtimeKey(literal) {
  return literal.replace(/\\(["\\nt])/g, (_, c) => ({ '"': '"', '\\': '\\', n: '\n', t: '\t' })[c])
}

const CALL = /(?:copy|AppStrings\.text)\(\s*"((?:\\.|[^"\\])*)"\s*,\s*"((?:\\.|[^"\\])*)"/g
const keys = new Map()
for (const file of await swiftFiles(SOURCES)) {
  const src = await readFile(file, 'utf8')
  for (const m of src.matchAll(CALL)) {
    const key = runtimeKey(m[1])
    if (!keys.has(key)) keys.set(key, `${path.relative(ROOT, file)}`)
  }
}

let missing = 0
for (const lang of LANGUAGES) {
  const pack = JSON.parse(await readFile(path.join(PACKS, `ui.${lang}.json`), 'utf8'))
  const gaps = [...keys].filter(([k]) => !(k in pack))
  missing += gaps.length
  for (const [k, file] of gaps) console.error(`ui.${lang}.json 缺少：${JSON.stringify(k)}（${file}）`)
}

if (missing > 0) {
  console.error(`\n共 ${missing} 处缺译。把译文补进对应的 ui.<lang>.json 后再发版。`)
  process.exit(1)
}
console.log(`✓ iOS 界面文案 ${keys.size} 条，${LANGUAGES.join('/')} 语言包齐全`)
