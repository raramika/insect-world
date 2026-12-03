import * as THREE from 'three'
import { antennaPair, finalize, legPair, wing } from '../kit'

/** Male Calopteryx splendens, with paired blue-black wing bands and a metallic body. */
export function buildBandedDemoiselleAdult() {
  const group = new THREE.Group()
  const blue = new THREE.MeshStandardMaterial({ color: '#25647a', metalness: 0.49, roughness: 0.36 })
  const dark = new THREE.MeshStandardMaterial({ color: '#243c44', roughness: 0.55 })
  const membrane = new THREE.MeshStandardMaterial({ color: '#bacbd0', opacity: 0.59, transparent: true, side: THREE.DoubleSide })
  const stripe = new THREE.MeshStandardMaterial({ color: '#23485b', roughness: 0.51, side: THREE.DoubleSide })
  const sphere = new THREE.SphereGeometry(1, 18, 12)
  const v = (x: number, y: number, z: number) => new THREE.Vector3(x, y, z)

  function oval(name: string, center: THREE.Vector3, scale: THREE.Vector3, material = blue) {
    const mesh = new THREE.Mesh(sphere, material)
    mesh.name = name
    mesh.position.copy(center)
    mesh.scale.copy(scale)
    group.add(mesh)
  }

  oval('head', v(0.52, 0.03, 0), v(0.133, 0.113, 0.148))
  oval('thorax', v(0.281, 0.038, 0), v(0.239, 0.171, 0.159))
  for (let i = 0; i < 10; i++) {
    const width = 0.1 - i * 0.0068
    oval('abdomen-segment', v(0.04 - i * 0.16, -0.018, 0), v(0.102, width * 0.81, width))
  }
  group.add(antennaPair({ base: [0.586, 0.093, 0.064], length: 0.11, thickness: 0.006,
    yaw: 34, pitch: 18, kind: 'setaceous' }, dark))
  for (let i = 0; i < 3; i++) {
    group.add(legPair({ base: [0.423 - i * 0.117, -0.087, 0.118], femur: 0.178, tibia: 0.22,
      tarsus: 0.109, thickness: 0.011, splay: 63, sweep: (1 - i) * 29, spines: false }, dark))
  }

  const outline: [number, number][] = [[0, 0.025], [0.17, 0.39], [0.4, 0.75], [0.61, 1], [0.81, 0.82], [0.96, 0.42], [1, 0.02]]
  const anchors: Record<string, THREE.Vector3> = {
    eye: v(0.54, 0.113, 0.166), thorax: v(0.281, 0.209, 0), abdomen: v(-0.92, 0.039, 0),
  }
  for (const side of [-1, 1] as const) {
    oval('eye', v(0.541, 0.076, side * 0.134), v(0.077, 0.078, 0.053), dark)
    for (const role of ['fore', 'hind'] as const) {
      const fore = role === 'fore'
      const length = fore ? 1.89 : 1.8
      const width = fore ? 0.36 : 0.39
      const pivot = wing({ base: [fore ? 0.344 : 0.141, fore ? 0.177 : 0.137, 0.117],
        length, width, spread: 180, sweep: fore ? 12 : 29, tilt: 4, outline, role,
      }, membrane, dark, side, 13)

      const x = (fraction: number) => fraction * length
      const z = (fraction: number) => fraction * width * 0.5
      const patch = new THREE.BufferGeometry()
      patch.setAttribute('position', new THREE.Float32BufferAttribute([
        x(0.42), 0.014, z(-0.74), x(0.61), 0.014, z(-0.98), x(0.79), 0.014, z(-0.83),
        x(0.81), 0.014, z(0.76), x(0.61), 0.014, z(0.98), x(0.45), 0.014, z(0.79),
      ], 3))
      patch.setIndex([0, 1, 5, 1, 4, 5, 1, 2, 4, 2, 3, 4])
      patch.computeVertexNormals()
      const pattern = new THREE.Mesh(patch, stripe)
      pattern.name = 'wing-band'
      pivot.add(pattern)
      group.add(pivot)

      if (side === 1) {
        anchors[fore ? 'forewing' : 'hindwing'] = pivot.localToWorld(v(x(0.31), 0.016, 0))
        if (fore) anchors.wingBand = pivot.localToWorld(v(x(0.62), 0.016, 0))
      }
    }
  }

  return finalize(group, anchors)
}
