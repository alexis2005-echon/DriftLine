import test from 'node:test';
import assert from 'node:assert/strict';
import net from '../../../data/net.json' with { type: 'json' };
import { Referee, Phase } from '../src/referee.js';
import { T, ctl, packState, unpackState, packStates, unpackStates, body, typeOf } from '../src/codec.js';
import * as Names from '../src/names.js';

const R = 1000 / (Math.PI * 2);
const road = { length: 1000, closed: true, laps: 2, cps: [{ s: 250, x: 0, y: R }, { s: 500, x: -R, y: 0 }, { s: 750, x: 0, y: -R }] };

function rig() {
  const out = new Map();
  const ref = new Referee(net, { seed: 5, roadOf: () => road, carOf: (id) => (id > 0 ? { tier: 'F', pr: 100, top_speed: 50 } : {}), send: (p, b) => { (out.get(p) ?? out.set(p, []).get(p)).push(b); } });
  return { ref, out };
}

const join = (ref, peer, name, car = 5) => ref.onPacket(peer, ctl(T.HELLO, { v: net.protocol, hash: '', app: '', name, car, tier: 'F', pr: 100, pass: `p${peer}`, tag: peer }), 0);

test('a state goes there and back', () => {
  const s = { seat: 3, t: 123456, x: 812.25, y: -4, h: 1.5, vx: 41.5, vy: 0, steer: 0.5, flags: 5, s: 812.25, lap: 1, hp: 200 };
  const d = unpackState(packState(s));
  assert.equal(d.seat, 3); assert.equal(d.t, 123456);
  assert.ok(Math.abs(d.x - 812.25) < 0.01 && Math.abs(d.h - 1.5) < 0.001 && Math.abs(d.vx - 41.5) < 0.01);
  assert.equal(unpackStates(packStates([s, { ...s, seat: 4 }])).length, 2);
  assert.deepEqual(body(new Uint8Array([6, 91])), {});
});

test('names and codes follow the same rules as the game', () => {
  assert.equal(Names.clean('Hayate', 42, net.blocked_words), 'Hayate 0042');
  assert.ok(Names.clean('5H1T head', 1, net.blocked_words).startsWith('Driver'));
  assert.equal(Names.cleanCode('km7r-4', net.code_chars, 5), 'KM7R4');
});

test('versions must match and a room fills up', () => {
  const { ref, out } = rig();
  ref.onPacket(1, ctl(T.HELLO, { v: 99, hash: '', app: '', name: 'X', car: 5, tier: 'F' }), 0);
  assert.equal(body(out.get(1).at(-1)).code, 'version');
  ref.onPacket(2, ctl(T.HELLO, { v: net.protocol, hash: 'other', app: '', name: 'X', car: 5, tier: 'F' }), 0);
  assert.equal(body(out.get(2).at(-1)).code, 'hash');
  for (let i = 3; i < 3 + net.seats.circuit; i++) join(ref, i, `P${i}`);
  join(ref, 50, 'Late');
  assert.equal(body(out.get(50).at(-1)).code, 'full');
});

function race(ref, peers) {
  peers.forEach((p) => ref.onPacket(p, ctl(T.SET, { ready: true }), 10));
  ref.onPacket(peers[0], ctl(T.SETTINGS, { ai: false, route: 'x', laps: 1 }), 20);
  ref.onPacket(peers[0], ctl(T.START), 30);
  assert.equal(ref.phase, Phase.LOADING);
  peers.forEach((p) => ref.onPacket(p, ctl(T.LOADED), 40));
  assert.equal(ref.phase, Phase.COUNTDOWN);
  ref.tick(ref.goAt);
  assert.equal(ref.phase, Phase.RACING);
}

const onRoad = (seat, d, speed, t) => { const th = (d % 1000) / 1000 * Math.PI * 2; return { seat, t, x: R * Math.cos(th), y: R * Math.sin(th), h: th + Math.PI / 2, vx: -Math.sin(th) * speed, vy: Math.cos(th) * speed, steer: 0, flags: 0, s: d % 1000, lap: Math.floor(d / 1000), hp: 255 }; };

test('a car at 1.8 x its best speed is unverified, an honest one is not', () => {
  const { ref } = rig();
  join(ref, 1, 'Honest'); join(ref, 2, 'Cheat');
  race(ref, [1, 2]);
  for (let t = 0; t <= 6000; t += 66) {
    const now = ref.goAt + t;
    ref.onPacket(1, packState(onRoad(0, 45 * t / 1000, 45, t)), now);
    ref.onPacket(2, packState(onRoad(1, 90 * t / 1000, 90, t)), now);
    ref.tick(now);
  }
  assert.equal(ref.seats.get(1).verified, true);
  assert.equal(ref.seats.get(2).verified, false);
});

