/**
 * 给 dist/sw.js 盖上本次构建的版本号。
 *
 * 版本号取产物清单（dist/assets 下的文件名，本身就带内容哈希）的摘要：
 * 代码有任何改动就换号，Service Worker 随之更新并清掉旧缓存；
 * 什么都没改的重复构建号码不变，访客的缓存也不会白白作废。
 */
import { createHash } from 'node:crypto'
import { readdirSync, readFileSync, writeFileSync } from 'node:fs'
import path from 'node:path'
import { fileURLToPath } from 'node:url'

const DIST = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../dist')
const SW = path.join(DIST, 'sw.js')
const PLACEHOLDER = '__BUILD_VERSION__'

const assets = readdirSync(path.join(DIST, 'assets')).sort()
const version = createHash('sha256').update(assets.join('\n')).digest('hex').slice(0, 12)

const src = readFileSync(SW, 'utf8')
if (!src.includes(PLACEHOLDER)) {
  throw new Error(`dist/sw.js 里找不到 ${PLACEHOLDER}：是不是改名了，或者 public/sw.js 没被复制进来？`)
}
writeFileSync(SW, src.replaceAll(PLACEHOLDER, version))
console.log(`✓ Service Worker 版本 ${version}（${assets.length} 个产物）`)
