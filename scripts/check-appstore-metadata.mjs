#!/usr/bin/env node
/**
 * 校验 ios/AppStore/localizations.json 里的各语言商店页文案是否满足 App Store Connect 的限制。
 *
 * App Store Connect 只在粘贴后才报超长。名称、副标题 30 字符，关键词 100 字符（日文全角也按 1 个计），
 * 这里在提交前一次查完，并提示浪费关键词额度的写法：
 * 逗号后多空格、与名称/副标题重复的词（商店会自动把名称和副标题计入检索）。
 *
 * 用法：node scripts/check-appstore-metadata.mjs   （有错误时退出码 1）
 */
import { readFile } from 'node:fs/promises'
import path from 'node:path'
import { fileURLToPath } from 'node:url'

const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..')
const FILE = path.join(ROOT, 'ios/AppStore/localizations.json')

const chars = (s) => [...s].length

const FIELD_LIMITS = {
  name: { max: 30, count: chars },
  subtitle: { max: 30, count: chars },
  keywords: { max: 100, count: chars },
  promotionalText: { max: 170, count: chars },
  description: { max: 4000, count: chars },
  whatsNew: { max: 4000, count: chars },
}
const IAP_LIMITS = { displayName: 30, description: 45 }

const data = JSON.parse(await readFile(FILE, 'utf8'))
const errors = []
const warnings = []

for (const [locale, fields] of Object.entries(data.locales)) {
  for (const [field, { max, count, unit = 'chars' }] of Object.entries(FIELD_LIMITS)) {
    const value = fields[field]
    if (typeof value !== 'string' || !value.trim()) {
      errors.push(`${locale}.${field}: 缺失`)
      continue
    }
    const n = count(value)
    if (n > max) errors.push(`${locale}.${field}: ${n}/${max} ${unit}`)
  }

  const keywords = fields.keywords ?? ''
  if (/,\s|\s,/.test(keywords)) errors.push(`${locale}.keywords: 逗号两侧不要留空格，会白占字节`)
  const terms = keywords.split(',').map((t) => t.trim().toLowerCase())
  const dup = terms.filter((t, i) => terms.indexOf(t) !== i)
  if (dup.length) errors.push(`${locale}.keywords: 重复 ${dup.join(', ')}`)
  const titleWords = `${fields.name} ${fields.subtitle}`.toLowerCase()
  const inTitle = terms.filter((t) => t && titleWords.includes(t))
  if (inTitle.length) warnings.push(`${locale}.keywords: 已出现在名称/副标题里，可换成别的词：${inTitle.join(', ')}`)
}

for (const [product, locales] of Object.entries(data.inAppPurchases ?? {})) {
  if (product === 'note') continue
  for (const locale of Object.keys(data.locales)) {
    const entry = locales[locale]
    if (!entry) {
      errors.push(`${product} 缺少 ${locale} 本地化`)
      continue
    }
    for (const [field, max] of Object.entries(IAP_LIMITS)) {
      const n = chars(entry[field] ?? '')
      if (!n) errors.push(`${product}.${locale}.${field}: 缺失`)
      else if (n > max) errors.push(`${product}.${locale}.${field}: ${n}/${max}`)
    }
  }
}

for (const w of warnings) console.warn(`! ${w}`)
if (errors.length) {
  for (const e of errors) console.error(`✗ ${e}`)
  process.exit(1)
}
const summary = Object.entries(data.locales)
  .map(([l, f]) => `${l} 名称${chars(f.name)} 副标题${chars(f.subtitle)} 关键词${chars(f.keywords)}`)
  .join('；')
console.log(`✓ 商店页文案 ${Object.keys(data.locales).length} 种语言均在限制内：${summary}`)
