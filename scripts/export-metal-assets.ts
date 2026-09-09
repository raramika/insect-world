/**
 * 将现有的程序化 Three.js 昆虫模型烘焙为 iOS Metal 可直接读取的二进制网格。
 *
 * 这不是截图或降级模型：每个 builder 仍是图鉴当前使用的同一份几何来源。
 * 运行方式：`vite-node scripts/export-metal-assets.ts`。
 *
 * .iwm v1（little-endian）
 *   magic "IWMT" | version u16 | partCount u16 | anchorCount u16 | reserved u16
 *   radius f32 | frameRadius f32
 *   repeated part: name | flags | PBR scalars | interleaved position/normal vertices | u32 indices
 *   Export batches parts that share the exact same material to reduce Metal draw calls.
 *   repeated anchor: name | x/y/z f32
 */
import { mkdirSync, readdirSync, rmSync, writeFileSync } from 'node:fs'
import { basename, dirname, extname, join, resolve } from 'node:path'
import { fileURLToPath, pathToFileURL } from 'node:url'
import * as THREE from 'three'
import { INSECTS as INSECTS_ZH } from '../src/data/insects.zh.ts'
import { INSECTS as INSECTS_EN } from '../src/data/insects.en.ts'
import { GUIDES as GUIDES_ZH } from '../src/data/guides.zh.ts'
import { GUIDES as GUIDES_EN } from '../src/data/guides.en.ts'
import { INAT_TAXA } from '../src/data/external.ts'
import { NAME_PINYIN } from '../src/data/pinyin.ts'
import type { InsectModel } from '../src/three/builders/kit.ts'

const root = resolve(dirname(fileURLToPath(import.meta.url)), '..')
const builders = join(root, 'src/three/builders')
const output = join(root, 'ios/InsectWorld/Resources/MetalAssets')

class Writer {
  private readonly chunks: Buffer[] = []

  u8(value: number) {
    this.chunks.push(Buffer.from([value & 0xff]))
  }

  u16(value: number) {
    const out = Buffer.allocUnsafe(2)
    out.writeUInt16LE(value)
    this.chunks.push(out)
  }

  u32(value: number) {
    const out = Buffer.allocUnsafe(4)
    out.writeUInt32LE(value)
    this.chunks.push(out)
  }

  f32(value: number) {
    const out = Buffer.allocUnsafe(4)
    out.writeFloatLE(value)
    this.chunks.push(out)
  }

  string(value: string) {
    const encoded = Buffer.from(value, 'utf8')
    if (encoded.byteLength > 0xffff) throw new Error(`字符串过长：${value}`)
    this.u16(encoded.byteLength)
    this.chunks.push(encoded)
  }

  raw(value: ArrayBufferView) {
    this.chunks.push(Buffer.from(value.buffer, value.byteOffset, value.byteLength))
  }

  finish(): Buffer {
    return Buffer.concat(this.chunks)
  }
}

type Part = {
  name: string
  flags: number
  color: THREE.Color
  roughness: number
  metalness: number
  clearcoat: number
  opacity: number
  transmission: number
  iridescence: number
  emissive: THREE.Color
  emissiveIntensity: number
  vertices: Float32Array
  indices: Uint32Array
}

