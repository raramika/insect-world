import * as THREE from 'three'
import { antennaPair, legPair, finalize, registerWing } from '../kit'

/** Enlarged winged adult study; the paired blades carry conspicuous marginal fringe. */
export function buildWesternFlowerThripsAdult() {
  const group = new THREE.Group()
  const amber = new THREE.MeshStandardMaterial({ color: '#bd873f', roughness: 0.52 })
  const dark = new THREE.MeshStandardMaterial({ color: '#583c27', roughness: 0.7 })
  const wing = new THREE.MeshStandardMaterial({ color: '#dfd5b6', transparent: true, opacity: 0.66, depthWrite: false })
  const v = (x: number, y: number, z: number) => new THREE.Vector3(x, y, z)
  function oval(name: string, x: number, y: number, z: number, a: number, b: number, c: number, material: THREE.Material) {
    const mesh = new THREE.Mesh(new THREE.SphereGeometry(1, 12, 8), material)
    mesh.name = name
    mesh.position.set(x, y, z)
    mesh.scale.set(a, b, c)
    group.add(mesh)
    return mesh
  }
  function strand(name: string, start: THREE.Vector3, end: THREE.Vector3, radius: number) {
    const d = end.clone().sub(start)
    const mesh = new THREE.Mesh(new THREE.CylinderGeometry(radius * 0.35, radius, d.length(), 4), dark)
    mesh.position.copy(start).addScaledVector(d, 0.5)
    mesh.quaternion.setFromUnitVectors(v(0, 1, 0), d.normalize())
    mesh.name = name
    group.add(mesh)
  }
  oval('head', 0.51, 0, 0, 0.10, 0.062, 0.081, amber)
  oval('thorax', 0.30, 0, 0, 0.16, 0.081, 0.086, amber)
  for (let i = 0; i < 9; i++) {
    const girth = 0.084 - 0.0008 * i * i
    oval('abdomen-segment', 0.16 - i * 0.085, 0, 0, 0.057, girth * 0.68, girth, amber)
  }
  for (const side of [-1, 1] as const) {
    oval('eye', 0.54, 0.027, side * 0.063, 0.028, 0.030, 0.019, dark)
    strand('antenna', v(0.58, 0.022, side * 0.035), v(0.84, 0.053, side * 0.16), 0.009)
    for (let i = 0; i < 3; i++) {
      const x = 0.39 - i * 0.10
      strand('leg', v(x, -0.02, side * 0.06), v(x - 0.10, -0.10, side * 0.24), 0.013)
    }
    for (const [name, length, offset, y] of [['forewing', 0.82, 0.34, 0.10], ['hindwing', 0.65, 0.20, 0.065]] as const) {
      const root = v(0.29, y, side * 0.06)
      const firstWingPart = group.children.length
      const end = v(root.x - length, y, side * offset)
      const center = root.clone().lerp(end, 0.5)
      const blade = oval(name, center.x, center.y, center.z, root.distanceTo(end) / 2, 0.006, 0.035, wing)
      blade.rotation.y = side * Math.atan2(offset - 0.06, length)
      for (let i = 1; i <= 18; i++) {
        const t = i / 20
        for (const edge of [-1, 1]) {
          const start = root.clone().lerp(end, t).add(v(0, 0, edge * 0.030 * Math.sin(Math.PI * t) * side))
          strand('wing-fringe', start, start.clone().add(v(-0.075, 0.002, edge * (0.06 + 0.027 * t) * side)), 0.003)
        }
      }
      const parts = group.children.slice(firstWingPart)
      const pivot = registerWing(new THREE.Group(), { side, role: name === 'forewing' ? 'fore' : 'hind' })
      pivot.position.copy(root)
      group.add(pivot)
      for (const part of parts) pivot.attach(part)
    }
  }
  group.add(antennaPair({ base: [0.58, 0.022, 0.035], length: 0.29, thickness: 0.009, pitch: 7, yaw: 25, kind: 'filiform' }, dark))
  for (let i = 0; i < 3; i++) {
    group.add(legPair({ base: [0.39 - i * 0.10, -0.02, 0.06], femur: 0.10, tibia: 0.10, thickness: 0.013, splay: 72, sweep: (i - 1) * 36, spines: false }, dark))
  }
  return finalize(group, { fringe: v(-0.23, 0.10, 0.27), abdomen: v(-0.31, 0.05, 0), antenna: v(0.77, 0.05, 0.13), forewing: v(-0.12, 0.10, 0.20), eye: v(0.54, 0.027, 0.077) })
}
