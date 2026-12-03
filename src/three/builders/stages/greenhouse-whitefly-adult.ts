import * as THREE from 'three'
import { antennaPair, finalize, legPair, registerWing } from '../kit'

/** Trialeurodes vaporariorum adult, with powder-white wings held rooflike. */
export function buildGreenhouseWhiteflyAdult() {
  const group = new THREE.Group()
  const body = new THREE.MeshStandardMaterial({ color: '#e4d59b', roughness: 0.72 })
  const eye = new THREE.MeshStandardMaterial({ color: '#733b2e', roughness: 0.52 })
  const wing = new THREE.MeshStandardMaterial({ color: '#faf7ed', roughness: 0.93, side: THREE.DoubleSide })
  const v = (x: number, y: number, z: number) => new THREE.Vector3(x, y, z)
  function oval(name: string, x: number, y: number, z: number, a: number, b: number, c: number, material = body) {
    const mesh = new THREE.Mesh(new THREE.SphereGeometry(1, 16, 10), material)
    mesh.name = name
    mesh.position.set(x, y, z)
    mesh.scale.set(a, b, c)
    group.add(mesh)
  }
  oval('head', 0.48, 0.03, 0, 0.14, 0.109, 0.15)
  oval('thorax', 0.25, 0.01, 0, 0.18, 0.13, 0.16)
  for (let i = 0; i < 7; i++) {
    const w = 0.133 - i * 0.011
    oval('abdomen-segment', 0.07 - i * 0.088, -0.01, 0, 0.083, w * 0.63, w)
  }
  group.add(antennaPair({ base: [0.55, 0.056, 0.094], length: 0.31, thickness: 0.007, pitch: 8, yaw: 34, kind: 'filiform' }, body))
  for (let i = 0; i < 3; i++) {
    group.add(legPair({ base: [0.35 - i * 0.095, -0.06, 0.11], femur: 0.13, tibia: 0.15, tarsus: 0.075, thickness: 0.01, splay: 63, sweep: (i - 1) * 27, spines: false }, body))
  }
  for (const side of [-1, 1] as const) {
    for (const y of [0.068, 0.025]) oval('eye', 0.50, y, side * 0.128, 0.035, 0.027, 0.027, eye)
    for (const role of ['hind', 'fore'] as const) {
      const fore = role === 'fore'
      const pivot = registerWing(new THREE.Group(), { side, role })
      pivot.position.copy(v(fore ? 0.34 : 0.22, fore ? 0.145 : 0.117, side * 0.037))
      const k = fore ? 1 : 0.82
      // The outer edges slope downward from the dorsal ridge.
      const outline = [v(0, 0, 0), v(-0.12, -0.047, side * 0.17), v(-0.41, -0.132, side * 0.32),
        v(-0.83, -0.124, side * 0.31), v(-1.03, -0.062, side * 0.15), v(-0.88, -0.022, side * 0.034)]
        .map(point => point.multiplyScalar(k))
      const geometry = new THREE.BufferGeometry()
      geometry.setAttribute('position', new THREE.Float32BufferAttribute(outline.flatMap(point => point.toArray()), 3))
      geometry.setIndex([0, 1, 2, 0, 2, 3, 0, 3, 4, 0, 4, 5])
      geometry.computeVertexNormals()
      const mesh = new THREE.Mesh(geometry, wing)
      mesh.name = role + 'wing'
      pivot.add(mesh)
      group.add(pivot)
    }
  }
  return finalize(group, {
    forewing: v(-0.25, 0.054, 0.26), eye: v(0.50, 0.068, 0.155),
    antenna: v(0.70, 0.077, 0.19), thorax: v(0.26, 0.139, 0),
    abdomen: v(-0.42, -0.025, 0.074),
  })
}
