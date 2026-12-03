import * as THREE from 'three'
import { antennaPair, finalize, legPair } from '../kit'

/** Cercopis vulnerata adult, with red marks on dark folded forewings. */
export function buildRedAndBlackFroghopperAdult() {
  const group = new THREE.Group()
  const dark = new THREE.MeshStandardMaterial({ color: '#27252c', roughness: 0.47 })
  const red = new THREE.MeshStandardMaterial({ color: '#c7322d', roughness: 0.56, side: THREE.DoubleSide })
  const eye = new THREE.MeshStandardMaterial({ color: '#473139', roughness: 0.49 })
  const sphere = new THREE.SphereGeometry(1, 22, 14)
  const v = (x: number, y: number, z: number) => new THREE.Vector3(x, y, z)

  function oval(name: string, center: THREE.Vector3, scale: THREE.Vector3, material = dark) {
    const mesh = new THREE.Mesh(sphere, material)
    mesh.name = name
    mesh.position.copy(center)
    mesh.scale.copy(scale)
    group.add(mesh)
  }

  oval('head', v(0.59, 0.025, 0), v(0.169, 0.117, 0.233))
  oval('pronotum', v(0.365, 0.04, 0), v(0.257, 0.176, 0.292))
  oval('abdomen', v(-0.289, -0.054, 0), v(0.571, 0.157, 0.268))
  const shellX = -0.27
  const shellY = 0.081
  const shellZ = 0.129
  const rx = 0.634
  const ry = 0.158
  const rz = 0.147

  for (const side of [-1, 1]) {
    oval('eye', v(0.603, 0.076, side * 0.196), v(0.069, 0.066, 0.05), eye)
    oval('forewing', v(shellX, shellY, side * shellZ), v(rx, ry, rz))
    const surface = (x: number, offset: number) => v(x,
      shellY + 0.004 + ry * Math.sqrt(Math.max(0, 1 - ((x - shellX) / rx) ** 2 - (offset / rz) ** 2)),
      side * (shellZ + offset))

    const patches = [
      [v(0.09, 0, -0.07), v(0.175, 0, 0.035), v(0.054, 0, 0.104), v(-0.01, 0, 0.018)],
      [v(-0.282, 0, -0.102), v(-0.226, 0, -0.02), v(-0.268, 0, 0.058), v(-0.394, 0, 0.015)],
      [v(-0.56, 0, -0.111), v(-0.45, 0, -0.061), v(-0.53, 0, 0.103),
        v(-0.638, 0, 0.106), v(-0.633, 0, -0.016), v(-0.688, 0, -0.103)],
    ]
    for (const marks of patches) {
      const geometry = new THREE.BufferGeometry()
      const center = marks.reduce((sum, point) => sum.add(point), v(0, 0, 0)).multiplyScalar(1 / marks.length)
      const ring = [center, ...marks].map(point => surface(point.x, point.z))
      geometry.setAttribute('position', new THREE.Float32BufferAttribute(ring.flatMap(point => point.toArray()), 3))
      geometry.setIndex(marks.flatMap((_, index) => [0, index + 1, (index + 1) % marks.length + 1]))
      geometry.computeVertexNormals()
      const patch = new THREE.Mesh(geometry, red)
      patch.name = 'wing-marking'
      group.add(patch)
    }
  }

  group.add(antennaPair({ base: [0.69, 0.077, 0.147], length: 0.163, thickness: 0.006,
    yaw: 39, pitch: 9, kind: 'setaceous' }, dark))
  for (let i = 0; i < 3; i++) {
    const hind = i === 2
    group.add(legPair({ base: [0.438 - i * 0.157, -0.079, 0.179],
      femur: hind ? 0.258 : 0.17, tibia: hind ? 0.339 : 0.21,
      tarsus: 0.103, thickness: hind ? 0.019 : 0.012, splay: 59, sweep: (1 - i) * 35, spines: hind }, dark))
  }

  return finalize(group, {
    head: v(0.609, 0.146, 0), eye: v(0.61, 0.11, 0.235), pronotum: v(0.373, 0.22, 0),
    forewing: v(-0.29, 0.244, 0.13), wingBand: v(-0.567, 0.218, 0.144), abdomen: v(-0.37, -0.19, 0),
  })
}
