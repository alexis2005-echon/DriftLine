// NET-01, NET-04, NET-06 the authority of one room. A line-for-line port of scripts/net/net_referee.gd: both are tested
// with data/net_cases.json. Pure: it reads no clock and opens no socket. Time is passed in (ms).
import { T, F, ctl, typeOf, body, unpackState, packStates, MAX_BYTES } from './codec.js';
import * as Names from './names.js';

export const Phase = { ROOM: 0, LOADING: 1, COUNTDOWN: 2, RACING: 3, RESULTS: 4 };

// A small seeded generator (mulberry32) so tests can repeat a room.
export function rng(seed) {
  let a = seed >>> 0;
  return () => { a = (a + 0x6d2b79f5) >>> 0; let t = a; t = Math.imul(t ^ (t >>> 15), t | 1); t ^= t + Math.imul(t ^ (t >>> 7), t | 61); return ((t ^ (t >>> 14)) >>> 0) / 4294967296; };
}

export class Referee {
  constructor(cfg, { seed = Date.now() & 0x7fffffff, roadOf = () => ({}), carOf = () => ({}), send = () => {}, onEnd = null } = {}) {
    this.cfg = cfg;
    this.roadOf = roadOf;
    this.carOf = carOf;
    this.send = send;
    this.onEnd = onEnd;
    this.rand = rng(seed);
    this.phase = Phase.ROOM;
    this.room = { code: Names.makeCode(this.rand, cfg.code_chars, cfg.code_len), mode: 'circuit', route: '', laps: 3, tier: 'F', contact: true, ai: true, own_parts: false,
      weather: 'clear', season: '', hour: 12, seed: 1, hash: '', app: '', race_id: '', rematch: 0 };
    this.seats = new Map();       // peer -> seat
    this.ownerPeer = -1;
    this.goAt = 0;
    this.results = [];
    this.road = {};
    this.phaseAt = 0;
    this.firstFinishAt = -1;
    this.lastSend = 0;
    this.aiStates = new Map();
    this.aiFinish = new Map();
    this.nextSeat = 0;
    this.msgAt = new Map();
    this.chatAt = new Map();
    this.tauntAt = new Map();
    this.lastRttBroadcast = 0;
    this.rttDirty = false;
    this.log = [];
    this.quick = false;           // internet quick match: everybody counts as ready, the room starts by itself
    this.firstJoinAt = -1;
  }

  humans() { let n = 0; for (const s of this.seats.values()) if (s.lost < 0) n++; return n; }
  maxSeats() { return this.cfg.seats[this.room.mode] ?? 6; }
  raceMs(now) { return now - this.goAt; }

  peerLost(peer, now) {
    const s = this.seats.get(peer);
    if (!s) return;
    if (this.phase === Phase.ROOM || this.phase === Phase.RESULTS) this.remove(peer);
    else { s.lost = now; this.broadcastRoom(); }
  }

  remove(peer) {
    this.seats.delete(peer);
    if (peer === this.ownerPeer) {
      this.ownerPeer = -1;
      let best = -1;
      for (const [p, s] of this.seats) if (best < 0 || s.seat < this.seats.get(best).seat) best = p;
      this.ownerPeer = best;
    }
    this.broadcastRoom();
  }

