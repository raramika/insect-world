import * as THREE from 'three'
import { finalize, legPair, registerWing } from '../kit'

/** Rosalia alpina, with pale blue elytra and dark rings on its long antennae. */
export function buildRosaliaLongicornAdult() {
  const group = new THREE.Group()
  const blue = new THREE.MeshStandardMaterial({ color: '#85a3ba', roughness: 0.86 })
  const black = new THREE.MeshStandardMaterial({ color: '#2a2e37', roughness: 0.81 })
  const sphere = new THREE.SphereGeometry(1, 22, 14)
  const v = (x: number, y: number, z: number) => new THREE.Vector3(x, y, z)

  function oval(parent: THREE.Group, name: string, center: THREE.Vector3, scale: THREE.Vector3, material = blue) {
    const mesh = new THREE.Mesh(sphere, material)
    mesh.name = name
    mesh.position.copy(center)
    mesh.scale.copy(scale)
    parent.add(mesh)
  }

  oval(group, 'head', v(0.594, 0.018, 0), v(0.206, 0.125, 0.172))
  oval(group, 'pronotum', v(0.386, 0.037, 0), v(0.219, 0.158, 0.212))
  oval(group, 'pronotum-marking', v(0.457, 0.181, 0), v(0.075, 0.026, 0.093), black)
  oval(group, 'abdomen', v(-0.375, -0.041, 0), v(0.656, 0.132, 0.264))

  function antenna(side: number) {
    const stem = new THREE.Group()
    stem.name = 'antenna'
    const joints = [v(0.702, 0.092, side * 0.117), v(0.842, 0.134, side * 0.241),
      v(1.031, 0.168, side * 0.403), v(1.214, 0.183, side * 0.557),
      v(1.362, 0.182, side * 0.695), v(1.463, 0.163, side * 0.829),
      v(1.499, 0.129, side * 0.95), v(1.489, 0.085, side * 1.058),
      v(1.442, 0.045, side * 1.145), v(1.357, 0.01, side * 1.211), v(1.26, -0.016, side * 1.252)]
    stem.userData.base = joints[0].toArray()
    for (let i = 1; i < joints.length; i++) {
      const delta = joints[i].clone().sub(joints[i - 1])
      const radius = 0.028 - i * 0.0018
      const segment = new THREE.Mesh(new THREE.CylinderGeometry(radius * 0.9, radius, delta.length(), 9), blue)
      segment.name = 'antenna-segment'
      segment.position.copy(joints[i - 1]).lerp(joints[i], 0.5)
      segment.quaternion.setFromUnitVectors(v(0, 1, 0), delta.normalize())
      const ring = new THREE.Mesh(new THREE.CylinderGeometry(radius * 1.5, radius * 1.48, 0.036, 9), black)
      ring.name = 'antenna-ring'
      ring.position.y = segment.geometry.parameters.height * 0.39
      segment.add(ring)
      stem.add(segment)
    }
    group.add(stem)
  }

  const anchors: Record<string, THREE.Vector3> = {
    head: v(0.65, 0.14, 0), pronotum: v(0.42, 0.196, 0), antenna: v(1.21, 0.189, 0.56),
    abdomen: v(-0.46, -0.171, 0.07),
  }
  for (const side of [-1, 1] as const) {
    antenna(side)
    oval(group, 'eye', v(0.65, 0.057, side * 0.143), v(0.063, 0.068, 0.045), black)
    const cover = registerWing(new THREE.Group(), { role: 'fore', side })
    cover.position.copy(v(-0.349, 0.048, side * 0.132))
    oval(cover, 'elytra', v(0, 0, 0), v(0.693, 0.134, 0.144))
    for (const [x, halfWidth, halfDepth] of [[0.339, 0.105, 0.062], [-0.022, 0.099, 0.133], [-0.416, 0.112, 0.065]]) {
      const mark = new THREE.BufferGeometry()
      const positions: number[] = []
      const surface = (px: number, pz: number) => v(px,
        0.139 * Math.sqrt(Math.max(0, 1 - (px / 0.693) ** 2 - (pz / 0.144) ** 2)), pz)
      positions.push(...surface(x, 0).toArray())
      for (let i = 0; i < 20; i++) {
        const t = i / 20 * Math.PI * 2
        positions.push(...surface(x + Math.cos(t) * halfWidth, Math.sin(t) * halfDepth).toArray())
      }
      mark.setAttribute('position', new THREE.Float32BufferAttribute(positions, 3))
      mark.setIndex(Array.from({ length: 20 }, (_, i) => [0, (i + 1) % 20 + 1, i + 1]).flat())
      mark.computeVertexNormals()
      const mesh = new THREE.Mesh(mark, black)
      mesh.name = 'elytral-marking'
      cover.add(mesh)
    }
    group.add(cover)
    if (side === 1) {
      anchors.elytra = cover.localToWorld(v(0.19, 0.136, 0.021))
      anchors.spots = cover.localToWorld(v(-0.022, 0.139, 0))
    }
  }

  for (let i = 0; i < 3; i++) {
    group.add(legPair({ base: [0.428 - i * 0.166, -0.073, 0.142],
      femur: 0.241, tibia: 0.289, tarsus: 0.139, thickness: 0.015,
      splay: 64, sweep: (1 - i) * 31, spines: false }, blue))
  }

  return finalize(group, anchors)
}
