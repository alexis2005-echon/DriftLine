// NET-03 the same bytes as scripts/net/net_codec.gd. Little endian. Control messages: type byte + JSON.
export const T = { HELLO: 1, WELCOME: 2, ROOM: 3, SET: 4, SETTINGS: 5, START: 6, RACE: 7, LOADED: 8, GO: 9, PING: 10, PONG: 11, CP: 12, FINISH: 13, RESULTS: 14, MSG: 15, LEAVE: 16, ERROR: 17, SMACK: 18, STATE: 19, STATES: 20, REMATCH: 21, KICK: 22, CHAT: 23, TAUNT: 24, CAR_UPDATE: 25 };
export const STATE_BYTES = 28;
export const F = { DRIFT: 1, BRAKE: 2, BOOST: 4, AWAY: 8, GUTTER_R: 16, GUTTER_L: 32, RESPAWN: 64, FINISHED: 128, LIGHTS_OFF: 256, REVERSE: 512 };
export const MAX_BYTES = 4096;

const enc = new TextEncoder();
const dec = new TextDecoder();

export function ctl(type, d = {}) {
  const body = enc.encode(JSON.stringify(d));
  const b = new Uint8Array(1 + body.length);
  b[0] = type;
  b.set(body, 1);
  return b;
}

export function typeOf(b) { return b.length === 0 ? 0 : b[0]; }

export function body(b) {
  if (b.length < 2 || b.length > MAX_BYTES) return {};
  try {
    const v = JSON.parse(dec.decode(b.subarray(1)));
    return v !== null && typeof v === 'object' && !Array.isArray(v) ? v : {};
  } catch { return {}; }
}

const clamp = (v, a, b) => Math.min(Math.max(v, a), b);
const wrapPi = (h) => { const t = Math.PI * 2; let x = (h + Math.PI) % t; if (x < 0) x += t; return x - Math.PI; };

function putState(dv, o, s) {
  dv.setUint8(o, s.seat & 255);
  dv.setUint32(o + 1, s.t >>> 0, true);
  dv.setFloat32(o + 5, s.x, true);
  dv.setFloat32(o + 9, s.y, true);
  dv.setInt16(o + 13, clamp(Math.round(wrapPi(s.h) / Math.PI * 32767), -32767, 32767), true);
  dv.setInt16(o + 15, clamp(Math.round(s.vx * 100), -32767, 32767), true);
  dv.setInt16(o + 17, clamp(Math.round(s.vy * 100), -32767, 32767), true);
  dv.setInt8(o + 19, clamp(Math.round(s.steer * 127), -127, 127));
  dv.setUint16(o + 20, s.flags & 0xffff, true);
  dv.setUint32(o + 22, clamp(Math.round(s.s * 10), 0, 0x7fffffff), true);
  dv.setUint8(o + 26, clamp(s.lap, 0, 255));
  dv.setUint8(o + 27, clamp(s.hp, 0, 255));
}

function getState(dv, o) {
  return {
    seat: dv.getUint8(o), t: dv.getUint32(o + 1, true), x: dv.getFloat32(o + 5, true), y: dv.getFloat32(o + 9, true),
    h: dv.getInt16(o + 13, true) / 32767 * Math.PI, vx: dv.getInt16(o + 15, true) / 100, vy: dv.getInt16(o + 17, true) / 100,
    steer: dv.getInt8(o + 19) / 127, flags: dv.getUint16(o + 20, true), s: dv.getUint32(o + 22, true) / 10, lap: dv.getUint8(o + 26), hp: dv.getUint8(o + 27),
  };
}

export function packState(s) {
  const b = new Uint8Array(1 + STATE_BYTES);
  b[0] = T.STATE;
  putState(new DataView(b.buffer), 1, s);
  return b;
}

export function unpackState(b) {
  if (b.length !== 1 + STATE_BYTES || b[0] !== T.STATE) return null;
  return getState(new DataView(b.buffer, b.byteOffset, b.byteLength), 1);
}

export function packStates(list) {
  const n = Math.min(list.length, 255);
  const b = new Uint8Array(2 + n * STATE_BYTES);
  b[0] = T.STATES; b[1] = n;
  const dv = new DataView(b.buffer);
  for (let i = 0; i < n; i++) putState(dv, 2 + i * STATE_BYTES, list[i]);
  return b;
}

export function unpackStates(b) {
  if (b.length < 2 || b[0] !== T.STATES) return [];
  const n = b[1];
  if (b.length !== 2 + n * STATE_BYTES) return [];
  const dv = new DataView(b.buffer, b.byteOffset, b.byteLength);
  const out = [];
  for (let i = 0; i < n; i++) out.push(getState(dv, 2 + i * STATE_BYTES));
  return out;
}