  onPacket(peer, b, now) {
    const type = typeOf(b);
    if (type === 0 || b.length > MAX_BYTES) { this.bad(peer, 'size'); return; }
    if (type === T.HELLO) { this.hello(peer, body(b), now); return; }
    const s = this.seats.get(peer);
    if (!s) return;
    s.heard = now;
    switch (type) {
      case T.STATE: { const st = unpackState(b); if (!st) this.bad(peer, 'state'); else this.state(peer, st, now); break; }
      case T.PING: {
        const d = body(b);
        if (!Object.keys(d).length) this.bad(peer, 'ping');
        else {
          const nextRtt = Math.min(Math.max(Number(d.rtt ?? s.rtt), 0), 600);
          if (Math.abs(nextRtt - s.rtt) >= 5) this.rttDirty = true;
          s.rtt = nextRtt;
          this.out(peer, ctl(T.PONG, { c: d.c ?? 0, s: now }));
        }
        break;
      }
      case T.SET: {
        const d = body(b);
        if (this.phase === Phase.ROOM || this.phase === Phase.RESULTS) {
          if (d.in_garage !== undefined) s.in_garage = !!d.in_garage;
          s.ready = s.in_garage ? false : !!d.ready;
          this.broadcastRoom();
        }
        break;
      }
      case T.CAR_UPDATE:
        if (this.phase === Phase.ROOM && !s.ready) this.carUpdate(peer, body(b));
        break;
      case T.SETTINGS: if (peer === this.ownerPeer && this.phase === Phase.ROOM) this.settings(body(b)); break;
      case T.START: if (peer === this.ownerPeer && this.phase === Phase.ROOM) this.start(now); break;
      case T.REMATCH: if (peer === this.ownerPeer && this.phase === Phase.RESULTS) this.rematch(); break;
      case T.LOADED: if (this.phase === Phase.LOADING) { s.loaded = true; if (this.allLoaded()) this.countdown(now); } break;
      case T.CP: this.cp(peer, body(b), now); break;
      case T.FINISH: this.finish(peer, body(b), now); break;
      case T.MSG: this.message(peer, body(b), now); break;
      case T.CHAT: this.chat(peer, body(b), now); break;
      case T.TAUNT: this.taunt(peer, body(b), now); break;
      case T.LEAVE: this.remove(peer); break;
      default: this.bad(peer, 'type');
    }
  }

  bad(peer, why) {
    this.log.push(`bad ${why} from ${peer}`);
    const s = this.seats.get(peer);
    if (!s) return;
    s.bad++;
    if (s.bad >= this.cfg.bad_messages_max) { this.out(peer, ctl(T.ERROR, { code: 'dropped', text: 'Too many bad messages.' })); this.remove(peer); }
  }

  out(peer, b) { this.send(peer, b); }
  all(b) { for (const [p, s] of this.seats) if (s.lost < 0) this.out(p, b); }
  error(peer, code, text) { this.log.push(`refused ${peer}: ${code}`); this.out(peer, ctl(T.ERROR, { code, text })); }

