import * as THREE from 'three'
import { antennaPair, finalize, legPair } from '../kit'

/** Rhynocoris iracundus, with folded forewings and a rostrum below the head. */
export function buildRedAssassinBugAdult() {
  const group = new THREE.Group()
  const black = new THREE.MeshStandardMaterial({ color: '#302627', roughness: 0.69 })
  const red = new THREE.MeshStandardMaterial({ color: '#a8352c', roughness: 0.72 })
  const tip = new THREE.MeshStandardMaterial({ color: '#4b3433', roughness: 0.83 })
  const v = (x: number, y: number, z: number) => new THREE.Vector3(x, y, z)
  const sphere = new THREE.SphereGeometry(1, 21, 13)

  function oval(name: string, center: THREE.Vector3, scale: THREE.Vector3, material = black) {
    const mesh = new THREE.Mesh(sphere, material)
    mesh.name = name
    mesh.position.copy(center)
    mesh.scale.copy(scale)
    group.add(mesh)
  }

  oval('head', v(0.697, 0.045, 0), v(0.203, 0.102, 0.114))
  oval('neck', v(0.527, 0.03, 0), v(0.126, 0.075, 0.077))
  oval('pronotum', v(0.355, 0.042, 0), v(0.253, 0.146, 0.233), red)
  oval('pronotum-marking', v(0.418, 0.143, 0), v(0.119, 0.056, 0.159))
  oval('abdomen', v(-0.287, -0.029, 0), v(0.6, 0.132, 0.327))
  const beakPath = new THREE.CatmullRomCurve3([v(0.848, 0.012, 0), v(0.921, -0.074, 0), v(0.806, -0.116, 0), v(0.655, -0.089, 0)])
  const rostrum = new THREE.Mesh(new THREE.TubeGeometry(beakPath, 14, 0.023, 8, false), black)
  rostrum.name = 'rostrum'
  group.add(rostrum)

  for (const side of [-1, 1]) {
    oval('eye', v(0.696, 0.083, side * 0.106), v(0.052, 0.048, 0.037))
    oval('forewing', v(-0.243, 0.101, side * 0.117), v(0.472, 0.057, 0.135), red)
    oval('wing-tip', v(-0.66, 0.088, side * 0.096), v(0.206, 0.038, 0.098), tip)
    for (let i = 0; i < 7; i++) {
      const x = 0.134 - i * 0.126
      const z = side * 0.327 * Math.sqrt(1 - ((x + 0.287) / 0.6) ** 2)
      oval('abdomen-margin', v(x, 0.005, z), v(0.072, 0.05, 0.036), i % 2 ? black : red)
    }
  }

  group.add(antennaPair({ base: [0.8, 0.087, 0.071], length: 0.65, thickness: 0.01,
    yaw: 34, pitch: 9, kind: 'filiform' }, black))
  for (let i = 0; i < 3; i++) {
    group.add(legPair({ base: [0.432 - i * 0.191, -0.062, 0.174], femur: i === 0 ? 0.28 : 0.31,
      tibia: 0.329, tarsus: 0.122, thickness: i === 0 ? 0.019 : 0.014,
      splay: 61, sweep: (1 - i) * 34, spines: false }, i === 1 ? black : red))
  }

  return finalize(group, {
    rostrum: v(0.85, -0.108, 0), antenna: v(1.03, 0.124, 0.232),
    head: v(0.729, 0.149, 0), pronotum: v(0.365, 0.193, 0),
    forewing: v(-0.23, 0.158, 0.134), abdomen: v(-0.402, 0.039, 0.327),
  })
}
