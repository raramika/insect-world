import * as THREE from 'three'
import { antennaPair, finalize, legPair, registerWing } from '../kit'

/** Male Lucanus cervus. The toothed mandibles grow from the head, ahead of the antennae. */
export function buildEuropeanStagBeetleAdult() {
  const group = new THREE.Group()
  const dark = new THREE.MeshStandardMaterial({ color: '#332a27', roughness: 0.55 })
  const chestnut = new THREE.MeshStandardMaterial({ color: '#793b2d', roughness: 0.48 })
  const jaw = new THREE.MeshStandardMaterial({ color: '#643024', roughness: 0.53 })
  const sphere = new THREE.SphereGeometry(1, 22, 14)
  const v = (x: number, y: number, z: number) => new THREE.Vector3(x, y, z)

  function oval(parent: THREE.Group, name: string, center: THREE.Vector3, scale: THREE.Vector3, material = dark) {
    const mesh = new THREE.Mesh(sphere, material)
    mesh.name = name
    mesh.position.copy(center)
    mesh.scale.copy(scale)
    parent.add(mesh)
  }

  function tine(from: THREE.Vector3, to: THREE.Vector3, size: number) {
    const direction = to.clone().sub(from)
    const mesh = new THREE.Mesh(new THREE.CylinderGeometry(size * 0.16, size, direction.length(), 10), jaw)
    mesh.name = 'mandible-tooth'
    mesh.position.copy(from).lerp(to, 0.5)
    mesh.quaternion.setFromUnitVectors(v(0, 1, 0), direction.normalize())
    group.add(mesh)
  }

  oval(group, 'head', v(0.61, 0.015, 0), v(0.292, 0.172, 0.333))
  oval(group, 'pronotum', v(0.22, 0.025, 0), v(0.305, 0.219, 0.391))
  oval(group, 'abdomen', v(-0.438, -0.035, 0), v(0.564, 0.192, 0.344))
  group.add(antennaPair({ base: [0.68, 0.068, 0.298], length: 0.36, thickness: 0.012,
    yaw: 58, pitch: 8, kind: 'geniculate' }, dark))
  for (const side of [-1, 1] as const) {
    oval(group, 'eye', v(0.599, 0.096, side * 0.303), v(0.057, 0.061, 0.038))
    const points = [v(0.78, 0.021, side * 0.22), v(0.99, 0.036, side * 0.29),
      v(1.22, 0.047, side * 0.275), v(1.45, 0.064, side * 0.21), v(1.63, 0.084, side * 0.118)]
    const path = new THREE.CatmullRomCurve3(points)
    const mandible = new THREE.Mesh(new THREE.TubeGeometry(path, 24, 0.057, 10, false), jaw)
    mandible.name = 'mandible'
    group.add(mandible)
    tine(points[2], v(1.17, 0.092, side * 0.116), 0.051)
    tine(points[3], v(1.45, 0.108, side * 0.085), 0.041)
    tine(points[4], v(1.69, 0.108, side * 0.051), 0.039)
    const elytron = registerWing(new THREE.Group(), { side, role: 'fore' })
    elytron.position.copy(v(0.095, 0.074, side * 0.138))
    oval(elytron, 'elytra', v(-0.52, 0.079, side * 0.017), v(0.572, 0.15, 0.167), chestnut)
    group.add(elytron)
  }
  for (let i = 0; i < 3; i++) {
    group.add(legPair({ base: [0.38 - i * 0.234, -0.101, 0.261],
      femur: 0.298, tibia: 0.332, tarsus: 0.17, thickness: 0.023,
      splay: 64, sweep: (1 - i) * 34, spines: false }, dark))
  }

  return finalize(group, {
    mandible: v(1.24, 0.095, 0.272), head: v(0.64, 0.187, 0),
    pronotum: v(0.26, 0.241, 0), antenna: v(0.79, 0.12, 0.49),
    elytra: v(-0.44, 0.298, 0.155), abdomen: v(-0.71, -0.131, 0.154),
  })
}
