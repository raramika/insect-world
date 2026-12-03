import * as THREE from 'three'
import { antennaPair, finalize, legPair, wing } from '../kit'

/** Vespa crabro worker, with a chestnut thorax and notched dark abdominal bands. */
export function buildEuropeanHornetAdult() {
  const group = new THREE.Group()
  const chestnut = new THREE.MeshStandardMaterial({ color: '#733c2d', roughness: 0.62 })
  const yellow = new THREE.MeshStandardMaterial({ color: '#e0ac38', roughness: 0.73 })
  const dark = new THREE.MeshStandardMaterial({ color: '#332424', roughness: 0.66, side: THREE.DoubleSide })
  const membrane = new THREE.MeshStandardMaterial({ color: '#b79164', opacity: 0.61, transparent: true, side: THREE.DoubleSide })
  const sphere = new THREE.SphereGeometry(1, 24, 16)
  const v = (x: number, y: number, z: number) => new THREE.Vector3(x, y, z)

  function oval(name: string, center: THREE.Vector3, scale: THREE.Vector3, material = chestnut) {
    const mesh = new THREE.Mesh(sphere, material)
    mesh.name = name
    mesh.position.copy(center)
    mesh.scale.copy(scale)
    group.add(mesh)
  }

  oval('head', v(0.755, 0.055, 0), v(0.222, 0.188, 0.224))
  oval('face', v(0.916, 0.035, 0), v(0.093, 0.139, 0.148), yellow)
  oval('thorax', v(0.416, 0.031, 0), v(0.331, 0.257, 0.249))
  oval('waist', v(0.025, 0, 0), v(0.147, 0.082, 0.09))
  for (const side of [-1, 1]) {
    oval('eye', v(0.825, 0.12, side * 0.174), v(0.086, 0.114, 0.07), dark)
  }
  group.add(antennaPair({ base: [0.928, 0.121, 0.098], length: 0.437, thickness: 0.015,
    yaw: 38, pitch: 14, kind: 'geniculate' }, chestnut))

  const widths = [0.164, 0.231, 0.262, 0.256, 0.218, 0.162, 0.104]
  const surfacePoint = (x: number, angle: number, radius: number) => v(x, radius * 0.83 * Math.cos(angle), radius * Math.sin(angle))
  for (const [i, width] of widths.entries()) {
    const x = -0.093 - i * 0.166
    oval('abdomen-segment', v(x, 0, 0), v(0.122, width * 0.83, width), i === 0 ? chestnut : yellow)
    if (i === 0) continue
    const vertices: number[] = []
    const indices: number[] = []
    for (let j = 0; j <= 36; j++) {
      const angle = j / 36 * Math.PI * 2
      const reach = 0.016 + 0.049 * Math.pow(Math.max(0, Math.cos(angle * 3)), 4)
      for (const offset of [0.077, -reach]) {
        const radius = width * Math.sqrt(1 - (offset / 0.122) ** 2) + 0.003
        vertices.push(...surfacePoint(x + offset, angle, radius).toArray())
      }
      if (j > 0) {
        const k = j * 2
        indices.push(k - 2, k - 1, k, k - 1, k + 1, k)
      }
    }
    const geometry = new THREE.BufferGeometry()
    geometry.setAttribute('position', new THREE.Float32BufferAttribute(vertices, 3))
    geometry.setIndex(indices)
    geometry.computeVertexNormals()
    const band = new THREE.Mesh(geometry, dark)
    band.name = 'abdominal-band'
    group.add(band)
  }

  for (let i = 0; i < 3; i++) {
    group.add(legPair({ base: [0.62 - i * 0.17, -0.123, 0.173], femur: 0.264, tibia: 0.319,
      tarsus: 0.152, thickness: 0.019, splay: 62, sweep: (1 - i) * 35, spines: false }, chestnut))
  }

  const anchors: Record<string, THREE.Vector3> = {
    head: v(0.914, 0.166, 0), antenna: v(1.12, 0.22, 0.226), thorax: v(0.43, 0.286, 0),
    abdomen: v(-0.591, 0.221, 0), waist: v(0.025, 0.079, 0),
  }
  for (const side of [-1, 1] as const) {
    for (const role of ['fore', 'hind'] as const) {
      const fore = role === 'fore'
      const pivot = wing({ base: [fore ? 0.5 : 0.286, fore ? 0.228 : 0.193, 0.144],
        length: fore ? 1.535 : 1.164, width: fore ? 0.362 : 0.328,
        spread: 180, sweep: fore ? 41 : 55, tilt: 6, role,
      }, membrane, chestnut, side, 7)
      group.add(pivot)
      if (fore && side === 1) anchors.forewing = pivot.localToWorld(v(0.89, 0.015, 0))
    }
  }

  return finalize(group, anchors)
}
