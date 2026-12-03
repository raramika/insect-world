import * as THREE from 'three'
import { antennaPair, finalize, legPair, registerWing } from '../kit'

/** Adult stonefly study. Wings lie nearly flat over the back at rest. */
export function buildStoneflyAdult() {
  const group = new THREE.Group()
  const body = new THREE.MeshStandardMaterial({ color: '#66513b', roughness: 0.64 })
  const dark = new THREE.MeshStandardMaterial({ color: '#392e28', roughness: 0.6 })
  const film = new THREE.MeshStandardMaterial({
    color: '#9b8870', transparent: true, opacity: 0.57, side: THREE.DoubleSide, depthWrite: false,
  })
  const v = (x: number, y: number, z: number) => new THREE.Vector3(x, y, z)
  function oval(name: string, pos: THREE.Vector3, size: THREE.Vector3, mat = body) {
    const mesh = new THREE.Mesh(new THREE.SphereGeometry(1, 16, 10), mat)
    mesh.name = name
    mesh.position.copy(pos)
    mesh.scale.copy(size)
    group.add(mesh)
  }
  function strand(name: string, points: THREE.Vector3[], radius: number, parent: THREE.Group) {
    const mesh = new THREE.Mesh(new THREE.TubeGeometry(new THREE.CatmullRomCurve3(points), 12, radius, 5, false), dark)
    mesh.name = name
    parent.add(mesh)
  }
  oval('head', v(0.62, 0.02, 0), v(0.17, 0.092, 0.16))
  oval('pronotum', v(0.36, 0.02, 0), v(0.17, 0.095, 0.173))
  oval('thorax', v(0.09, 0, 0), v(0.26, 0.1, 0.158))
  for (let i = 0; i < 9; i++) {
    const width = 0.145 - i * 0.011
    oval('abdomen-segment', v(-0.14 - i * 0.105, 0, 0), v(0.083, width * 0.64, width))
  }
  group.add(antennaPair({ base: [0.73, 0.045, 0.096], length: 0.68, thickness: 0.006, pitch: 7, yaw: 20, kind: 'filiform' }, dark))
  for (let i = 0; i < 3; i++) {
    group.add(legPair({ base: [0.39 - i * 0.16, -0.045, 0.10], femur: 0.17, tibia: 0.23, thickness: 0.014, splay: 70, sweep: (i - 1) * 30, spines: false }, dark))
  }
  for (const side of [-1, 1] as const) {
    oval('eye', v(0.66, 0.064, side * 0.127), v(0.043, 0.046, 0.026), dark)
    strand('cercus', [v(-1.0, 0.005, side * 0.035), v(-1.27, 0.01, side * 0.088), v(-1.63, 0, side * 0.16)], 0.006, group)
    for (const role of ['hind', 'fore'] as const) {
      const pivot = registerWing(new THREE.Group(), { side, role })
      const fore = role === 'fore'
      pivot.position.copy(v(fore ? 0.18 : 0.03, fore ? 0.12 : 0.102, side * 0.035))
      const points = [
        v(0, 0, 0), v(-0.33, -0.012, side * 0.17),
        v(fore ? -1.36 : -1.18, -0.055, side * 0.088),
        v(-0.95, -0.038, side * -0.012),
      ]
      const geo = new THREE.BufferGeometry()
      geo.setAttribute('position', new THREE.Float32BufferAttribute(points.flatMap(point => point.toArray()), 3))
      geo.setIndex([0, 1, 2, 0, 2, 3])
      geo.computeVertexNormals()
      const mesh = new THREE.Mesh(geo, film)
      mesh.name = role + 'wing'
      pivot.add(mesh)
      for (const t of [0.22, 0.48, 0.73]) {
        const tip = points[2].clone().lerp(points[3], t)
        strand('wing-vein', [points[0], points[1].clone().lerp(tip, 0.42 + t * 0.45), tip], 0.0025, pivot)
      }
      group.add(pivot)
    }
  }
  return finalize(group, {
    antenna: v(1.12, 0.105, 0.24), eye: v(0.66, 0.064, 0.15),
    thorax: v(0.36, 0.105, 0), forewing: v(-0.61, 0.087, 0.105),
    tail: v(-1.27, 0.01, 0.088),
  })
}