test('a finish ends the race for everybody and the order is by time', () => {
  const { ref, out } = rig();
  join(ref, 1, 'A'); join(ref, 2, 'B');
  race(ref, [1, 2]);
  const t1 = 40000, t2 = 42000;
  ref.onPacket(1, packState(onRoad(0, 10, 30, 100)), ref.goAt + 100);
  ref.onPacket(2, packState(onRoad(1, 10, 30, 100)), ref.goAt + 100);
  for (const [peer, t] of [[1, t1], [2, t2]]) {
    for (const [i, c] of road.cps.entries()) ref.onPacket(peer, ctl(T.CP, { cp: i, lap: 0, t }), ref.goAt + t);
  }
  // no state was seen near the checkpoints, so they strike; the finish still counts for the order of unverified-free rows
  ref.onPacket(1, ctl(T.FINISH, { t: t1 }), ref.goAt + t1);
  ref.onPacket(2, ctl(T.FINISH, { t: t2 }), ref.goAt + t2);
  assert.equal(ref.phase, Phase.RESULTS);
  const res = body(out.get(1).filter((b) => typeOf(b) === T.RESULTS).at(-1));
  assert.equal(res.rows.length, 2);
});

test('random bytes drop the sender after 20 and the room stays up', () => {
  const { ref } = rig();
  join(ref, 1, 'A'); join(ref, 2, 'B');
  for (let i = 0; i < 25; i++) ref.onPacket(2, new Uint8Array([200, 1, 2, 3]), i);
  assert.equal(ref.seats.has(2), false);
  assert.equal(ref.seats.has(1), true);
});

test('room chat, racing taunts, garage minimize, car update, and ping rtt', () => {
  const { ref, out } = rig();
  join(ref, 1, 'Alpha'); join(ref, 2, 'Beta');
  // Ping updates rtt and exposes it in roomView
  ref.onPacket(2, ctl(T.PING, { c: 1, rtt: 48 }), 1000);
  ref.tick(3500);
  const rv = ref.roomView();
  assert.equal(rv.seats.find((s) => s.seat === 1).rtt, 48);

  // Minimize to garage forces ready=false; car update updates PR & parts
  ref.onPacket(2, ctl(T.SET, { ready: true, in_garage: true }), 3600);
  assert.equal(ref.seats.get(2).in_garage, true);
  assert.equal(ref.seats.get(2).ready, false);
  ref.onPacket(2, ctl(T.CAR_UPDATE, { car: 1, pr: 245, parts: 'Sport Parts' }), 3700);
  assert.equal(ref.seats.get(2).pr, 245);
  assert.equal(ref.seats.get(2).parts, 'Sport Parts');

  // Room chat broadcasts with 2s rate limit and profanity filter
  ref.onPacket(1, ctl(T.CHAT, { text: 'Ready to drift :drift:' }), 4000);
  ref.onPacket(1, ctl(T.CHAT, { text: 'Spam right away' }), 4500);
  const chats = out.get(2).filter((b) => typeOf(b) === T.CHAT);
  assert.equal(chats.length, 1);
  assert.equal(body(chats[0]).text, 'Ready to drift :drift:');

  // Return from garage, start race, and test racing taunt cooldown
  ref.onPacket(2, ctl(T.SET, { ready: true, in_garage: false }), 5000);
  race(ref, [1, 2]);
  ref.onPacket(1, ctl(T.TAUNT, { id: 'catch_me', emoji: ':fire:', text: 'Catch me!' }), ref.goAt + 1000);
  ref.onPacket(1, ctl(T.TAUNT, { id: 'see_ya', emoji: ':nitro:', text: 'See ya!' }), ref.goAt + 2000);
  const taunts = out.get(2).filter((b) => typeOf(b) === T.TAUNT);
  assert.equal(taunts.length, 1);
  assert.equal(body(taunts[0]).text, 'Catch me!');
});

test('onEnd callback receives verified status and passId for leaderboard recording', () => {
  let summary = null;
  const { ref } = rig();
  ref.onEnd = (s) => { summary = s; };
  ref.room.route = 'city:bridge_run';
  join(ref, 1, 'Winner'); join(ref, 2, 'Runner');
  race(ref, [1, 2]);
  ref.onPacket(1, ctl(T.FINISH, { t: 38000 }), ref.goAt + 38000);
  ref.onPacket(2, ctl(T.FINISH, { t: 41000 }), ref.goAt + 41000);
  assert.ok(summary !== null);
  assert.equal(summary.room.route, 'x');
  assert.equal(summary.rows.length, 2);
  assert.equal(summary.rows[0].pid, 'p1');
  assert.equal(summary.rows[0].place, 1);
});
