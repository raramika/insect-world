import * as THREE from 'three'
import { antennaPair, finalize, legPair, registerWing } from '../kit'

/** Male Trachelophorus giraffa, with an elongated prothorax and red elytra. */
export function buildGiraffeWeevilAdult() {
  const group = new THREE.Group()
  const black = new THREE.MeshStandardMaterial({ color: '#302322', roughness: 0.44 })
  const red = new THREE.MeshStandardMaterial({ color: '#bb3227', roughness: 0.49 })
  const eye = new THREE.MeshStandardMaterial({ color: '#151415', roughness: 0.29 })
  const sphere = new THREE.SphereGeometry(1, 24, 14)
  const v = (x: number, y: number, z: number) => new THREE.Vector3(x, y, z)

  function oval(parent: THREE.Group, name: string, center: THREE.Vector3, scale: THREE.Vector3, material: THREE.Material) {
    const mesh = new THREE.Mesh(sphere, material)
    mesh.name = name
    mesh.position.copy(center)
    mesh.scale.copy(scale)
    parent.add(mesh)
    return mesh
  }

  oval(group, 'abdomen', v(-0.38, 0.025, 0), v(0.54, 0.19, 0.265), black)
  oval(group, 'thorax', v(0.14, 0.065, 0), v(0.28, 0.191, 0.218), black)
  const base = v(0.23, 0.15, 0)
  const tip = v(1.06, 0.43, 0)
  const axis = tip.clone().sub(base)
  const neck = new THREE.Mesh(new THREE.CylinderGeometry(0.089, 0.126, axis.length(), 16), black)
  neck.name = 'prothorax'
  neck.position.copy(base).lerp(tip, 0.5)
  neck.quaternion.setFromUnitVectors(v(0, 1, 0), axis.normalize())
  group.add(neck)

  oval(group, 'head', v(1.15, 0.437, 0), v(0.156, 0.103, 0.119), black)
  oval(group, 'rostrum', v(1.3, 0.408, 0), v(0.123, 0.059, 0.072), black)
  group.add(antennaPair({ base: [1.32, 0.423, 0.052], length: 0.3, thickness: 0.008, yaw: 43, pitch: 5, kind: 'clavate' }, black))
  for (const side of [-1, 1] as const) {
    oval(group, 'eye', v(1.16, 0.472, side * 0.103), v(0.046, 0.044, 0.035), eye)
    const elytron = registerWing(new THREE.Group(), { role: 'fore', side })
    elytron.position.copy(v(0.05, 0.15, side * 0.08))
    const shell = oval(elytron, 'elytra', v(-0.46, 0, side * 0.055), v(0.51, 0.137, 0.136), red)
    shell.rotation.y = side * -0.08
    group.add(elytron)
  }

  for (let i = 0; i < 3; i++) {
    group.add(legPair({ base: [0.27 - i * 0.19, -0.017, 0.165], femur: 0.28,
      tibia: 0.28, tarsus: 0.126, thickness: 0.018, splay: 57, sweep: (1 - i) * 32, spines: false }, black))
  }

  return finalize(group, {
    prothorax: v(0.69, 0.409, 0), head: v(1.15, 0.534, 0),
    rostrum: v(1.33, 0.461, 0), antenna: v(1.48, 0.447, 0.14),
    elytra: v(-0.37, 0.285, 0.15), thorax: v(0.17, 0.21, 0.13),
  })
}
