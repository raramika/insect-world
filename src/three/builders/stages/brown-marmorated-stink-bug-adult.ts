import * as THREE from 'three'
import { finalize, legPair } from '../kit'

/** Halyomorpha halys adult in resting posture, with banded antennae and abdomen margins. */
export function buildBrownMarmoratedStinkBugAdult() {
  const group = new THREE.Group()
  const brown = new THREE.MeshStandardMaterial({ color: '#79604a', roughness: 0.88 })
  const dark = new THREE.MeshStandardMaterial({ color: '#3d2e25', roughness: 0.76 })
  const pale = new THREE.MeshStandardMaterial({ color: '#d8c1a3', roughness: 0.87 })
  const wing = new THREE.MeshStandardMaterial({ color: '#8c735a', roughness: 0.84, side: THREE.DoubleSide })
  const v = (x: number, y: number, z: number) => new THREE.Vector3(x, y, z)
  const sphere = new THREE.SphereGeometry(1, 20, 12)

  function oval(name: string, x: number, y: number, z: number, length: number, height: number, width: number, material = brown) {
    const mesh = new THREE.Mesh(sphere, material)
    mesh.name = name
    mesh.position.set(x, y, z)
    mesh.scale.set(length, height, width)
    group.add(mesh)
  }

  function panel(name: string, points: THREE.Vector3[]) {
    const geometry = new THREE.BufferGeometry()
    geometry.setAttribute('position', new THREE.Float32BufferAttribute(points.flatMap(point => point.toArray()), 3))
    geometry.setIndex(points.flatMap((_, i) => i > 1 ? [0, i - 1, i] : []))
    geometry.computeVertexNormals()
    const mesh = new THREE.Mesh(geometry, wing)
    mesh.name = name
    group.add(mesh)
  }

  oval('head', 0.73, 0.018, 0, 0.18, 0.098, 0.16)
  oval('thorax', 0.43, 0, 0, 0.3, 0.15, 0.47)
  oval('abdomen', -0.26, -0.04, 0, 0.69, 0.145, 0.48)
  panel('scutellum', [v(0.3, 0.16, -0.28), v(0.3, 0.16, 0.28), v(-0.36, 0.119, 0)])

  for (const side of [-1, 1]) {
    oval('eye', 0.68, 0.067, side * 0.14, 0.06, 0.055, 0.045, dark)
    panel('forewing', [v(0.31, 0.138, side * 0.24), v(0.18, 0.093, side * 0.397),
      v(-0.48, 0.07, side * 0.373), v(-0.86, 0.049, side * 0.14),
      v(-0.75, 0.095, 0), v(-0.38, 0.111, side * 0.05)])
    for (let i = 0; i < 8; i++) {
      const x = 0.22 - i * 0.135
      const z = 0.48 * Math.sqrt(1 - ((x + 0.26) / 0.69) ** 2)
      oval('abdomen-margin', x, -0.006, side * z, 0.079, 0.047, 0.051, i % 2 ? dark : pale)
    }
    const joints = [v(0.82, 0.04, side * 0.108), v(0.95, 0.06, side * 0.24),
      v(1.06, 0.084, side * 0.4), v(1.17, 0.092, side * 0.501), v(1.31, 0.11, side * 0.578)]
    const antenna = new THREE.Group()
    antenna.name = "antenna"
    antenna.userData.base = joints[0].toArray()
    for (let i = 0; i < joints.length - 1; i++) {
      const from = joints[i]
      const to = joints[i + 1]
      const delta = to.clone().sub(from)
      const segment = new THREE.Mesh(
        new THREE.CylinderGeometry(0.011, 0.016, delta.length(), 8),
        i < 2 ? brown : dark,
      )
      if (i >= 2) {
        segment.material = dark
        const band = new THREE.Mesh(new THREE.CylinderGeometry(0.0125, 0.0155, delta.length() * 0.29, 8), pale)
        band.position.y = -delta.length() * 0.27
        segment.add(band)
      }
      segment.name = 'antenna-segment'
      segment.position.copy(from).lerp(to, 0.5)
      segment.quaternion.setFromUnitVectors(v(0, 1, 0), delta.normalize())
      antenna.add(segment)
    }
    group.add(antenna)
  }

  for (let i = 0; i < 3; i++) {
    group.add(legPair({ base: [0.5 - i * 0.14, -0.07, 0.24],
      femur: 0.24, tibia: 0.29, tarsus: 0.12, thickness: 0.018,
      splay: 65, sweep: (1 - i) * 31, spines: false }, brown))
  }

  return finalize(group, {
    antenna: v(1.13, 0.09, 0.48), eye: v(0.7, 0.09, 0.16),
    thorax: v(0.48, 0.145, 0.23), scutellum: v(0.09, 0.148, 0),
    forewing: v(-0.41, 0.09, 0.25), abdomen: v(-0.45, 0.044, 0.48),
  })
}
