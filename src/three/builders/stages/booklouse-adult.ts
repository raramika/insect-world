import * as THREE from 'three'
import { antennaPair, finalize, legPair } from '../kit'

/** Wingless Liposcelis adult study. */
export function buildBooklouseAdult() {
  const group = new THREE.Group()
  const body = new THREE.MeshStandardMaterial({ color: '#c89260', roughness: 0.65 })
  const head = new THREE.MeshStandardMaterial({ color: '#a06a47', roughness: 0.57 })
  const dark = new THREE.MeshStandardMaterial({ color: '#4c3225', roughness: 0.65 })
  const v = (x: number, y: number, z: number) => new THREE.Vector3(x, y, z)
  function oval(name: string, pos: THREE.Vector3, scale: THREE.Vector3, mat = body) {
    const mesh = new THREE.Mesh(new THREE.SphereGeometry(1, 20, 12), mat)
    mesh.name = name
    mesh.position.copy(pos)
    mesh.scale.copy(scale)
    group.add(mesh)
  }
  oval('head', v(0.52, 0.015, 0), v(0.24, 0.096, 0.195), head)
  oval('postclypeus', v(0.66, 0.02, 0), v(0.11, 0.062, 0.126), head)
  oval('thorax', v(0.19, -0.004, 0), v(0.22, 0.078, 0.134))
  for (let i = 0; i < 8; i++) {
    const width = 0.106 + 0.11 * Math.sin((i + 1) * Math.PI / 9)
    oval('abdomen-segment', v(-0.02 - i * 0.094, 0, 0), v(0.09, width * 0.45, width))
  }
  for (const side of [-1, 1]) {
    for (const [x, y, z] of [[0.51, 0.044, 0.178], [0.55, 0.051, 0.176], [0.57, 0.026, 0.177]]) {
      oval('eye-facet', v(x, y, side * z), v(0.017, 0.018, 0.016), dark)
    }
    oval('hind-femur', v(0.01, -0.063, side * 0.171), v(0.092, 0.045, 0.054))
  }
  group.add(antennaPair({ base: [0.66, 0.014, 0.116], length: 0.57, thickness: 0.009, pitch: 5, yaw: 27, kind: 'filiform' }, head))
  for (let i = 0; i < 3; i++) {
    group.add(legPair({ base: [0.32 - 0.125 * i, -0.043, 0.096],
      femur: i === 2 ? 0.16 : 0.11, tibia: 0.143, tarsus: 0.075,
      thickness: i === 2 ? 0.023 : 0.014, splay: 68, sweep: (i - 1) * 33,
      spines: false,
    }, head))
  }
  return finalize(group, {
    head: v(0.56, 0.102, 0), eye: v(0.54, 0.05, 0.19),
    antenna: v(1.0, 0.048, 0.29), abdomen: v(-0.39, 0.09, 0),
    hindleg: v(0.01, -0.06, 0.21),
  })
}