  hello(peer, d, now) {
    if (!Object.keys(d).length) { this.bad(peer, 'hello'); return; }
    if (Number(d.v ?? 0) !== this.cfg.protocol) { this.error(peer, 'version', 'Update the game to race online'); return; }
    if (String(d.hash ?? '') !== String(this.room.hash) || String(d.app ?? '') !== String(this.room.app ?? '')) { this.error(peer, 'hash', 'Update the game to race online'); return; }
    const passId = String(d.pass ?? '');
    for (const [p, s] of this.seats) {
      if (s.passId === passId && passId !== '' && s.lost >= 0) {
        this.seats.delete(p);
        s.lost = -1; s.peer = peer;
        this.seats.set(peer, s);
        if (this.ownerPeer === p) this.ownerPeer = peer;
        this.out(peer, ctl(T.WELCOME, this.welcome(s, true)));
        this.broadcastRoom();
        if (this.phase >= Phase.LOADING) {
          this.out(peer, ctl(T.RACE, this.raceSpec(s.seat)));
          if (this.phase >= Phase.COUNTDOWN) this.out(peer, ctl(T.GO, { at: this.goAt }));
        }
        return;
      }
    }
    if (this.phase !== Phase.ROOM) { this.error(peer, 'busy', 'The race has started.'); return; }
    if (this.humans() >= this.maxSeats()) { this.error(peer, 'full', 'The room is full.'); return; }
    const carId = Number(d.car ?? 0);
    const info = this.carOf(carId);
    if (!info || !Object.keys(info).length) { this.error(peer, 'car', 'That car is not in this version.'); return; }
    if (this.seats.size === 0) this.room.tier = String(info.tier);
    else if (String(info.tier) !== String(this.room.tier)) { this.error(peer, 'tier', `This room races in Tier ${this.room.tier}.`); return; }
    if (this.room.own_parts && this.seats.size > 0) {
      const base = this.seats.get(this.ownerPeer).pr;
      if (base > 0 && Math.abs(Number(d.pr ?? 0) - base) > base * this.cfg.pr_band) { this.error(peer, 'pr', "Your car is too far from the room's PR."); return; }
    }
    const av = d.av && typeof d.av === 'object' ? { type: String(d.av.type ?? 'preset').slice(0, 12), val: String(d.av.val ?? 'helmet_green').slice(0, 32), rev: Math.max(0, Math.trunc(Number(d.av.rev ?? 0))) } : { type: 'preset', val: 'helmet_green', rev: 0 };
    const s = { peer, seat: this.nextSeat, passId, name: Names.clean(String(d.name ?? ''), Number(d.tag ?? peer * 7919), this.cfg.blocked_words), car: carId, pr: Number(d.pr ?? info.pr ?? 0),
      parts: String(d.parts ?? 'Stock').slice(0, 24), in_garage: false, av,
      top: Number(info.top_speed ?? 100) * (this.room.own_parts ? (this.cfg.own_parts_headroom ?? 1.3) : 1), ready: this.quick, loaded: false, lost: -1, heard: now, bad: 0, strikes: [], verified: true,
      rtt: 100, last: null, lastAt: 0, gapUntil: 0, fin: -1, pts: 0, nextCp: 0, lap: 0, clock0: null, grid: 0, hist: [], left: false };
    this.nextSeat++;
    if (this.ownerPeer < 0) { this.ownerPeer = peer; s.ready = true; }
    if (this.firstJoinAt < 0) this.firstJoinAt = now;
    this.seats.set(peer, s);
    this.out(peer, ctl(T.WELCOME, this.welcome(s, false)));
    this.broadcastRoom();
  }

  welcome(s, back) { return { seat: s.seat, room: this.roomView(), owner: s.peer === this.ownerPeer, back, name: s.name, phase: this.phase }; }

  roomView() {
    const rows = [];
    for (const [p, s] of this.seats) {
      rows.push({
        seat: s.seat, name: s.name, car: s.car, ready: s.ready, owner: p === this.ownerPeer,
        lost: s.lost >= 0, pr: s.pr, parts: s.parts, in_garage: !!s.in_garage,
        rtt: Math.round(s.rtt), av: s.av, pid: s.passId,
      });
    }
    rows.sort((a, b) => a.seat - b.seat);
    return { ...this.room, seats: rows, max: this.maxSeats(), phase: this.phase };
  }

  carUpdate(peer, d) {
    const s = this.seats.get(peer);
    if (!s) return;
    const carId = Number(d.car ?? 0);
    const info = this.carOf(carId);
    if (!info || !Object.keys(info).length) { this.out(peer, ctl(T.ERROR, { code: 'car', text: 'That car is not in this version.' })); return; }
    if (this.seats.size === 1 && peer === this.ownerPeer) this.room.tier = String(info.tier);
    else if (String(info.tier) !== String(this.room.tier)) { this.out(peer, ctl(T.ERROR, { code: 'tier', text: `This room races in Tier ${this.room.tier}.` })); return; }
    const pr = Number(d.pr ?? info.pr ?? 0);
    if (this.room.own_parts && peer !== this.ownerPeer && this.seats.has(this.ownerPeer)) {
      const base = this.seats.get(this.ownerPeer).pr;
      if (base > 0 && Math.abs(pr - base) > base * this.cfg.pr_band) {
        this.out(peer, ctl(T.ERROR, { code: 'pr', text: "Your car is too far from the room's PR." }));
        return;
      }
    }
    s.car = carId;
    s.pr = pr;
    s.parts = String(d.parts ?? 'Stock').slice(0, 24);
    s.top = Number(info.top_speed ?? 100) * (this.room.own_parts ? (this.cfg.own_parts_headroom ?? 1.3) : 1);
    this.broadcastRoom();
  }

