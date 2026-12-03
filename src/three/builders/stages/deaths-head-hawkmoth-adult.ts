import * as THREE from 'three'
import { antennaPair, finalize, legPair, wing } from '../kit'

/** Acherontia atropos with the dorsal thorax marking and exposed yellow hindwings. */
export function buildDeathsHeadHawkmothAdult() {
  const group = new THREE.Group()
  const v = (x: number, y: number, z: number) => new THREE.Vector3(x, y, z)
  const mat = (color: string) => new THREE.MeshStandardMaterial({ color, roughness: 0.86, side: THREE.DoubleSide })
  const dark = mat('#3e3028')
  const pale = mat('#dcc09a')
  const ochre = mat('#d8a537')
  const brown = mat('#785e47')
  const sphere = new THREE.SphereGeometry(1, 24, 16)

  function oval(name: string, center: THREE.Vector3, scale: THREE.Vector3, material: THREE.Material) {
    const mesh = new THREE.Mesh(sphere, material)
    mesh.name = name
    mesh.position.copy(center)
    mesh.scale.copy(scale)
    group.add(mesh)
  }

  oval('head', v(0.645, 0.028, 0), v(0.177, 0.146, 0.169), dark)
  oval('thorax', v(0.329, 0.027, 0), v(0.377, 0.227, 0.233), dark)
  oval('thorax-marking', v(0.374, 0.242, 0), v(0.121, 0.026, 0.108), pale)
  oval('thorax-marking', v(0.274, 0.233, 0), v(0.077, 0.022, 0.071), pale)
  for (const side of [-1, 1]) {
    oval('marking-detail', v(0.409, 0.263, side * 0.044), v(0.033, 0.008, 0.022), dark)
  }

  for (let i = 0; i < 7; i++) {
    const x = -0.019 - i * 0.126
    const radius = 0.198 - i * 0.019
    oval('abdomen-segment', v(x, -0.02, 0), v(0.105, radius * 0.8, radius), ochre)
    oval('abdomen-band', v(x - 0.064, -0.02, 0), v(0.031, radius * 0.72, radius * 0.94), dark)
  }
  group.add(antennaPair({ base: [0.744, 0.101, 0.088], length: 0.45, thickness: 0.011,
    yaw: 29, pitch: 7, kind: 'filiform' }, dark))
  for (let i = 0; i < 3; i++) {
    group.add(legPair({ base: [0.498 - i * 0.143, -0.141, 0.133], femur: 0.198, tibia: 0.258,
      tarsus: 0.118, thickness: 0.014, splay: 59, sweep: (1 - i) * 33, spines: false }, dark))
  }

  const anchors: Record<string, THREE.Vector3> = {
    thorax: v(0.36, 0.249, 0), skullMark: v(0.39, 0.266, 0.02),
    antenna: v(1.012, 0.142, 0.244), abdomen: v(-0.55, 0.088, 0),
  }
  for (const side of [-1, 1] as const) {
    for (const role of ['hind', 'fore'] as const) {
      const fore = role === 'fore'
      const outline: [number, number][] = fore
        ? [[0, 0.03], [0.26, 0.68], [0.51, 1], [0.76, 0.8], [1, 0.04]]
        : [[0, 0.04], [0.28, 0.71], [0.56, 1], [0.78, 0.82], [1, 0.06]]
      const length = fore ? 1.79 : 1.14
      const width = fore ? 0.86 : 0.71
      const pivot = wing({ base: [fore ? 0.465 : 0.226, fore ? 0.211 : 0.164, 0.148],
        length, width, spread: 180, sweep: fore ? 29 : 61, tilt: 4, outline, role,
      }, fore ? brown : ochre, undefined, side)

      for (const [start, end, depth] of fore ? [[0.29, 0.41, 0.66], [0.54, 0.66, 0.88], [0.79, 0.87, 0.45]]
        : [[0.41, 0.49, 0.83], [0.72, 0.81, 0.62]]) {
        const x = start * length
        const tip = end * length
        const z = width * depth * 0.5
        const geometry = new THREE.BufferGeometry()
        geometry.setAttribute('position', new THREE.Float32BufferAttribute([
          x, 0.015, -z, tip, 0.015, -z, tip - 0.03, 0.015, z, x + 0.04, 0.015, z,
        ], 3))
        geometry.setIndex([0, 2, 1, 0, 3, 2])
        geometry.computeVertexNormals()
        const patch = new THREE.Mesh(geometry, dark)
        patch.name = 'wing-band'
        pivot.add(patch)
      }
      group.add(pivot)
      if (side === 1) anchors[fore ? 'forewing' : 'hindwing'] = pivot.localToWorld(v(length * 0.62, 0.018, 0))
    }
  }

  return finalize(group, anchors)
}
