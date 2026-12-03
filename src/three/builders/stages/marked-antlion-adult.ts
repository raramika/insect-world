import * as THREE from 'three'
import { antennaPair, finalize, legPair, wingPair } from '../kit'

/** An adult Glenurus gratus with long net-veined wings and dark distal markings. */
export function buildMarkedAntlionAdult() {
  const group = new THREE.Group()
  const cuticle = new THREE.MeshStandardMaterial({ color: '#72543d', roughness: 0.67 })
  const eye = new THREE.MeshStandardMaterial({ color: '#32211c', roughness: 0.51 })
  const membrane = new THREE.MeshStandardMaterial({
    color: '#d8c4a2', side: THREE.DoubleSide, transparent: true, opacity: 0.58, roughness: 0.74,
  })
  const veins = new THREE.MeshStandardMaterial({ color: '#6e5843', roughness: 0.79 })
  const markings = new THREE.MeshStandardMaterial({ color: '#342624', side: THREE.DoubleSide, roughness: 0.81 })
  const sphere = new THREE.SphereGeometry(1, 18, 12)
  const v = (x: number, y: number, z: number) => new THREE.Vector3(x, y, z)

  function oval(name: string, center: THREE.Vector3, scale: THREE.Vector3, material = cuticle) {
    const mesh = new THREE.Mesh(sphere, material)
    mesh.name = name
    mesh.position.copy(center)
    mesh.scale.copy(scale)
    group.add(mesh)
  }

  oval('head', v(0.52, 0.036, 0), v(0.146, 0.123, 0.146))
  oval('thorax', v(0.28, 0.035, 0), v(0.247, 0.154, 0.148))
  for (let i = 0; i < 9; i++) {
    const width = 0.11 - i * 0.007
    oval('abdomen-segment', v(0.07 - i * 0.154, -0.017, 0), v(0.109, width * 0.91, width))
  }

  group.add(antennaPair({ base: [0.61, 0.095, 0.073], length: 0.44, thickness: 0.011,
    yaw: 34, pitch: 10, kind: 'clavate' }, cuticle))
  for (const side of [-1, 1]) {
    oval('eye', v(0.55, 0.084, side * 0.128), v(0.058, 0.059, 0.039), eye)
  }
  for (let i = 0; i < 3; i++) {
    group.add(legPair({ base: [0.43 - i * 0.122, -0.058, 0.111],
      femur: 0.224, tibia: 0.267, tarsus: 0.111, thickness: 0.012,
      splay: 62, sweep: (1 - i) * 32, spines: false }, cuticle))
  }

  const outline: [number, number][] = [[0, 0.055], [0.2, 0.6], [0.43, 0.88], [0.69, 1], [0.86, 0.67], [1, 0.03]]
  const forewings = wingPair({ base: [0.345, 0.16, 0.09], length: 1.96, width: 0.322,
    spread: 180, sweep: 34, tilt: 4, outline, role: 'fore' }, membrane, veins, 16)
  group.add(forewings)
  const hindwings = wingPair({ base: [0.145, 0.132, 0.085], length: 1.75, width: 0.338,
    spread: 180, sweep: 43, tilt: 3, outline, role: 'hind' }, membrane, veins, 15)
  for (const wing of hindwings.children) {
    const patch = new THREE.Mesh(new THREE.CircleGeometry(1, 18), markings)
    patch.name = 'hindwing-marking'
    patch.rotation.x = -Math.PI / 2
    patch.scale.set(0.16, 0.079, 1)
    patch.position.set(1.43, 0.009, 0.023)
    wing.add(patch)
  }
  group.add(hindwings)

  return finalize(group, {
    antenna: v(0.91, 0.167, 0.217), eye: v(0.55, 0.1, 0.16),
    thorax: v(0.29, 0.184, 0), abdomen: v(-0.77, 0.057, 0),
    forewing: forewings.children[0].localToWorld(v(1.1, 0.012, 0.03)),
    hindwing: hindwings.children[0].localToWorld(v(1.43, 0.012, 0.023)),
  })
}