  broadcastRoom() { this.all(ctl(T.ROOM, this.roomView())); }

  settings(d) {
    if (d.mode !== undefined && String(d.mode) in this.cfg.seats) this.room.mode = String(d.mode);
    if (d.route !== undefined) this.room.route = String(d.route).slice(0, 64);
    if (d.laps !== undefined) this.room.laps = Math.min(Math.max(Math.trunc(Number(d.laps)) || 1, 1), 5);
    for (const k of ['contact', 'ai', 'own_parts']) if (d[k] !== undefined) this.room[k] = !!d[k];
    this.broadcastRoom();
  }

  start(now) {
    if (this.phase !== Phase.ROOM || this.seats.size === 0) return false;
    for (const s of this.seats.values()) if (!s.ready) { this.out(this.ownerPeer, ctl(T.ERROR, { code: 'ready', text: 'Not everybody is ready.' })); return false; }
    const ai = this.room.ai ? this.maxSeats() - this.humans() : 0;
    if (this.humans() + ai < 2) { this.out(this.ownerPeer, ctl(T.ERROR, { code: 'alone', text: 'You need one more driver, or AI seats on.' })); return false; }
    const hex = () => Math.floor(this.rand() * 0x100000000).toString(16).padStart(8, '0');
    this.room.race_id = hex() + hex();
    this.room.seed = Math.floor(this.rand() * 0x7fffffff);
    this.room.weather = this.drawWeather();
    this.room.hour = this.cfg.hours[Math.floor(this.rand() * this.cfg.hours.length)];
    this.road = this.roadOf(String(this.room.route)) ?? {};
    const order = [...this.seats.keys()];
    for (let i = order.length - 1; i > 0; i--) { const j = Math.floor(this.rand() * (i + 1)); [order[i], order[j]] = [order[j], order[i]]; }
    order.forEach((p, i) => { const s = this.seats.get(p); Object.assign(s, { grid: i, loaded: false, nextCp: 0, lap: 0, fin: -1, pts: 0, verified: true, strikes: [], last: null, clock0: null, hist: [], left: false }); });
    this.room.ai_count = ai;
    this.aiStates.clear(); this.aiFinish.clear();
    this.results = [];
    this.firstFinishAt = -1;
    this.phase = Phase.LOADING;
    this.phaseAt = now;
    for (const [p, s] of this.seats) this.out(p, ctl(T.RACE, this.raceSpec(s.seat)));
    this.broadcastRoom();
    return true;
  }

  drawWeather() {
    const odds = this.cfg.weather_odds;
    let total = 0;
    for (const k of Object.keys(odds)) total += odds[k];
    let r = Math.floor(this.rand() * Math.max(total, 1));
    for (const k of Object.keys(odds)) { if (r < odds[k]) return k; r -= odds[k]; }
    return 'clear';
  }

  raceSpec(mine) {
    const rows = [];
    for (const s of this.seats.values()) rows.push({ seat: s.seat, name: s.name, car: s.car, grid: s.grid, ai: false });
    for (let i = 0; i < (this.room.ai_count ?? 0); i++) rows.push({ seat: 100 + i, name: `AI ${i + 1}`, car: 0, grid: this.seats.size + i, ai: true });
    return { you: mine, room: { ...this.room }, rows, owner: this.seats.has(this.ownerPeer) ? this.seats.get(this.ownerPeer).seat : -1 };
  }

  allLoaded() { for (const s of this.seats.values()) if (s.lost < 0 && !s.loaded) return false; return true; }

  countdown(now) {
    this.phase = Phase.COUNTDOWN;
    this.phaseAt = now;
    this.goAt = now + this.cfg.countdown_ms;
    this.all(ctl(T.GO, { at: this.goAt }));
  }

