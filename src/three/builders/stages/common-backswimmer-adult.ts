import * as THREE from 'three'
import { antennaPair, finalize, legPair } from '../kit'

/** Notonecta glauca, showing the keeled back and the long, fringed hind oars. */
export function buildCommonBackswimmerAdult() {
  const group = new THREE.Group()
  const tan = new THREE.MeshStandardMaterial({ color: '#b8a786', roughness: 0.71 })
  const dark = new THREE.MeshStandardMaterial({ color: '#4e4434', roughness: 0.69 })
  const eye = new THREE.MeshStandardMaterial({ color: '#534337', roughness: 0.47 })
  const fringeMaterial = new THREE.MeshStandardMaterial({ color: '#756349', side: THREE.DoubleSide, roughness: 0.88 })
  const sphere = new THREE.SphereGeometry(1, 22, 14)
  const v = (x: number, y: number, z: number) => new THREE.Vector3(x, y, z)

  function oval(name: string, center: THREE.Vector3, scale: THREE.Vector3, material = tan) {
    const mesh = new THREE.Mesh(sphere, material)
    mesh.name = name
    mesh.position.copy(center)
    mesh.scale.copy(scale)
    group.add(mesh)
    return mesh
  }

  function tapered(name: string, from: THREE.Vector3, to: THREE.Vector3, root: number, tip: number) {
    const delta = to.clone().sub(from)
    const mesh = new THREE.Mesh(new THREE.CylinderGeometry(tip, root, delta.length(), 10), dark)
    mesh.name = name
    mesh.position.copy(from).lerp(to, 0.5)
    mesh.quaternion.setFromUnitVectors(v(0, 1, 0), delta.normalize())
    group.add(mesh)
  }

  oval('head', v(0.604, -0.003, 0), v(0.211, 0.157, 0.238))
  oval('pronotum', v(0.394, 0.031, 0), v(0.262, 0.155, 0.253))
  oval('abdomen', v(-0.259, -0.029, 0), v(0.612, 0.136, 0.239), dark)
  oval('dorsal-keel', v(-0.196, 0.145, 0), v(0.58, 0.087, 0.075))
  antennaPair({ base: [0.706, -0.076, 0.158], length: 0.083, thickness: 0.006,
    yaw: 28, pitch: -12, kind: 'setaceous' }, dark).children.slice().forEach(antenna => group.add(antenna))

  const fringe: number[] = []
  const anchors: Record<string, THREE.Vector3> = {
    head: v(0.657, 0.153, 0), eye: v(0.643, 0.077, 0.218),
    pronotum: v(0.39, 0.186, 0), abdomen: v(-0.41, -0.161, 0),
    forewing: v(-0.217, 0.172, 0.149),
  }

  for (const side of [-1, 1]) {
    oval('eye', v(0.644, 0.059, side * 0.194), v(0.123, 0.112, 0.063), eye)
    const shell = oval('forewing', v(-0.26, 0.095, side * 0.108), v(0.576, 0.095, 0.148))
    shell.rotation.y = side * 0.095

    const hip = v(0.178, -0.088, side * 0.155)
    const knee = v(0.035, -0.151, side * 0.627)
    const ankle = v(-0.48, -0.165, side * 1.14)
    const tip = v(-0.748, -0.159, side * 1.43)
    tapered('hindleg', hip, knee, 0.041, 0.03)
    tapered('hindleg', knee, ankle, 0.029, 0.02)
    tapered('hindleg', ankle, tip, 0.022, 0.009)

    for (const [from, to] of [[knee, ankle], [ankle, tip]]) {
      for (let i = 1; i < 13; i++) {
        const root = from.clone().lerp(to, i / 13)
        fringe.push(...root.toArray(), ...root.clone().add(v(0.016, 0, side * 0.014)).toArray(),
          ...root.clone().add(v(-0.041, -0.01, side * 0.051)).toArray())
      }
    }
    if (side === 1) anchors.hindleg = knee.clone().lerp(ankle, 0.66).add(v(0, 0.021, 0))
  }

  const hairs = new THREE.BufferGeometry()
  hairs.setAttribute('position', new THREE.Float32BufferAttribute(fringe, 3))
  hairs.computeVertexNormals()
  const fringeMesh = new THREE.Mesh(hairs, fringeMaterial)
  fringeMesh.name = 'hindleg-fringe'
  group.add(fringeMesh)
  for (let i = 0; i < 2; i++) {
    group.add(legPair({ base: [0.487 - i * 0.18, -0.093, 0.158],
      femur: 0.21, tibia: 0.233, tarsus: 0.104, thickness: 0.016,
      splay: 61, sweep: 24 - i * 43, spines: false }, dark))
  }

  return finalize(group, anchors)
}
