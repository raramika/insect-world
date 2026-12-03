import * as THREE from 'three'
import { antennaPair, finalize, legPair, wing } from '../kit'

/** Panorpa communis male, with a long rostrum and a raised abdominal tip. */
export function buildCommonScorpionflyAdult() {
  const group = new THREE.Group()
  const tan = new THREE.MeshStandardMaterial({ color: '#8f6e43', roughness: 0.72 })
  const dark = new THREE.MeshStandardMaterial({ color: '#40302b', roughness: 0.61 })
  const orange = new THREE.MeshStandardMaterial({ color: '#a54c33', roughness: 0.64 })
  const membrane = new THREE.MeshStandardMaterial({ color: '#ead8b3', transparent: true, opacity: 0.61, side: THREE.DoubleSide })
  const markings = new THREE.MeshStandardMaterial({ color: '#514033', roughness: 0.84, side: THREE.DoubleSide })
  const sphere = new THREE.SphereGeometry(1, 18, 12)
  const v = (x: number, y: number, z: number) => new THREE.Vector3(x, y, z)

  function oval(name: string, center: THREE.Vector3, scale: THREE.Vector3, material = tan) {
    const mesh = new THREE.Mesh(sphere, material)
    mesh.name = name
    mesh.position.copy(center)
    mesh.scale.copy(scale)
    group.add(mesh)
    return mesh
  }

  oval('head', v(0.539, 0.074, 0), v(0.153, 0.126, 0.138))
  oval('thorax', v(0.299, 0.047, 0), v(0.239, 0.157, 0.145))
  const beak = oval('rostrum', v(0.682, -0.007, 0), v(0.18, 0.049, 0.057), dark)
  beak.rotation.z = -0.42
  const abdomen = [v(0.101, 0, 0), v(-0.067, -0.008, 0), v(-0.24, -0.026, 0),
    v(-0.414, -0.027, 0), v(-0.589, 0.002, 0), v(-0.742, 0.082, 0), v(-0.865, 0.213, 0), v(-0.896, 0.36, 0)]
  for (const [i, center] of abdomen.entries()) {
    const radius = 0.101 - i * 0.005
    const segment = oval('abdomen-segment', center, v(0.122, radius, radius), i > 4 ? orange : tan)
    const axis = (abdomen[i + 1] ?? center).clone().sub(abdomen[i - 1] ?? center).normalize()
    segment.quaternion.setFromUnitVectors(v(1, 0, 0), axis)
  }
  oval('tail', v(-0.87, 0.475, 0), v(0.087, 0.112, 0.079), orange)
  for (const side of [-1, 1]) {
    oval('eye', v(0.555, 0.114, side * 0.115), v(0.062, 0.074, 0.047), dark)
    const clasp = oval('clasper', v(-0.814, 0.533, side * 0.058), v(0.071, 0.031, 0.028), orange)
    clasp.rotation.z = 0.33
  }
  group.add(antennaPair({ base: [0.618, 0.136, 0.067], length: 0.68, thickness: 0.007,
    yaw: 31, pitch: 14, kind: 'filiform' }, dark))
  for (let i = 0; i < 3; i++) {
    group.add(legPair({ base: [0.459 - i * 0.128, -0.06, 0.102], femur: 0.213, tibia: 0.28,
      tarsus: 0.136, thickness: 0.012, splay: 64, sweep: (1 - i) * 31, spines: false }, tan))
  }

  const outline: [number, number][] = [[0, 0.05], [0.19, 0.44], [0.4, 0.7], [0.64, 1], [0.87, 0.74], [1, 0.07]]
  const disc = new THREE.CircleGeometry(1, 16)
  const anchors: Record<string, THREE.Vector3> = {
    rostrum: v(0.762, -0.02, 0), antenna: v(0.91, 0.218, 0.23),
    thorax: v(0.299, 0.204, 0), tail: v(-0.864, 0.571, 0),
  }

  for (const side of [-1, 1] as const) {
    for (const role of ['fore', 'hind'] as const) {
      const fore = role === 'fore'
      const length = fore ? 1.49 : 1.37
      const pivot = wing({ base: [fore ? 0.385 : 0.17, fore ? 0.174 : 0.14, 0.097],
        length, width: fore ? 0.355 : 0.37, spread: 180, sweep: fore ? 34 : 45, tilt: 4, outline, role,
      }, membrane, dark, side, 11)

      for (const [x, z, width, depth] of [[0.26, 0.021, 0.057, 0.027], [0.49, -0.036, 0.044, 0.052],
        [0.66, 0.034, 0.064, 0.096], [0.85, 0.014, 0.059, 0.076], [0.957, -0.002, 0.038, 0.03]]) {
        const mark = new THREE.Mesh(disc, markings)
        mark.name = 'wing-marking'
        mark.rotation.x = -Math.PI / 2
        mark.scale.set(width, depth, 1)
        mark.position.set(x * length, 0.0145, z)
        pivot.add(mark)
      }

      group.add(pivot)
      if (side === 1) anchors[fore ? 'forewing' : 'hindwing'] = pivot.localToWorld(v(length * 0.66, 0.019, 0.034))
    }
  }

  return finalize(group, anchors)
}