  rematch() {
    this.room.rematch++;
    this.phase = Phase.ROOM;
    for (const [p, s] of this.seats) s.ready = p === this.ownerPeer || this.quick;
    this.broadcastRoom();
  }

  state(peer, st, now) {
    const s = this.seats.get(peer);
    if (st.seat >= 100) { if (peer === this.ownerPeer) this.aiStates.set(st.seat, st); return; }
    if (st.seat !== s.seat) { this.bad(peer, 'seat'); return; }
    if (this.phase !== Phase.RACING && this.phase !== Phase.COUNTDOWN) return;
    const prev = s.last;
    if (prev) {
      const dt = (st.t - prev.t) / 1000;
      if (dt <= 0) return;
      if (now - s.lastAt > this.cfg.gap_ms) s.gapUntil = now + this.cfg.grace_after_gap_ms;
      if (now >= s.gapUntil && this.phase === Phase.RACING) this.checkMove(s, prev, st, dt, now);
    }
    s.last = st;
    s.lastAt = now;
    if (this.phase === Phase.RACING && now >= s.gapUntil) this.checkClock(s, st, now);
  }

  vmax(s) { return s.top * this.cfg.speed_factor; }

  checkMove(s, prev, st, dt, now) {
    const d = Math.hypot(st.x - prev.x, st.y - prev.y);
    const respawn = (st.flags & F.RESPAWN) !== 0 || (prev.flags & F.RESPAWN) !== 0;
    if (!respawn && d > Math.max(this.cfg.jump_m, this.vmax(s) * dt)) { this.strike(s, now, `jump ${d.toFixed(1)} m`); return; }
    s.hist.push([st.t, st.x, st.y, respawn]);
    while (s.hist.length > 2 && st.t - s.hist[0][0] > 1100) s.hist.shift();
    const span = (st.t - s.hist[0][0]) / 1000;
    if (span >= 0.9) {
      const anyRespawn = s.hist.some((h) => h[3]);
      const avg = Math.hypot(st.x - s.hist[0][1], st.y - s.hist[0][2]) / span;
      if (!anyRespawn && avg > this.vmax(s)) { this.strike(s, now, `speed ${avg.toFixed(1)} m/s`); s.hist = []; }
    }
  }

  checkClock(s, st, now) {
    const auth = this.raceMs(now);
    if (!s.clock0) { s.clock0 = [st.t, auth]; return; }
    const span = auth - s.clock0[1];
    if (span >= this.cfg.clock_window_ms) {
      const mine = st.t - s.clock0[0];
      if (Math.abs(mine - span) > span * this.cfg.clock_tol) this.strike(s, now, `clock ${mine} vs ${span}`);
      s.clock0 = [st.t, auth];
    }
  }

  strike(s, now, why) {
    this.log.push(`strike seat ${s.seat}: ${why}`);
    s.strikes.push(now);
    while (s.strikes.length && now - s.strikes[0] > this.cfg.strike_ms) s.strikes.shift();
    if (s.strikes.length >= this.cfg.strikes_max) s.verified = false;
  }

  cp(peer, d, now) {
    if (this.phase !== Phase.RACING || !Object.keys(d).length) return;
    const s = this.seats.get(peer);
    const cps = this.road.cps ?? [];
    const n = cps.length;
    const cp = Math.trunc(Number(d.cp ?? -1));
    if (n > 0) {
      if (cp !== s.nextCp) return;
      if (cp < n && s.last) {
        const c = cps[cp];
        const tol = this.cfg.cp_tol_m + this.vmax(s) * 0.25;
        if (Math.hypot(s.last.x - c.x, s.last.y - c.y) > tol) { this.strike(s, now, `checkpoint ${cp} far`); return; }
      }
    }
    s.nextCp = cp + 1;
    if (cp >= n && n > 0) { s.lap++; s.nextCp = 0; }
  }