function materialPart(
  mesh: THREE.Mesh,
  geometry: THREE.BufferGeometry,
  material: THREE.Material,
  group: THREE.BufferGeometryGroup,
): Part | null {
  const pbr = material as THREE.MeshPhysicalMaterial
  const position = geometry.getAttribute('position')
  if (!position) return null
  if (!geometry.getAttribute('normal')) geometry.computeVertexNormals()
  const normal = geometry.getAttribute('normal')
  if (!normal) return null

  const vertices = new Float32Array(position.count * 6)
  for (let i = 0; i < position.count; i++) {
    const target = i * 6
    vertices[target] = position.getX(i)
    vertices[target + 1] = position.getY(i)
    vertices[target + 2] = position.getZ(i)
    vertices[target + 3] = normal.getX(i)
    vertices[target + 4] = normal.getY(i)
    vertices[target + 5] = normal.getZ(i)
  }

  const source = geometry.getIndex()
  const indices = new Uint32Array(group.count)
  for (let i = 0; i < group.count; i++) {
    indices[i] = source ? source.getX(group.start + i) : group.start + i
  }
  const transparent = pbr.transparent || (pbr.opacity ?? 1) < 0.999 || (pbr.transmission ?? 0) > 0
  const doubleSided = pbr.side === THREE.DoubleSide
  return {
    name: mesh.name || 'body',
    flags: (transparent ? 1 : 0) | (doubleSided ? 2 : 0),
    color: pbr.color?.clone() ?? new THREE.Color(0.45, 0.4, 0.32),
    roughness: pbr.roughness ?? 0.55,
    metalness: pbr.metalness ?? 0,
    clearcoat: pbr.clearcoat ?? 0,
    opacity: pbr.opacity ?? 1,
    transmission: pbr.transmission ?? 0,
    iridescence: pbr.iridescence ?? 0,
    emissive: pbr.emissive?.clone() ?? new THREE.Color(0, 0, 0),
    emissiveIntensity: pbr.emissiveIntensity ?? 0,
    vertices,
    indices,
  }
}

function partsFor(model: InsectModel): Part[] {
  const parts: Part[] = []
  model.group.updateMatrixWorld(true)
  model.group.traverse((node) => {
    const mesh = node as THREE.Mesh
    if (!mesh.isMesh) return
    const transformed = mesh.geometry.clone()
    transformed.applyMatrix4(mesh.matrixWorld)
    const materials = Array.isArray(mesh.material) ? mesh.material : [mesh.material]
    const groups = transformed.groups.length > 0
      ? transformed.groups
      : [{ start: 0, count: transformed.getIndex()?.count ?? transformed.getAttribute('position').count, materialIndex: 0 }]
    for (const group of groups) {
      const material = materials[group.materialIndex] ?? materials[0]
      if (!material) continue
      const part = materialPart(mesh, transformed, material, group)
      if (part) parts.push(part)
    }
    transformed.dispose()
  })
  return parts
}

function materialKey(part: Part): string {
  return [
    part.flags,
    part.color.r, part.color.g, part.color.b,
    part.roughness, part.metalness, part.clearcoat, part.opacity,
    part.transmission, part.iridescence,
    part.emissive.r, part.emissive.g, part.emissive.b, part.emissiveIntensity,
  ].map((value) => typeof value === 'number' ? value.toPrecision(8) : value).join('|')
}

function batchMaterialParts(parts: Part[]): Part[] {
  const groups = new Map<string, Part[]>()
  for (const part of parts) {
    const key = materialKey(part)
    groups.set(key, [...(groups.get(key) ?? []), part])
  }

  return [...groups.values()].map((group) => {
    if (group.length === 1) return group[0]
    const vertexCount = group.reduce((sum, part) => sum + part.vertices.length, 0)
    const indexCount = group.reduce((sum, part) => sum + part.indices.length, 0)
    const vertices = new Float32Array(vertexCount)
    const indices = new Uint32Array(indexCount)
    let vertexOffset = 0
    let indexOffset = 0
    let baseVertex = 0
    for (const part of group) {
      vertices.set(part.vertices, vertexOffset)
      for (let i = 0; i < part.indices.length; i++) indices[indexOffset + i] = part.indices[i] + baseVertex
      vertexOffset += part.vertices.length
      indexOffset += part.indices.length
      baseVertex += part.vertices.length / 6
    }
    return { ...group[0], name: `${group[0].name || 'body'}-batch`, vertices, indices }
  })
}

