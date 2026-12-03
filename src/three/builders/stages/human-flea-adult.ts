import * as THREE from 'three'
import { antennaPair, finalize, legPair } from '../kit'

/** Pulex irritans adult study: laterally compressed, wingless, with enlarged hind legs. */
export function buildHumanFleaAdult() {
  const group = new THREE.Group()
  const shell = new THREE.MeshStandardMaterial({ color: '#743f29', roughness: 0.44 })
  const dark = new THREE.MeshStandardMaterial({ color: '#43271e', roughness: 0.58 })
  const v = (x: number, y: number, z: number) => new THREE.Vector3(x, y, z)
  const oval = (name: string, position: THREE.Vector3, scale: THREE.Vector3, material = shell) => {
    const part = new THREE.Mesh(new THREE.SphereGeometry(1, 20, 14), material)
    part.name = name
    part.position.copy(position)
    part.scale.copy(scale)
    group.add(part)
  }
  oval('head', v(0.55, 0.10, 0), v(0.21, 0.24, 0.102))
  oval('thorax', v(0.23, 0, 0), v(0.24, 0.29, 0.115))
  for (let i = 0; i < 8; i++) {
    const dome = Math.sin((i + 2) * Math.PI / 11)
    oval('abdomen-segment', v(0.04 - i * 0.105, 0.065, 0), v(0.135, 0.13 + 0.25 * dome, 0.065 + 0.059 * dome))
  }
  for (const side of [-1, 1]) {
    oval('eye', v(0.62, 0.155, side * 0.086), v(0.041, 0.044, 0.026), dark)
    oval('hind-coxa', v(0.06, -0.20, side * 0.09), v(0.11, 0.14, 0.053))
  }
  group.add(antennaPair({ base: [0.49, 0.15, 0.087], length: 0.08, thickness: 0.009, pitch: 15, yaw: 35, kind: 'clavate' }, dark))
  for (let i = 0; i < 3; i++) {
    const hind = i === 2
    group.add(legPair({
      base: [0.42 - i * 0.17, -0.19, 0.086],
      femur: hind ? 0.36 : 0.17,
      tibia: hind ? 0.52 : 0.20,
      tarsus: hind ? 0.29 : 0.13,
      thickness: hind ? 0.038 : 0.021,
      splay: 32 + i * 9,
      sweep: -23 + i * 35,
      spines: false,
    }, dark))
  }
  return finalize(group, {
    head: v(0.53, 0.19, 0.078), eye: v(0.62, 0.155, 0.11),
    thorax: v(0.24, 0.20, 0.08), abdomen: v(-0.38, 0.35, 0.075),
    hindleg: v(0.08, -0.23, 0.13),
  })
}
