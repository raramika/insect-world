import * as THREE from 'three'
import { antennaPair, finalize, legPair, registerWing } from '../kit'

/** Pterophorus pentadactyla. Each forewing has two plumes and each hindwing has three. */
export function buildWhitePlumeMothAdult() {
  const group = new THREE.Group()
  const body = new THREE.MeshStandardMaterial({ color: '#e8dfca', roughness: 0.87 })
  const membrane = new THREE.MeshStandardMaterial({ color: '#faf7ed', side: THREE.DoubleSide, roughness: 0.94 })
  const fringe = new THREE.MeshStandardMaterial({ color: '#e6dcc8', side: THREE.DoubleSide, roughness: 0.98 })
  const eye = new THREE.MeshStandardMaterial({ color: '#574b36', roughness: 0.54 })
  const v = (x: number, y: number, z: number) => new THREE.Vector3(x, y, z)
  const sphere = new THREE.SphereGeometry(1, 16, 10)

  function oval(name: string, center: THREE.Vector3, scale: THREE.Vector3, material = body) {
    const mesh = new THREE.Mesh(sphere, material)
    mesh.name = name
    mesh.position.copy(center)
    mesh.scale.copy(scale)
    group.add(mesh)
  }

  oval('head', v(0.44, 0.055, 0), v(0.1, 0.082, 0.085))
  oval('thorax', v(0.29, 0.035, 0), v(0.18, 0.095, 0.11))
  for (let i = 0; i < 7; i++) {
    const width = 0.088 - i * 0.009
    oval('abdomen-segment', v(0.1 - i * 0.11, -0.01, 0), v(0.091, width * 0.68, width))
  }
  group.add(antennaPair({ base: [0.48, 0.087, 0.052], length: 0.37, thickness: 0.006, yaw: 24, pitch: 12, kind: 'filiform' }, body))
  for (let i = 0; i < 3; i++) {
    group.add(legPair({ base: [0.35 - i * 0.085, -0.023, 0.061], femur: 0.17, tibia: 0.21,
      tarsus: 0.105, thickness: 0.008, splay: 57, sweep: (1 - i) * 32, spines: false }, body))
  }

  for (const side of [-1, 1] as const) {
    oval('eye', v(0.46, 0.08, side * 0.066), v(0.032, 0.033, 0.027), eye)
    for (const role of ['hind', 'fore'] as const) {
      const pivot = registerWing(new THREE.Group(), { side, role })
      pivot.position.copy(v(role === 'fore' ? 0.34 : 0.22, role === 'fore' ? 0.107 : 0.083, side * 0.057))
      const ends = role === 'fore' ? [[-0.04, 1.38], [-0.26, 1.3]] : [[-0.28, 1.21], [-0.44, 1.11], [-0.57, 0.95]]
      const featherPositions: number[] = []
      for (const [x, reach] of ends) {
        const tip = v(x, 0.02, reach * side)
        const geometry = new THREE.BufferGeometry()
        const outline = [v(0, 0, 0), v(x * 0.48 + 0.085, 0.01, reach * 0.54 * side),
          tip.clone().add(v(0.04, 0, -0.076 * side)), tip,
          tip.clone().add(v(-0.047, 0, -0.091 * side)), v(x * 0.48 - 0.059, 0.01, reach * 0.54 * side)]
        geometry.setAttribute('position', new THREE.Float32BufferAttribute(outline.flatMap(p => p.toArray()), 3))
        geometry.setIndex([0, 1, 5, 1, 2, 5, 2, 3, 4, 2, 4, 5])
        geometry.computeVertexNormals()
        const mesh = new THREE.Mesh(geometry, membrane)
        mesh.name = role + 'wing'
        pivot.add(mesh)

        for (let i = 0; i < 14; i++) {
          const t = 0.54 + i * 0.027
          const width = (1 - t) * 0.09 + 0.025
          for (const edge of [-1, 1]) {
            const root = v(x * t + edge * width, t * 0.02, reach * t * side)
            featherPositions.push(...root.toArray(), ...root.clone().add(v(-0.022, 0, side * 0.018)).toArray(),
              ...root.clone().add(v(edge * (0.035 + width * 0.34), 0, side * 0.048)).toArray())
          }
        }
      }
      const geometry = new THREE.BufferGeometry()
      geometry.setAttribute('position', new THREE.Float32BufferAttribute(featherPositions, 3))
      geometry.computeVertexNormals()
      const mesh = new THREE.Mesh(geometry, fringe)
      mesh.name = 'fringe'
      pivot.add(mesh)
      group.add(pivot)
    }
  }

  return finalize(group, {
    forewing: v(0.24, 0.12, 1.17), hindwing: v(-0.18, 0.1, 0.94),
    fringe: v(-0.25, 0.103, 0.84), antenna: v(0.64, 0.12, 0.14),
    thorax: v(0.29, 0.13, 0), abdomen: v(-0.32, 0.036, 0),
  })
}