  finish(peer, d, now) {
    if (this.phase !== Phase.RACING || !Object.keys(d).length) return;
    const s = this.seats.get(peer);
    const seat = Math.trunc(Number(d.seat ?? s.seat));
    if (seat >= 100) { if (peer === this.ownerPeer) { this.aiFinish.set(seat, Number(d.t ?? 0)); this.noteFinish(now); } return; }
    if (s.fin >= 0) return;
    const claimed = Number(d.t ?? 0);
    const seen = Math.max(this.raceMs(now) - s.rtt * 0.5, 0);
    let official = claimed;
    if (this.room.mode === 'drift') {
      s.pts = Math.min(Number(d.points ?? 0), (this.cfg.drift_rate_max ?? 2500) * this.cfg.drift_seconds);
      official = seen;
    } else if (Math.abs(claimed - seen) > this.cfg.finish_tol_s * 1000) { official = seen; this.log.push(`finish of seat ${s.seat}: server time`); }
    const lapsNeeded = (this.road.closed ?? true) ? this.room.laps : 1;
    if (Object.keys(this.road).length && this.room.mode !== 'drift' && s.lap < lapsNeeded - 1) { this.strike(s, now, 'finish early'); official = Math.max(official, seen); }
    s.fin = official;
    this.noteFinish(now);
  }

  noteFinish(now) {
    if (this.firstFinishAt < 0) this.firstFinishAt = now;
    for (const s of this.seats.values()) if (s.lost < 0 && s.fin < 0) return;
    this.end(now);
  }

  message(peer, d, now) {
    const s = this.seats.get(peer);
    const id = Math.trunc(Number(d.id ?? -1));
    if (id < 0 || id >= this.cfg.messages.length) { this.bad(peer, 'message'); return; }
    if (now - (this.msgAt.get(peer) ?? -9999) < 1000) return;
    this.msgAt.set(peer, now);
    this.all(ctl(T.MSG, { seat: s.seat, id }));
  }

  chat(peer, d, now) {
    if (this.phase !== Phase.ROOM && this.phase !== Phase.RESULTS) return;
    const s = this.seats.get(peer);
    if (!s) return;
    const text = String(d.text ?? '').replace(/[\r\n\t\x00-\x1f\x7f]/g, ' ').replace(/\s+/g, ' ').trim().slice(0, 120);
    if (!text) return;
    if (now - (this.chatAt.get(peer) ?? -9999) < 2000) return;
    if (Names.isBlocked(text, this.cfg.blocked_words ?? [])) return;
    this.chatAt.set(peer, now);
    this.all(ctl(T.CHAT, { seat: s.seat, name: s.name, av: s.av, text, ts: now }));
  }

  taunt(peer, d, now) {
    if (this.phase !== Phase.COUNTDOWN && this.phase !== Phase.RACING) return;
    const s = this.seats.get(peer);
    if (!s) return;
    if (now - (this.tauntAt.get(peer) ?? -9999) < 4500) return;
    const presetId = String(d.id ?? '').slice(0, 32);
    const emoji = String(d.emoji ?? '').slice(0, 16);
    const text = String(d.text ?? '').replace(/[\r\n\t\x00-\x1f\x7f]/g, ' ').replace(/\s+/g, ' ').trim().slice(0, 24);
    if (!presetId && !text) return;
    if (text && Names.isBlocked(text, this.cfg.blocked_words ?? [])) return;
    this.tauntAt.set(peer, now);
    this.all(ctl(T.TAUNT, { seat: s.seat, name: s.name, av: s.av, id: presetId, emoji, text }));
  }

