// DriftLine online: the room server. A Cloudflare Worker (free plan) with two Durable Objects: Room (one per race room,
// holds the referee) and Lobby (hands quick-match players the same room code). No secret is in this file: PASS_SECRET is
// set with `wrangler secret put PASS_SECRET`. See docs/online-setup.md.
import net from '../../../data/net.json';
import roads from './data/net_roads.json';
import cars from './data/net_cars.json';
import { Referee, Phase } from './referee.js';
import { T, ctl, typeOf, body, MAX_BYTES } from './codec.js';
import { cleanCode } from './names.js';

const JSON_HEADERS = { 'content-type': 'application/json', 'access-control-allow-origin': '*', 'cache-control': 'no-store' };
const json = (d, status = 200) => new Response(JSON.stringify(d), { status, headers: JSON_HEADERS });

const hex = (buf) => [...new Uint8Array(buf)].map((x) => x.toString(16).padStart(2, '0')).join('');

async function sign(secret, text) {
  const key = await crypto.subtle.importKey('raw', new TextEncoder().encode(secret), { name: 'HMAC', hash: 'SHA-256' }, false, ['sign']);
  return hex(await crypto.subtle.sign('HMAC', key, new TextEncoder().encode(text))).slice(0, 32);
}

/** A guest pass is "id.signature". Returns the id when the signature is ours, else ''. */
export async function checkPass(secret, pass) {
  const [id, sig] = String(pass ?? '').split('.');
  if (!secret || !id || !sig || id.length !== 16) return '';
  return (await sign(secret, id)) === sig ? id : '';
}

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    if (request.method === 'OPTIONS') return new Response(null, { headers: { ...JSON_HEADERS, 'access-control-allow-methods': 'GET,POST', 'access-control-allow-headers': 'content-type' } });
    if (url.pathname === '/status') {
      return json({ open: String(env.ONLINE_OPEN ?? '1') === '1', min_app: String(env.MIN_APP ?? ''), message: String(env.STATUS_MESSAGE ?? ''), protocol: net.protocol });
    }
    if (String(env.ONLINE_OPEN ?? '1') !== '1') return json({ error: 'closed', text: String(env.STATUS_MESSAGE || 'Online play is closed for now.') }, 503);
    if (url.pathname === '/guest' && request.method === 'POST') {
      if (!env.PASS_SECRET) return json({ error: 'setup', text: 'The server has no secret set.' }, 500);
      const id = hex(crypto.getRandomValues(new Uint8Array(8)));
      return json({ id, pass: `${id}.${await sign(env.PASS_SECRET, id)}` });
    }
    if (url.pathname === '/quick' && request.method === 'POST') {
      const lobby = env.LOBBY.get(env.LOBBY.idFromName('lobby'));
      return lobby.fetch(new Request('https://lobby/find', { method: 'POST', body: await request.text() }));
    }
    const m = url.pathname.match(/^\/ws\/([A-Za-z0-9]+)$/);
    if (m) {
      if (request.headers.get('Upgrade') !== 'websocket') return json({ error: 'upgrade' }, 426);
      const code = cleanCode(m[1], net.code_chars, net.code_len);
      if (!code) return json({ error: 'code', text: 'That room code does not look right.' }, 400);
      const id = await checkPass(env.PASS_SECRET, url.searchParams.get('pass'));
      if (!id) return json({ error: 'pass', text: 'Sign-in failed.' }, 401);
      const room = env.ROOM.get(env.ROOM.idFromName(code));
      const fwd = new Request(request);
      fwd.headers.set('x-guest-id', id);
      fwd.headers.set('x-room-code', code);
      return room.fetch(fwd);
    }
    return json({ error: 'not_found' }, 404);
  },
};

/** One room: a Referee, its sockets, and a timer while anybody is in. */
export class Room {
  constructor(state, env) {
    this.state = state;
    this.env = env;
    this.ref = null;
    this.peers = new Map();   // peer number -> socket
    this.next = 1;
    this.timer = null;
  }

  async fetch(request) {
    const url = new URL(request.url);
    const [client, server] = Object.values(new WebSocketPair());
    server.accept();
    if (!this.ref) {
      this.ref = new Referee(net, { roadOf: (r) => roads[r] ?? {}, carOf: (id) => cars[String(id)] ?? {}, send: (p, b) => this.send(p, b) });
      this.ref.room.code = request.headers.get('x-room-code');
      this.ref.room.hash = String(url.searchParams.get('hash') ?? '');
      this.ref.room.app = String(url.searchParams.get('app') ?? '');
      this.ref.quick = url.searchParams.get('quick') === '1';
    }
    const peer = this.next++;
    const guest = request.headers.get('x-guest-id');
    this.peers.set(peer, server);
    server.addEventListener('message', (ev) => this.onMessage(peer, guest, ev.data));
    const gone = () => { if (this.peers.delete(peer)) { this.ref.peerLost(peer, Date.now()); this.stopIfEmpty(); } };
    server.addEventListener('close', gone);
    server.addEventListener('error', gone);
    if (!this.timer) this.timer = setInterval(() => this.ref.tick(Date.now()), 50);
    return new Response(null, { status: 101, webSocket: client });
  }

  onMessage(peer, guest, data) {
    let b = typeof data === 'string' ? new TextEncoder().encode(data) : new Uint8Array(data);
    if (b.length > MAX_BYTES) return;
    if (typeOf(b) === T.HELLO) {   // the pass is the one the Worker checked, never what the client says
      const d = body(b);
      d.pass = guest;
      b = ctl(T.HELLO, d);
    }
    this.ref.onPacket(peer, b, Date.now());
  }

  send(peer, b) {
    const ws = this.peers.get(peer);
    if (!ws) return;
    try { ws.send(b); } catch { /* a closing socket */ }
  }

  stopIfEmpty() {
    if (this.peers.size === 0 && this.timer) { clearInterval(this.timer); this.timer = null; }
  }
}

/** Quick match: the same code for players who want the same race. */
export class Lobby {
  constructor() { this.open = new Map(); }

  async fetch(request) {
    const d = JSON.parse((await request.text()) || '{}');
    const mode = d.mode === 'sprint' ? 'sprint' : 'circuit';
    const key = `${String(d.hash ?? '')}|${String(d.app ?? '')}|${String(d.tier ?? 'F').slice(0, 2)}|${mode}`;
    const now = Date.now();
    const slot = this.open.get(key);
    const max = net.seats[mode] ?? 6;
    if (slot && now - slot.at < net.ai_fill_wait_ms && slot.n < max) {
      slot.n++;
      return json({ code: slot.code, joined: slot.n });
    }
    const alphabet = net.code_chars;
    let code = '';
    for (let i = 0; i < net.code_len; i++) code += alphabet[crypto.getRandomValues(new Uint8Array(1))[0] % alphabet.length];
    this.open.set(key, { code, at: now, n: 1 });
    for (const [k, v] of this.open) if (now - v.at > 60000) this.open.delete(k);
    return json({ code, joined: 1 });
  }
}
