import * as THREE from 'three'
import { antennaPair, finalize, legPair } from '../kit'

/** Green adult Mantis religiosa, with contrasting ocellar marks on the inner forecoxae. */
export function buildEuropeanMantisAdult() {
  const group = new THREE.Group()
  const green = new THREE.MeshStandardMaterial({ color: '#758c44', roughness: 0.69 })
  const wing = new THREE.MeshStandardMaterial({ color: '#64773d', roughness: 0.78 })
  const dark = new THREE.MeshStandardMaterial({ color: '#242723', roughness: 0.76 })
  const ivory = new THREE.MeshStandardMaterial({ color: '#e5dfb8', roughness: 0.71 })
  const eyes = new THREE.MeshStandardMaterial({ color: '#95a865', roughness: 0.46 })
  const v = (x: number, y: number, z: number) => new THREE.Vector3(x, y, z)
  const sphere = new THREE.SphereGeometry(1, 20, 12)

  function oval(name: string, center: THREE.Vector3, shape: THREE.Vector3, material = green) {
    const mesh = new THREE.Mesh(sphere, material)
    mesh.name = name
    mesh.position.copy(center)
    mesh.scale.copy(shape)
    group.add(mesh)
  }

  function tapered(name: string, from: THREE.Vector3, to: THREE.Vector3, base: number, tip: number) {
    const delta = to.clone().sub(from)
    const mesh = new THREE.Mesh(new THREE.CylinderGeometry(tip, base, delta.length(), 12), green)
    mesh.name = name
    mesh.position.copy(from).lerp(to, 0.5)
    mesh.quaternion.setFromUnitVectors(v(0, 1, 0), delta.normalize())
    group.add(mesh)
  }

  oval('head', v(0.863, 0.243, 0), v(0.129, 0.124, 0.172))
  tapered('prothorax', v(0.149, 0.019, 0), v(0.791, 0.212, 0), 0.111, 0.071)
  oval('thorax', v(0.045, 0.016, 0), v(0.214, 0.128, 0.144))
  oval('abdomen', v(-0.523, -0.033, 0), v(0.62, 0.152, 0.186))
  group.add(antennaPair({ base: [0.947, 0.325, 0.076], length: 0.65, thickness: 0.007,
    yaw: 31, pitch: 16, kind: 'filiform' }, green))

  for (const side of [-1, 1]) {
    oval('eye', v(0.891, 0.268, side * 0.138), v(0.083, 0.101, 0.074), eyes)
    oval('forewing', v(-0.539, 0.101, side * 0.082), v(0.628, 0.064, 0.106), wing)
    const coxaBase = v(0.719, 0.154, side * 0.067)
    const coxaTip = v(0.635, -0.153, side * 0.261)
    const femurTip = v(1.073, -0.031, side * 0.324)
    tapered('coxa', coxaBase, coxaTip, 0.066, 0.056)
    const coxaMark = coxaBase.clone().lerp(coxaTip, 0.56).add(v(0.018, -0.012, side * -0.051))
    oval('coxa-mark', coxaMark, v(0.044, 0.064, 0.012), dark)
    oval('coxa-mark-center', coxaMark.clone().add(v(0, 0, side * -0.011)), v(0.018, 0.026, 0.006), ivory)
    tapered('foreleg', coxaTip, femurTip, 0.083, 0.045)
    tapered('foreleg', femurTip, v(0.837, -0.209, side * 0.303), 0.037, 0.015)
    for (let i = 1; i <= 4; i++) {
      const base = coxaTip.clone().lerp(femurTip, i / 5).add(v(0, -0.044, 0))
      tapered('foreleg-spine', base, base.clone().add(v(0.028, -0.06 + i * 0.005, 0)), 0.013, 0.001)
    }
  }

  for (let i = 0; i < 2; i++) {
    group.add(legPair({ base: [0.15 - i * 0.236, -0.062, 0.109],
      femur: 0.26, tibia: 0.35, tarsus: 0.145, thickness: 0.013, splay: 62,
      sweep: 7 - i * 43, spines: false }, green))
  }

  return finalize(group, {
    head: v(0.912, 0.366, 0), antenna: v(1.189, 0.418, 0.232), prothorax: v(0.45, 0.195, 0),
    foreleg: v(0.923, -0.07, 0.304), coxaMark: v(0.69, -0.029, 0.113), forewing: v(-0.515, 0.166, 0.101),
  })
}
