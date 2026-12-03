import * as THREE from 'three'
import { antennaPair, legPair, finalize, registerWing, type InsectModel } from '../kit'

/** Adult mayfly study, with raised wings and three separate caudal filaments. */
export function buildMayflyAdult(): InsectModel {
  const group = new THREE.Group()
  const shell = new THREE.MeshStandardMaterial({ color: '#8e6538', roughness: 0.55 })
  const filament = new THREE.MeshStandardMaterial({ color: '#59422c', roughness: 0.7 })
  const eye = new THREE.MeshStandardMaterial({ color: '#32221e', roughness: 0.28 })
  const membrane = new THREE.MeshStandardMaterial({
    color: '#c4d4c9', transparent: true, opacity: 0.53, depthWrite: false, side: THREE.DoubleSide,
  })
  const v = (x: number, y: number, z: number) => new THREE.Vector3(x, y, z)
  function oval(name: string, position: THREE.Vector3, scale: THREE.Vector3, material = shell) {
    const mesh = new THREE.Mesh(new THREE.SphereGeometry(1, 16, 10), material)
    mesh.name = name
    mesh.position.copy(position)
    mesh.scale.copy(scale)
    group.add(mesh)
  }
  function tube(name: string, points: THREE.Vector3[], radius: number) {
    const mesh = new THREE.Mesh(new THREE.TubeGeometry(new THREE.CatmullRomCurve3(points), 12, radius, 5, false), filament)
    mesh.name = name
    group.add(mesh)
  }
  oval('thorax', v(0.13, 0, 0), v(0.23, 0.094, 0.081))
  oval('head', v(0.37, 0.01, 0), v(0.104, 0.078, 0.09))
  for (let i = 0; i < 10; i++) {
    const girth = 0.067 - i * 0.0046
    oval('abdomen-segment', v(-0.09 - i * 0.091, -i * 0.004, 0), v(0.057, girth, girth))
  }
  for (const side of [-1, 1] as const) {
    oval('compound-eye', v(0.4, 0.047, side * 0.072), v(0.05, 0.052, 0.037), eye)
    tube('antenna', [v(0.44, 0.03, side * 0.041), v(0.54, 0.06, side * 0.069), v(0.6, 0.09, side * 0.08)], 0.004)
    for (let i = 0; i < 3; i++) {
      const x = 0.27 - i * 0.11
      tube('leg', [v(x, -0.03, side * 0.06), v(x - 0.07, -0.10, side * 0.22), v(x + 0.19 - i * 0.19, -0.23, side * 0.31)], 0.008)
    }
    for (const [name, rootX, height] of [['forewing', 0.18, 0.94], ['hindwing', -0.025, 0.25]] as const) {
      const root = v(rootX, 0.06, side * 0.047)
      const firstWingPart = group.children.length
      const edges = [[-0.05, 0.53], [-0.29, 1], [-0.54, 0.87], [-0.68, 0.60], [-0.58, 0.28]]
        .map(([x, y]) => v(rootX + x * height, 0.06 + y * height, side * (0.047 + y * height * 0.34)))
      const geometry = new THREE.BufferGeometry()
      geometry.setAttribute('position', new THREE.Float32BufferAttribute([root, ...edges].flatMap(p => p.toArray()), 3))
      geometry.setIndex(edges.slice(1).flatMap((_, i) => [0, i + 1, i + 2]))
      geometry.computeVertexNormals()
      const wing = new THREE.Mesh(geometry, membrane)
      wing.name = name
      group.add(wing)
      for (const edge of edges) tube('wing-vein', [root, root.clone().lerp(edge, 0.5), edge], 0.003)
      for (const fraction of [0.35, 0.54, 0.73, 0.88]) {
        tube('cross-vein', edges.map(edge => root.clone().lerp(edge, fraction)), 0.0017)
      }
      const parts = group.children.slice(firstWingPart)
      const pivot = registerWing(new THREE.Group(), { side, role: name === 'forewing' ? 'fore' : 'hind' })
      pivot.position.copy(root)
      group.add(pivot)
      for (const part of parts) pivot.attach(part)
    }
  }
  for (const side of [-1, 0, 1]) {
    tube('tail-filament', [v(-0.93, -0.038, side * 0.013), v(-1.47, -0.045, side * 0.16), v(-2.23 + Math.abs(side) * 0.13, 0.013, side * 0.33)], 0.005)
  }
  group.add(antennaPair({ base: [0.44, 0.03, 0.041], length: 0.17, thickness: 0.004, pitch: 17, yaw: 14, kind: 'setaceous' }, filament))
  for (let i = 0; i < 3; i++) {
    group.add(legPair({ base: [0.27 - i * 0.11, -0.03, 0.06], femur: 0.16, tibia: 0.20, thickness: 0.008, splay: 72, sweep: (i - 1) * 36, spines: false }, filament))
  }
  return finalize(group, {
    forewing: v(-0.09, 0.98, 0.35),
    hindwing: v(-0.096, 0.30, 0.13),
    tail: v(-1.47, -0.045, 0.16),
    eye: v(0.4, 0.047, 0.10),
    abdomen: v(-0.55, 0.03, 0),
  })
}
