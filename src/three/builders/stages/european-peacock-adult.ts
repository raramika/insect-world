import * as THREE from 'three'
import { antennaPair, finalize, legPair, wing } from '../kit'

/** Aglais io viewed with open wings, showing the four dorsal eyespots. */
export function buildEuropeanPeacockAdult() {
  const group = new THREE.Group()
  const body = new THREE.MeshStandardMaterial({ color: '#4b382c', roughness: 0.79 })
  const sphere = new THREE.SphereGeometry(1, 18, 12)
  const v = (x: number, y: number, z: number) => new THREE.Vector3(x, y, z)

  function oval(name: string, center: THREE.Vector3, scale: THREE.Vector3) {
    const mesh = new THREE.Mesh(sphere, body)
    mesh.name = name
    mesh.position.copy(center)
    mesh.scale.copy(scale)
    group.add(mesh)
  }

  oval('head', v(0.41, 0.023, 0), v(0.113, 0.104, 0.12))
  oval('thorax', v(0.206, 0.018, 0), v(0.224, 0.141, 0.134))
  oval('abdomen', v(-0.28, -0.049, 0), v(0.407, 0.097, 0.114))
  group.add(antennaPair({ base: [0.48, 0.073, 0.061], length: 0.447, thickness: 0.008,
    yaw: 36, pitch: 10, kind: 'clavate' }, body))

  for (let i = 0; i < 3; i++) {
    const front = i === 0
    group.add(legPair({ base: [0.315 - i * 0.112, -0.068, 0.08],
      femur: front ? 0.08 : 0.17, tibia: front ? 0.064 : 0.207, tarsus: front ? 0.041 : 0.104,
      thickness: front ? 0.008 : 0.012, splay: 64, sweep: (1 - i) * 31, spines: false }, body))
  }

  const mat = (color: string) => new THREE.MeshStandardMaterial({ color, side: THREE.DoubleSide, roughness: 0.92 })
  const foreMaterial = mat('#a84a30')
  const hindMaterial = mat('#873e31')
  const rim = mat('#30272f')
  const ochre = mat('#c8a17a')
  const purple = mat('#555279')
  const blue = mat('#8aa5d3')
  const disc = new THREE.CircleGeometry(1, 36)

  function eyespot(blade: THREE.Group, x: number, z: number, size: number) {
    const layers = [
      { material: rim, width: 1, depth: 0.8, shift: 0 },
      { material: ochre, width: 0.84, depth: 0.66, shift: -0.015 },
      { material: purple, width: 0.68, depth: 0.55, shift: -0.031 },
      { material: rim, width: 0.55, depth: 0.45, shift: -0.042 },
      { material: blue, width: 0.31, depth: 0.18, shift: -0.066 },
    ]
    for (const [i, layer] of layers.entries()) {
      const patch = new THREE.Mesh(disc, layer.material)
      patch.name = 'eyespot'
      patch.rotation.x = -Math.PI / 2
      patch.scale.set(size * layer.width, size * layer.depth, 1)
      patch.position.set(x + layer.shift, 0.012 + i * 0.0025, z)
      blade.add(patch)
    }
  }

  const anchors: Record<string, THREE.Vector3> = {
    antenna: v(0.72, 0.126, 0.23), thorax: v(0.206, 0.154, 0), abdomen: v(-0.29, 0.047, 0),
  }
  for (const side of [-1, 1] as const) {
    oval('eye', v(0.435, 0.078, side * 0.092), v(0.043, 0.045, 0.035))
    for (const role of ['hind', 'fore'] as const) {
      const fore = role === 'fore'
      const outline: [number, number][] = fore
        ? [[0, 0.04], [0.21, 0.49], [0.44, 0.81], [0.7, 1], [0.89, 0.8], [1, 0.19]]
        : [[0, 0.04], [0.26, 0.64], [0.57, 1], [0.78, 0.96], [0.94, 0.58], [1, 0.08]]
      const pivot = wing({
        base: [fore ? 0.28 : 0.045, fore ? 0.142 : 0.11, 0.077],
        length: fore ? 1.68 : 1.32, width: fore ? 0.9 : 0.83,
        spread: 180, sweep: fore ? -21 : 39, tilt: fore ? 6 : 3, outline, role,
      }, fore ? foreMaterial : hindMaterial, undefined, side)
      const x = fore ? 1.34 : 0.985
      const z = fore ? 0.072 : -0.048
      eyespot(pivot, x, z, fore ? 0.237 : 0.223)
      group.add(pivot)
      if (side === 1) {
        anchors[fore ? 'forewing' : 'hindwing'] = pivot.localToWorld(v(x, 0.025, z))
        if (fore) anchors.eyespot = pivot.localToWorld(v(x - 0.066, 0.032, z))
      }
    }
  }

  return finalize(group, anchors)
}
