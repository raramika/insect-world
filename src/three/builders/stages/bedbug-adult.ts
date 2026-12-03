import * as THREE from 'three'
import { antennaPair, finalize, legPair } from '../kit'

/** Unfed adult Cimex lectularius, with a flattened abdomen and vestigial wing pads. */
export function buildBedbugAdult() {
  const group = new THREE.Group()
  const cuticle = new THREE.MeshStandardMaterial({ color: '#935135', roughness: 0.75 })
  const abdomen = new THREE.MeshStandardMaterial({ color: '#ad6849', roughness: 0.81 })
  const eye = new THREE.MeshStandardMaterial({ color: '#341d19', roughness: 0.49 })
  const sphere = new THREE.SphereGeometry(1, 20, 12)

  function oval(name: string, position: [number, number, number], scale: [number, number, number], material = cuticle) {
    const mesh = new THREE.Mesh(sphere, material)
    mesh.name = name
    mesh.position.set(...position)
    mesh.scale.set(...scale)
    group.add(mesh)
  }

  oval('head', [0.71, 0, 0], [0.16, 0.086, 0.135])
  oval('pronotum', [0.53, 0, 0], [0.18, 0.098, 0.26])
  const widths = [0.24, 0.32, 0.37, 0.39, 0.38, 0.34, 0.27, 0.17]
  widths.forEach((width, index) => {
    oval('abdomen-segment', [0.34 - 0.133 * index, 0, 0], [0.108, width * 0.27, width], abdomen)
  })

  for (const side of [-1, 1]) {
    oval('eye', [0.721, 0.045, side * 0.12], [0.034, 0.034, 0.028], eye)
    oval('wing-pad', [0.38, 0.06, side * 0.115], [0.11, 0.046, 0.109])
  }

  group.add(antennaPair({
    base: [0.78, 0.024, 0.072], length: 0.36, thickness: 0.012, yaw: 39, pitch: 7, kind: 'filiform',
  }, cuticle))

  for (let index = 0; index < 3; index++) {
    group.add(legPair({
      base: [0.56 - 0.105 * index, -0.028, 0.147],
      femur: 0.16, tibia: 0.19, tarsus: 0.105, thickness: 0.017,
      splay: 67, sweep: (1 - index) * 34, spines: false,
    }, cuticle))
  }

  const v = (x: number, y: number, z: number) => new THREE.Vector3(x, y, z)
  return finalize(group, {
    head: v(0.71, 0.08, 0),
    eye: v(0.721, 0.061, 0.14),
    thorax: v(0.53, 0.098, 0),
    wing: v(0.38, 0.101, 0.115),
    abdomen: v(-0.2, 0.103, 0),
  })
}
