import * as THREE from 'three'
import { antennaPair, finalize, legPair, registerWing } from '../kit'

/** Harmonia axyridis, orange 19-spot form, including the pale pronotum and dark M marking. */
export function buildAsianLadyBeetleAdult() {
  const group = new THREE.Group()
  const orange = new THREE.MeshStandardMaterial({ color: '#de7134', roughness: 0.58 })
  const black = new THREE.MeshStandardMaterial({ color: '#252224', roughness: 0.65 })
  const ivory = new THREE.MeshStandardMaterial({ color: '#f0e0bf', roughness: 0.75 })
  const v = (x: number, y: number, z: number) => new THREE.Vector3(x, y, z)
  const sphere = new THREE.SphereGeometry(1, 24, 16)

  function oval(parent: THREE.Group, name: string, center: THREE.Vector3, shape: THREE.Vector3, material: THREE.Material) {
    const mesh = new THREE.Mesh(sphere, material)
    mesh.name = name
    mesh.position.copy(center)
    mesh.scale.copy(shape)
    parent.add(mesh)
  }

  oval(group, 'head', v(0.519, -0.019, 0), v(0.178, 0.109, 0.202), black)
  oval(group, 'pronotum', v(0.391, 0.071, 0), v(0.243, 0.176, 0.317), ivory)
  oval(group, 'abdomen', v(-0.23, -0.053, 0), v(0.579, 0.193, 0.393), black)

  const mark = [v(0.325, 0.226, -0.16), v(0.467, 0.229, -0.093), v(0.37, 0.253, 0),
    v(0.467, 0.229, 0.093), v(0.325, 0.226, 0.16)]
  for (let i = 1; i < mark.length; i++) {
    const path = new THREE.LineCurve3(mark[i - 1], mark[i])
    const stripe = new THREE.Mesh(new THREE.TubeGeometry(path, 1, 0.025, 8, false), black)
    stripe.name = 'pronotum-marking'
    group.add(stripe)
  }

  const shellLength = 0.51
  const shellHeight = 0.347
  const shellWidth = 0.219
  const positions = [[-0.31, 0.018], [-0.246, 0.109], [-0.148, -0.101], [-0.12, 0.039],
    [-0.019, 0.141], [0.046, -0.116], [0.09, 0.017], [0.231, 0.11], [0.275, -0.072]]
  for (const side of [-1, 1] as const) {
    const cover = registerWing(new THREE.Group(), { side, role: 'fore' })
    cover.position.copy(v(-0.232, -0.01, side * 0.208))
    oval(cover, 'elytra', v(0, 0, 0), v(shellLength, shellHeight, shellWidth), orange)
    for (const [x, offset] of positions) {
      const z = side * offset
      const y = shellHeight * Math.sqrt(1 - (x / shellLength) ** 2 - (z / shellWidth) ** 2)
      const normal = v(x / shellLength ** 2, y / shellHeight ** 2, z / shellWidth ** 2).normalize()
      const spot = new THREE.Mesh(sphere, black)
      spot.name = 'elytral-spot'
      spot.scale.set(0.042, 0.007, 0.042)
      spot.position.copy(v(x, y, z).addScaledVector(normal, 0.002))
      spot.quaternion.setFromUnitVectors(v(0, 1, 0), normal)
      cover.add(spot)
    }
    group.add(cover)
  }
  oval(group, 'scutellar-spot', v(0.233, 0.176, 0), v(0.06, 0.021, 0.077), black)

  group.add(antennaPair({ base: [0.631, 0.018, 0.095], length: 0.173, thickness: 0.007,
    yaw: 39, pitch: 7, kind: 'clavate' }, black))
  for (let i = 0; i < 3; i++) {
    group.add(legPair({ base: [0.399 - i * 0.174, -0.106, 0.216], femur: 0.177, tibia: 0.204,
      tarsus: 0.093, thickness: 0.015, splay: 63, sweep: (1 - i) * 32, spines: false }, black))
  }

  return finalize(group, {
    pronotum: v(0.365, 0.256, 0), head: v(0.541, 0.092, 0), antenna: v(0.74, 0.065, 0.17),
    elytra: v(-0.23, 0.337, 0.208), spots: v(-0.21, 0.321, 0.348), abdomen: v(-0.37, -0.23, 0),
  })
}
