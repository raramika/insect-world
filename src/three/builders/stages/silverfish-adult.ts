import * as THREE from 'three'
import { antennaPair, legPair, finalize } from '../kit'

export function buildSilverfishAdult() {
  const group = new THREE.Group()
  const silver = new THREE.MeshStandardMaterial({ color: '#b9c4ca', metalness: 0.38, roughness: 0.42 })
  const dark = new THREE.MeshStandardMaterial({ color: '#4f5758', roughness: 0.65 })
  const v = (x: number, y: number, z: number) => new THREE.Vector3(x, y, z)
  function strand(name: string, points: THREE.Vector3[], radius: number) {
    const mesh = new THREE.Mesh(new THREE.TubeGeometry(new THREE.CatmullRomCurve3(points), 16, radius, 6, false), dark)
    mesh.name = name
    group.add(mesh)
  }
  for (let i = 0; i < 13; i++) {
    const width = i === 0 ? 0.114 : 0.152 * (1 - ((i - 1) / 12) ** 1.4)
    const segment = new THREE.Mesh(new THREE.SphereGeometry(1, 20, 12), silver)
    segment.name = i === 0 ? 'head' : i <= 3 ? 'thorax' : 'abdomen'
    segment.scale.set(0.078, width * 0.34, width)
    segment.position.x = 0.58 - i * 0.091
    group.add(segment)
  }
  for (const side of [-1, 1]) {
    strand('antenna', [v(0.63, 0, side * 0.05), v(0.99, 0.025, side * 0.17), v(1.53, -0.04, side * 0.31)], 0.006)
    for (let i = 0; i < 3; i++) {
      const x = 0.49 - i * 0.091
      strand('leg', [v(x, -0.02, side * 0.085), v(x - 0.045, -0.035, side * 0.20), v(x + 0.04 - i * 0.075, -0.069, side * 0.28)], 0.009)
    }
  }
  for (const side of [-1, 0, 1]) {
    strand('tail-filament', [v(-0.56, 0, side * 0.012), v(-0.89, 0, side * 0.15), v(-1.36, -0.034, side * 0.34)], 0.006)
  }
  group.add(antennaPair({ base: [0.63, 0, 0.05], length: 0.94, thickness: 0.006, pitch: 0, yaw: 16, kind: 'filiform' }, dark))
  for (let i = 0; i < 3; i++) {
    group.add(legPair({ base: [0.49 - i * 0.091, -0.02, 0.085], femur: 0.12, tibia: 0.08, thickness: 0.009, splay: 72, sweep: (i - 1) * 36, spines: false }, dark))
  }
  return finalize(group, { antenna: v(0.99, 0.025, 0.17), abdomen: v(-0.22, 0.037, 0), tail: v(-0.89, 0, 0.15), thorax: v(0.40, 0.05, 0), leg: v(0.445, -0.035, 0.20) })
}
