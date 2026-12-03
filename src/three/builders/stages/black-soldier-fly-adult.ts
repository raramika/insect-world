import * as THREE from 'three'
import { antennaPair, finalize, legPair, registerWing } from '../kit'

/** Hermetia illucens adult: one wing pair, halteres, and paired abdominal windows. */
export function buildBlackSoldierFlyAdult() {
  const group = new THREE.Group()
  const shell = new THREE.MeshStandardMaterial({ color: '#292c30', roughness: 0.45, metalness: 0.16 })
  const eyes = new THREE.MeshStandardMaterial({ color: '#362928', roughness: 0.52 })
  const window = new THREE.MeshStandardMaterial({ color: '#e0cda0', roughness: 0.58 })
  const film = new THREE.MeshStandardMaterial({
    color: '#847463', transparent: true, opacity: 0.52, side: THREE.DoubleSide, depthWrite: false,
  })
  const v = (x: number, y: number, z: number) => new THREE.Vector3(x, y, z)
  function oval(name: string, center: THREE.Vector3, scale: THREE.Vector3, material = shell) {
    const mesh = new THREE.Mesh(new THREE.SphereGeometry(1, 20, 12), material)
    mesh.name = name
    mesh.position.copy(center)
    mesh.scale.copy(scale)
    group.add(mesh)
  }
  oval('head', v(0.56, 0.05, 0), v(0.164, 0.146, 0.169))
  oval('thorax', v(0.28, 0.025, 0), v(0.274, 0.175, 0.164))
  for (let i = 0; i < 8; i++) {
    const w = 0.08 + 0.078 * Math.sin((i + 1) * Math.PI / 9)
    oval('abdomen-segment', v(0.012 - i * 0.106, -0.019, 0), v(0.091, w * 0.76, w))
  }
  group.add(antennaPair({ base: [0.65, 0.075, 0.087], length: 0.31, kind: 'filiform', pitch: 13, yaw: 22, thickness: 0.013 }, shell))
  for (let i = 0; i < 3; i++) {
    group.add(legPair({ base: [0.41 - i * 0.13, -0.094, 0.112], femur: 0.20, tibia: 0.26, tarsus: 0.13, thickness: 0.017, splay: 70, sweep: (i - 1) * 34, spines: false }, shell))
  }
  for (const side of [-1, 1] as const) {
    oval('compound-eye', v(0.57, 0.093, side * 0.13), v(0.101, 0.116, 0.066), eyes)
    oval('abdominal-window', v(-0.135, 0.065, side * 0.088), v(0.084, 0.035, 0.052), window)
    oval('haltere-stalk', v(0.065, 0.003, side * 0.16), v(0.016, 0.017, 0.054), window)
    oval('haltere-knob', v(0.065, 0.003, side * 0.216), v(0.030, 0.023, 0.026), window)
    const pivot = registerWing(new THREE.Group(), { side, role: 'fore' })
    pivot.position.copy(v(0.29, 0.136, side * 0.089))
    const pts = [v(0, 0, 0), v(-0.28, 0.01, side * 0.20), v(-0.66, 0.018, side * 0.29),
      v(-1.10, -0.035, side * 0.22), v(-1.22, -0.065, side * 0.10), v(-0.83, -0.035, side * 0.009)]
    const geo = new THREE.BufferGeometry()
    geo.setAttribute('position', new THREE.Float32BufferAttribute(pts.flatMap(point => point.toArray()), 3))
    geo.setIndex([0, 1, 2, 0, 2, 3, 0, 3, 4, 0, 4, 5])
    geo.computeVertexNormals()
    const blade = new THREE.Mesh(geo, film)
    blade.name = 'forewing'
    pivot.add(blade)
    for (const t of [0.15, 0.45, 0.72]) {
      const curve = new THREE.CatmullRomCurve3([pts[0], pts[2].clone().lerp(pts[5], t), pts[3].clone().lerp(pts[4], t)])
      const vein = new THREE.Mesh(new THREE.TubeGeometry(curve, 14, 0.003, 5, false), shell)
      vein.name = 'wing-vein'
      pivot.add(vein)
    }
    group.add(pivot)
  }
  return finalize(group, {
    eye: v(0.57, 0.115, 0.179), antenna: v(0.81, 0.115, 0.155),
    forewing: v(-0.43, 0.134, 0.30), haltere: v(0.065, 0.003, 0.216),
    abdomen: v(-0.135, 0.080, 0.12),
  })
}
