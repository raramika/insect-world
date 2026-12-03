import * as THREE from 'three'
import { antennaPair, finalize, legPair, registerWing } from '../kit'

/** Bombylius major, with a projecting proboscis and a dark leading band on each wing. */
export function buildDarkEdgedBeeFlyAdult() {
  const group = new THREE.Group()
  const fur = new THREE.MeshStandardMaterial({ color: '#b0864e', roughness: 0.87 })
  const dark = new THREE.MeshStandardMaterial({ color: '#392b22', roughness: 0.68 })
  const eyes = new THREE.MeshStandardMaterial({ color: '#46312b', roughness: 0.43 })
  const clearWing = new THREE.MeshStandardMaterial({ color: '#e6d8bf', opacity: 0.6, transparent: true, side: THREE.DoubleSide })
  const band = new THREE.MeshStandardMaterial({ color: '#62402e', side: THREE.DoubleSide, roughness: 0.8 })
  const sphere = new THREE.SphereGeometry(1, 19, 12)
  const v = (x: number, y: number, z: number) => new THREE.Vector3(x, y, z)

  function oval(name: string, center: THREE.Vector3, scale: THREE.Vector3, mat = fur) {
    const mesh = new THREE.Mesh(sphere, mat)
    mesh.name = name
    mesh.position.copy(center)
    mesh.scale.copy(scale)
    group.add(mesh)
  }

  function panel(group: THREE.Group, name: string, vertices: THREE.Vector3[], indices: number[], mat: THREE.Material) {
    const geometry = new THREE.BufferGeometry()
    geometry.setAttribute('position', new THREE.Float32BufferAttribute(vertices.flatMap(p => p.toArray()), 3))
    geometry.setIndex(indices)
    geometry.computeVertexNormals()
    const mesh = new THREE.Mesh(geometry, mat)
    mesh.name = name
    group.add(mesh)
  }

  oval('head', v(0.52, 0.062, 0), v(0.166, 0.129, 0.157), dark)
  oval('thorax', v(0.259, 0.025, 0), v(0.31, 0.242, 0.247))
  oval('abdomen', v(-0.24, -0.021, 0), v(0.379, 0.215, 0.268))
  oval('proboscis', v(0.91, 0.029, 0), v(0.34, 0.014, 0.014), dark)
  group.add(antennaPair({ base: [0.64, 0.096, 0.052], length: 0.15, thickness: 0.007,
    yaw: 32, pitch: 16, kind: 'setaceous' }, dark))

  const hairPoints: number[] = []
  for (let i = 0; i < 320; i++) {
    const height = (2 * i + 1) / 320 - 1
    const azimuth = i * Math.PI * (3 - Math.sqrt(5))
    const radius = Math.sqrt(1 - height * height)
    for (const [centerX, size] of [[0.259, 0.247], [-0.24, 0.268]]) {
      const root = v(centerX + size * radius * Math.cos(azimuth), size * height, size * radius * Math.sin(azimuth))
      const end = root.clone().sub(v(centerX, 0, 0)).multiplyScalar(1.18).add(v(centerX - 0.027, 0, 0))
      hairPoints.push(...root.toArray(), ...root.clone().add(v(0.012, -0.012, 0)).toArray(), ...end.toArray())
    }
  }
  const hair = new THREE.BufferGeometry()
  hair.setAttribute('position', new THREE.Float32BufferAttribute(hairPoints, 3))
  hair.computeVertexNormals()
  const hairMesh = new THREE.Mesh(hair, new THREE.MeshStandardMaterial({ color: '#c9a365', roughness: 0.94, side: THREE.DoubleSide }))
  hairMesh.name = 'body-hairs'
  group.add(hairMesh)

  for (const side of [-1, 1] as const) {
    oval('eye', v(0.557, 0.104, side * 0.113), v(0.099, 0.105, 0.067), eyes)
    oval('haltere', v(0.008, -0.025, side * 0.29), v(0.044, 0.031, 0.033))
    const pivot = registerWing(new THREE.Group(), { side, role: 'fore' })
    pivot.position.copy(v(0.28, 0.142, side * 0.135))
    const outline = [v(0, 0, 0), v(0.055, 0.014, side * 0.33), v(-0.095, 0.043, side * 0.91),
      v(-0.29, 0.054, side * 1.19), v(-0.55, 0.041, side * 0.98), v(-0.43, 0.021, side * 0.48)]
    panel(pivot, 'forewing', outline, [0, 1, 2, 0, 2, 3, 0, 3, 4, 0, 4, 5], clearWing)
    const bandOutline = [...outline.slice(0, 4).map(p => p.clone().add(v(0, 0.003, 0))),
      v(-0.33, 0.051, side * 1.04), v(-0.34, 0.037, side * 0.75), v(-0.17, 0.025, side * 0.39)]
    panel(pivot, 'leading-edge-band', bandOutline, [0, 1, 6, 1, 2, 6, 2, 5, 6, 2, 4, 5, 2, 3, 4], band)
    group.add(pivot)
  }

  for (let i = 0; i < 3; i++) {
    group.add(legPair({ base: [0.454 - i * 0.174, -0.131, 0.148], femur: 0.22, tibia: 0.26,
      tarsus: 0.128, thickness: 0.012, splay: 60, sweep: (1 - i) * 31, spines: false }, dark))
  }

  return finalize(group, {
    proboscis: v(1.09, 0.043, 0), forewing: v(0.07, 0.191, 0.94),
    haltere: v(0.01, 0.006, 0.31), eye: v(0.56, 0.167, 0.152),
    thorax: v(0.26, 0.267, 0), abdomen: v(-0.24, 0.195, 0),
  })
}
