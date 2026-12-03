import * as THREE from 'three'
import { antennaPair, finalize, legPair } from '../kit'

/** Short-winged adult Pyrrhocoris apterus, showing its red and black dorsal pattern. */
export function buildFirebugAdult() {
  const group = new THREE.Group()
  const red = new THREE.MeshStandardMaterial({ color: '#c63225', roughness: 0.78 })
  const black = new THREE.MeshStandardMaterial({ color: '#27201f', roughness: 0.72 })
  const sphere = new THREE.SphereGeometry(1, 24, 14)
  const v = (x: number, y: number, z: number) => new THREE.Vector3(x, y, z)

  function oval(name: string, center: THREE.Vector3, scale: THREE.Vector3, material: THREE.Material) {
    const mesh = new THREE.Mesh(sphere, material)
    mesh.name = name
    mesh.position.copy(center)
    mesh.scale.copy(scale)
    group.add(mesh)
    return mesh
  }

  oval('head', v(0.69, 0.03, 0), v(0.156, 0.104, 0.16), black)
  oval('thorax', v(0.46, 0.043, 0), v(0.235, 0.128, 0.321), red)
  oval('pronotum-marking', v(0.46, 0.151, 0), v(0.165, 0.029, 0.229), black)
  oval('abdomen', v(-0.265, -0.031, 0), v(0.563, 0.138, 0.349), black)
  const scutellum = new THREE.BufferGeometry()
  scutellum.setAttribute('position', new THREE.Float32BufferAttribute([0.29, 0.17, -0.143, 0.29, 0.17, 0.143, 0.01, 0.146, 0], 3))
  scutellum.computeVertexNormals()
  const plate = new THREE.Mesh(scutellum, black)
  plate.name = 'scutellum'
  group.add(plate)

  for (const side of [-1, 1]) {
    oval('eye', v(0.68, 0.08, side * 0.136), v(0.048, 0.05, 0.044), black)
    const wing = oval('forewing', v(-0.153, 0.093, side * 0.151), v(0.454, 0.097, 0.169), red)
    wing.rotation.y = side * 0.07
    oval('wing-spot', v(-0.154, 0.177, side * 0.161), v(0.101, 0.022, 0.074), black)
    oval('wing-tip', v(-0.54, 0.114, side * 0.119), v(0.117, 0.041, 0.109), black)
  }

  group.add(antennaPair({ base: [0.77, 0.072, 0.09], length: 0.43, thickness: 0.009,
    yaw: 41, pitch: 10, kind: 'filiform' }, black))
  for (let i = 0; i < 3; i++) {
    group.add(legPair({ base: [0.49 - i * 0.15, -0.048, 0.185],
      femur: 0.19, tibia: 0.25, tarsus: 0.123, thickness: 0.015,
      splay: 62, sweep: (1 - i) * 33, spines: false }, black))
  }

  return finalize(group, {
    head: v(0.69, 0.132, 0), antenna: v(0.98, 0.119, 0.25), thorax: v(0.46, 0.179, 0),
    scutellum: v(0.19, 0.164, 0), forewing: v(-0.15, 0.195, 0.17),
    abdomen: v(-0.73, 0.052, 0),
  })
}
