import * as THREE from 'three'
import { finalize, legPair } from '../kit'

/** Nepa apiculata at rest, with grasping forelegs and a paired breathing siphon. */
export function buildOvalWaterScorpionAdult() {
  const group = new THREE.Group()
  const shell = new THREE.MeshStandardMaterial({ color: '#4e4033', roughness: 0.87 })
  const limb = new THREE.MeshStandardMaterial({ color: '#695439', roughness: 0.8 })
  const eyes = new THREE.MeshStandardMaterial({ color: '#26211c', roughness: 0.51 })
  const sphere = new THREE.SphereGeometry(1, 20, 12)
  const v = (x: number, y: number, z: number) => new THREE.Vector3(x, y, z)

  function oval(name: string, center: THREE.Vector3, scale: THREE.Vector3, material = shell) {
    const mesh = new THREE.Mesh(sphere, material)
    mesh.name = name
    mesh.position.copy(center)
    mesh.scale.copy(scale)
    group.add(mesh)
  }

  function segment(name: string, from: THREE.Vector3, to: THREE.Vector3, base: number, tip: number) {
    const delta = to.clone().sub(from)
    const mesh = new THREE.Mesh(new THREE.CylinderGeometry(tip, base, delta.length(), 9), limb)
    mesh.name = name
    mesh.position.copy(from).lerp(to, 0.5)
    mesh.quaternion.setFromUnitVectors(v(0, 1, 0), delta.normalize())
    group.add(mesh)
  }

  oval('head', v(0.61, 0.029, 0), v(0.15, 0.084, 0.141))
  oval('thorax', v(0.4, 0.027, 0), v(0.255, 0.12, 0.278))
  oval('abdomen', v(-0.23, -0.018, 0), v(0.63, 0.11, 0.35))
  for (const side of [-1, 1]) {
    oval('eye', v(0.65, 0.064, side * 0.11), v(0.054, 0.041, 0.042), eyes)
    oval('forewing', v(-0.239, 0.069, side * 0.132), v(0.54, 0.049, 0.175))
    segment('foreleg', v(0.51, -0.033, side * 0.15), v(0.78, -0.045, side * 0.29), 0.051, 0.045)
    segment('foreleg', v(0.78, -0.045, side * 0.29), v(1.13, -0.05, side * 0.39), 0.065, 0.044)
    segment('foreleg-claw', v(1.13, -0.05, side * 0.39), v(0.94, -0.083, side * 0.23), 0.03, 0.009)
    segment('siphon', v(-0.79, -0.011, side * 0.024), v(-1.67, 0.031, side * 0.027), 0.026, 0.012)
  }

  for (let index = 0; index < 2; index++) {
    group.add(legPair({
      base: [0.28 - index * 0.24, -0.06, 0.2], femur: 0.24, tibia: 0.25, tarsus: 0.135,
      thickness: 0.018, splay: 65, sweep: 10 - index * 33, spines: false,
    }, limb))
  }

  return finalize(group, {
    head: v(0.62, 0.112, 0), eye: v(0.65, 0.09, 0.14), thorax: v(0.405, 0.147, 0),
    foreleg: v(1.06, -0.005, 0.37), forewing: v(-0.26, 0.118, 0.14),
    siphon: v(-1.29, 0.028, 0.027),
  })
}