function writeModel(id: string, model: InsectModel): { partCount: number; bytes: number } {
  const parts = batchMaterialParts(partsFor(model))
  const writer = new Writer()
  writer.raw(Buffer.from('IWMT'))
  writer.u16(1)
  writer.u16(parts.length)
  writer.u16(Object.keys(model.anchors).length)
  writer.u16(0)
  writer.f32(model.radius)
  writer.f32(model.frameRadius ?? model.radius)
  for (const part of parts) {
    writer.string(part.name)
    writer.u8(part.flags)
    writer.u8(0)
    writer.u16(0)
    for (const value of [
      part.color.r, part.color.g, part.color.b,
      part.roughness, part.metalness, part.clearcoat, part.opacity, part.transmission, part.iridescence,
      part.emissive.r, part.emissive.g, part.emissive.b, part.emissiveIntensity,
    ]) writer.f32(value)
    writer.u32(part.vertices.length / 6)
    writer.u32(part.indices.length)
    writer.raw(part.vertices)
    writer.raw(part.indices)
  }
  for (const [name, point] of Object.entries(model.anchors)) {
    writer.string(name)
    writer.f32(point.x)
    writer.f32(point.y)
    writer.f32(point.z)
  }
  const data = writer.finish()
  writeFileSync(join(output, `${id}.iwm`), data)
  return { partCount: parts.length, bytes: data.byteLength }
}

function isBuilderFile(file: string): boolean {
  return extname(file) === '.ts' && !['kit.ts', 'surface.ts', 'eyes.ts', 'venation.ts'].includes(file)
}

async function loadBuilder(id: string): Promise<() => InsectModel> {
  const path = join(builders, `${id}.ts`)
  const module = await import(pathToFileURL(path).href)
  const build = Object.values(module).find((value) => typeof value === 'function' && value.name.startsWith('build'))
  if (typeof build !== 'function') throw new Error(`${id} 没有 build* 导出`)
  return build as () => InsectModel
}

mkdirSync(output, { recursive: true })
// Keep independently translated catalogs in place. Rebuilding the native mesh
// assets must never silently delete ja/ko/es/ar/zh-Hant resources.
for (const file of readdirSync(output)) {
  if (file.endsWith('.iwm') || ['catalog.zh.json', 'catalog.en.json', 'manifest.json'].includes(file)) {
    rmSync(join(output, file), { force: true })
  }
}
const builderIDs = new Set(readdirSync(builders).filter(isBuilderFile).map((file) => basename(file, '.ts')))
const catalog = INSECTS_ZH
  .filter((insect) => builderIDs.has(insect.id))
  .map((insect) => ({
    ...insect,
    pinyin: NAME_PINYIN[insect.id] ?? null,
    photoURL: INAT_TAXA[insect.id] ? `https://www.inaturalist.org/taxa/${INAT_TAXA[insect.id]}` : null,
  }))
const englishCatalog = INSECTS_EN
  .filter((insect) => builderIDs.has(insect.id))
  .map((insect) => ({
    ...insect,
    pinyin: NAME_PINYIN[insect.id] ?? null,
    photoURL: INAT_TAXA[insect.id] ? `https://www.inaturalist.org/taxa/${INAT_TAXA[insect.id]}` : null,
  }))
const manifest: Array<{ id: string; parts: number; bytes: number }> = []
for (const insect of catalog) {
  const build = await loadBuilder(insect.id)
  const result = writeModel(insect.id, build())
  manifest.push({ id: insect.id, parts: result.partCount, bytes: result.bytes })
}
// 原生端的图鉴、讲解与测验共用一份冻结目录，避免教学锚点与 Metal 模型漂移。
writeFileSync(join(output, 'catalog.zh.json'), JSON.stringify({ language: 'zh', insects: catalog, guides: GUIDES_ZH }))
writeFileSync(join(output, 'catalog.en.json'), JSON.stringify({ language: 'en', insects: englishCatalog, guides: GUIDES_EN }))
writeFileSync(join(output, 'manifest.json'), JSON.stringify({ version: 1, species: manifest }, null, 2) + '\n')
const totalBytes = manifest.reduce((sum, item) => sum + item.bytes, 0)
console.log(`✓ Metal 资产：${manifest.length} 种，${manifest.reduce((sum, item) => sum + item.parts, 0)} 个网格，${(totalBytes / 1024 / 1024).toFixed(1)} MB`)
