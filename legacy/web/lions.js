// The lions of the city's sculptures. Modelled in Blender (tools: lion/lion.py); the face is from "Lion Head", Poly Haven, CC0.
// `sit` is 1.65 m tall, `wing` walks and is 2.7 m long; both look to +z once placed by `lion`.
import * as T from './three.js';
import {bin} from './cat.js';

const FILES = {sit: 'lion_sit', wing: 'lion_walkw'}, LION = {};

export async function loadLion(name) {
  if (LION[name]) return;
  const data = await bin(FILES[name]), long = new DataView(data).getUint32(0), at = JSON.parse(new TextDecoder().decode(new Uint8Array(data, 4, long)));
  const read = (Kind, [from, n]) => new Kind(data.slice(4 + long + from, 4 + long + from + n * Kind.BYTES_PER_ELEMENT)), geo = LION[name] = new T.BufferGeometry;
  const p = Float32Array.from(read(Int16Array, at.p), (v) => v / 8000);
  geo.setAttribute('position', new T.BufferAttribute(p, 3));
  geo.setAttribute('normal', new T.BufferAttribute(Float32Array.from(read(Int8Array, at.n), (v) => v / 127), 3));
  geo.setAttribute('shade', new T.BufferAttribute(Float32Array.from(read(Uint8Array, at.c), (v) => v / 255), 1));
  geo.setIndex(new T.BufferAttribute(read(Uint16Array, at.i), 1));
  geo.rotateY(Math.PI);
}

export const lion = (B, name, x, y, z, yaw, size, color, kind) => B.geo(LION[name], new T.Matrix4().makeRotationY(yaw).scale(new T.Vector3(size, size, size)).setPosition(x, y, z), color, kind);
