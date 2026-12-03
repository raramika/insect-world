import * as THREE from 'three'
import { antennaPair, finalize, legPair } from '../kit'

/** Male Boreus hyemalis; the hooked wing remnants are not flight surfaces. */
export function buildSnowScorpionflyAdult() {
  const group = new THREE.Group()
  const cuticle = new THREE.MeshStandardMaterial({ color: '#3d3529', roughness: 0.49, metalness: 0.13 })
  const hook = new THREE.MeshStandardMaterial({ color: '#69533a', roughness: 0.55 })
  const eye = new THREE.MeshStandardMaterial({ color: '#211b18', roughness: 0.35 })
  const v = (x: number, y: number, z: number) => new THREE.Vector3(x, y, z)
  function oval(name: string, position: THREE.Vector3, scale: THREE.Vector3, material = cuticle, tilt = 0) {
    const mesh = new THREE.Mesh(new THREE.SphereGeometry(1, 18, 12), material)
    mesh.name = name
    mesh.position.copy(position)
    mesh.scale.copy(scale)
    mesh.rotation.z = tilt
    group.add(mesh)
  }
  oval('head', v(0.53, 0.06, 0), v(0.163, 0.126, 0.101))
  oval('rostrum', v(0.65, -0.062, 0), v(0.067, 0.177, 0.065), cuticle, 0.36)
  oval('thorax', v(0.27, 0.025, 0), v(0.21, 0.139, 0.132))
  for (let i = 0; i < 8; i++) {
    const width = 0.105 + 0.047 * Math.sin((i + 1) * Math.PI / 9)
    oval('abdomen-segment', v(0.06 - i * 0.093, 0.015, 0), v(0.083, width * 0.79, width))
  }
  oval('abdominal-tip', v(-0.63, 0.065, 0), v(0.1, 0.112, 0.095))
  group.add(antennaPair({ base: [0.59, 0.107, 0.07], length: 0.54, kind: 'filiform', pitch: 17, yaw: 28, thickness: 0.009 }, hook))
  for (let i = 0; i < 3; i++) {
    group.add(legPair({ base: [0.39 - i * 0.125, -0.06, 0.09],
      femur: i === 2 ? 0.24 : 0.16, tibia: i === 2 ? 0.34 : 0.24,
      tarsus: 0.125, thickness: 0.015, splay: 64, sweep: (i - 1) * 30, spines: false }, hook))
  }
  for (const side of [-1, 1]) {
    oval('compound-eye', v(0.56, 0.10, side * 0.085), v(0.04, 0.049, 0.028), eye)
    for (const offset of [0, 0.074]) {
      const line = new THREE.CatmullRomCurve3([
        v(0.23 - offset, 0.115, side * 0.055), v(0.15 - offset, 0.196, side * 0.074),
        v(-0.015 - offset, 0.235, side * 0.098), v(-0.19 - offset, 0.171, side * 0.080),
      ])
      const mesh = new THREE.Mesh(new THREE.TubeGeometry(line, 22, 0.013 - offset * 0.06, 7, false), hook)
      mesh.name = 'wing-hook'
      group.add(mesh)
    }
  }
  return finalize(group, {
    rostrum: v(0.69, -0.15, 0.04), eye: v(0.56, 0.10, 0.109),
    antenna: v(0.91, 0.221, 0.225), wing: v(-0.015, 0.235, 0.098),
    abdomen: v(-0.43, 0.12, 0.045),
  })
}
