import * as THREE from 'three'
import { antennaPair, finalize, legPair } from '../kit'

/** Archaeognatha study: arched thorax, close-set eyes and elongated median filament. */
export function buildBristletailAdult() {
  const group = new THREE.Group()
  const shell = new THREE.MeshStandardMaterial({ color: '#8d7860', roughness: 0.7 })
  const band = new THREE.MeshStandardMaterial({ color: '#635343', roughness: 0.76 })
  const eye = new THREE.MeshStandardMaterial({ color: '#302720', roughness: 0.48 })
  const v = (x: number, y: number, z: number) => new THREE.Vector3(x, y, z)
  function oval(name: string, position: THREE.Vector3, scale: THREE.Vector3, material = shell) {
    const mesh = new THREE.Mesh(new THREE.SphereGeometry(1, 20, 12), material)
    mesh.name = name
    mesh.position.copy(position)
    mesh.scale.copy(scale)
    group.add(mesh)
  }
  function tail(points: THREE.Vector3[]) {
    const mesh = new THREE.Mesh(new THREE.TubeGeometry(new THREE.CatmullRomCurve3(points), 24, 0.006, 5, false), band)
    mesh.name = 'tail-filament'
    group.add(mesh)
  }
  oval('head', v(0.49, 0.047, 0), v(0.148, 0.117, 0.106))
  oval('thorax', v(0.26, 0.077, 0), v(0.239, 0.217, 0.15))
  oval('thorax', v(0.08, 0.077, 0), v(0.195, 0.174, 0.137), band)
  for (let i = 0; i < 9; i++) {
    const w = 0.131 - i * 0.011
    oval('abdomen-segment', v(-0.07 - 0.085 * i, 0.047 - 0.007 * i, 0), v(0.065, 0.98 * w, w), i % 3 === 1 ? band : shell)
  }
  group.add(antennaPair({ base: [0.54, 0.058, 0.073], length: 0.84, kind: 'filiform', pitch: 10, yaw: 18, thickness: 0.007 }, band))
  for (let i = 0; i < 3; i++) {
    group.add(legPair({ base: [0.37 - i * 0.13, -0.055, 0.094], femur: 0.14, tibia: 0.19, thickness: 0.014, splay: 70, sweep: (i - 1) * 31, spines: false }, band))
  }
  for (const side of [-1, 1]) {
    oval('compound-eye', v(0.52, 0.127, side * 0.040), v(0.067, 0.052, 0.044), eye)
    tail([v(-0.77, -0.015, side * 0.028), v(-1.05, -0.035, side * 0.10), v(-1.40, 0.016, side * 0.21)])
  }
  tail([v(-0.78, -0.005, 0), v(-1.23, 0.025, 0), v(-1.89, 0.092, 0)])
  return finalize(group, {
    thorax: v(0.26, 0.29, 0), eye: v(0.52, 0.165, 0.05),
    antenna: v(1.06, 0.13, 0.25), abdomen: v(-0.37, 0.12, 0.05),
    tail: v(-1.23, 0.025, 0),
  })
}