  tick(now) {
    if (this.phase === Phase.ROOM && this.rttDirty && now - this.lastRttBroadcast >= 2000) {
      this.rttDirty = false;
      this.lastRttBroadcast = now;
      this.broadcastRoom();
    }
    if (this.quick && this.phase === Phase.ROOM && this.firstJoinAt >= 0) {
      if (this.humans() >= this.maxSeats() || now - this.firstJoinAt >= this.cfg.ai_fill_wait_ms) { this.room.ai = true; this.start(now); }
    }
    switch (this.phase) {
      case Phase.LOADING:
        if (now - this.phaseAt > this.cfg.load_wait_ms) {
          for (const [p, s] of [...this.seats]) if (!s.loaded && s.lost < 0) { this.out(p, ctl(T.ERROR, { code: 'slow', text: 'Your phone took too long to load.' })); this.remove(p); }
          this.countdown(now);
        }
        break;
      case Phase.COUNTDOWN:
        if (now >= this.goAt) { this.phase = Phase.RACING; this.lastSend = now; this.broadcastRoom(); }
        break;
      case Phase.RACING:
        this.lostCheck(now);
        if (this.firstFinishAt >= 0 && now - this.firstFinishAt > this.cfg.finish_wait_ms) this.end(now);
        if (this.phase === Phase.RACING && now - this.lastSend >= 1000 / this.cfg.send_hz) { this.lastSend = now; this.bundle(); }
        break;
      default:
    }
    if (this.phase === Phase.RACING && this.humans() === 0 && this.seats.size) this.end(now);
  }

  lostCheck(now) {
    for (const s of this.seats.values()) if (s.lost >= 0 && now - s.lost > this.cfg.reconnect_ms) { s.fin = s.fin >= 0 ? s.fin : -2; s.left = true; }
    let all = true;
    for (const s of this.seats.values()) if (!s.left && s.fin < 0) all = false;
    if (all && this.seats.size) this.end(now);
  }

  bundle() {
    const list = [];
    for (const s of this.seats.values()) if (s.last) list.push(s.last);
    for (const st of this.aiStates.values()) list.push(st);
    if (!list.length) return;
    for (const [p, s] of this.seats) {
      if (s.lost >= 0) continue;
      const mine = list.filter((st) => st.seat !== s.seat);
      if (mine.length) this.out(p, packStates(mine));
    }
  }

  end() {
    if (this.phase === Phase.RESULTS) return;
    this.phase = Phase.RESULTS;
    const length = this.road.length ?? 1000;
    const lenTotal = length * ((this.road.closed ?? true) ? this.room.laps : 1);
    const rows = [];
    for (const s of this.seats.values()) {
      const done = s.fin >= 0;
      const dist = s.last ? Math.max(s.last.s - 200, 0) : 0;   // a state's s is the whole distance driven, plus 200
      rows.push({ seat: s.seat, pid: s.passId, name: s.name, time: done ? s.fin : -1, points: s.pts, dist: Math.min(dist, lenTotal), verified: s.verified, left: s.left, ai: false, car: s.car });
    }
    for (const [k, st] of this.aiStates) rows.push({ seat: k, name: `AI ${k - 99}`, time: this.aiFinish.get(k) ?? -1, points: 0, dist: Math.min(Math.max(st.s - 200, 0), lenTotal), verified: true, left: false, ai: true, car: 0 });
    rows.sort((a, b) => this.before(a, b));
    rows.forEach((r, i) => { r.place = i + 1; });
    this.results = rows;
    this.all(ctl(T.RESULTS, { race_id: this.room.race_id, mode: this.room.mode, rows }));
    this.broadcastRoom();
    if (typeof this.onEnd === 'function') {
      try { this.onEnd({ room: { ...this.room }, rows }); } catch { /* never break room */ }
    }
  }

  before(a, b) {
    if (a.verified !== b.verified) return a.verified ? -1 : 1;
    const fa = a.time >= 0, fb = b.time >= 0;
    if (this.room.mode === 'drift') { if (a.points !== b.points) return b.points - a.points; }
    else if (fa !== fb) return fa ? -1 : 1;
    else if (fa && a.time !== b.time) return a.time - b.time;
    if (a.dist !== b.dist) return b.dist - a.dist;
    return a.seat - b.seat;
  }
}
