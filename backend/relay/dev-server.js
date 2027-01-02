// A local stand-in for the Worker, for tests on one PC: the same Referee and codec, over plain WebSocket (ws://).
// node dev-server.js [port]     (needs `npm install ws --no-save`). Not used in production.
import http from 'node:http';
import crypto from 'node:crypto';
import { WebSocketServer } from 'ws';
import net from '../../data/net.json' with { type: 'json' };
import roads from './src/data/net_roads.json' with { type: 'json' };
import cars from './src/data/net_cars.json' with { type: 'json' };
import { Referee } from './src/referee.js';
import { T, ctl, typeOf, body, MAX_BYTES } from './src/codec.js';
import { cleanCode } from './src/names.js';

const SECRET = process.env.PASS_SECRET ?? 'dev-only-secret';
const port = Number(process.argv[2] ?? 8787);
const rooms = new Map();
const open = new Map();
const sign = (id) => crypto.createHmac('sha256', SECRET).update(id).digest('hex').slice(0, 32);
const send = (res, d, status = 200) => { res.writeHead(status, { 'content-type': 'application/json' }); res.end(JSON.stringify(d)); };

const server = http.createServer((req, res) => {
  let data = '';
  req.on('data', (c) => { data += c; });
  req.on('end', () => {
    if (req.url === '/status') return send(res, { open: true, min_app: '', message: '', protocol: net.protocol });
    if (req.url === '/guest' && req.method === 'POST') { const id = crypto.randomBytes(8).toString('hex'); return send(res, { id, pass: `${id}.${sign(id)}` }); }
    if (req.url === '/quick' && req.method === 'POST') {
      const d = JSON.parse(data || '{}');
      const mode = d.mode === 'sprint' ? 'sprint' : 'circuit';
      const key = `${d.hash}|${d.app}|${d.tier}|${mode}`;
      const now = Date.now();
      const slot = open.get(key);
      if (slot && now - slot.at < net.ai_fill_wait_ms && slot.n < (net.seats[mode] ?? 6)) { slot.n++; return send(res, { code: slot.code, joined: slot.n }); }
      let code = '';
      for (let i = 0; i < net.code_len; i++) code += net.code_chars[crypto.randomInt(net.code_chars.length)];
      open.set(key, { code, at: now, n: 1 });
      return send(res, { code, joined: 1 });
    }
    send(res, { error: 'not_found' }, 404);
  });
});

const wss = new WebSocketServer({ noServer: true });
server.on('upgrade', (req, socket, head) => {
  const url = new URL(req.url, 'http://x');
  const m = url.pathname.match(/^\/ws\/([A-Za-z0-9]+)$/);
  const code = m ? cleanCode(m[1], net.code_chars, net.code_len) : '';
  const [id, sig] = String(url.searchParams.get('pass') ?? '').split('.');
  if (!code || !id || sign(id) !== sig) { socket.destroy(); return; }
  wss.handleUpgrade(req, socket, head, (ws) => join(ws, code, id, url));
});

function join(ws, code, guest, url) {
  let room = rooms.get(code);
  if (!room) {
    const peers = new Map();
    const ref = new Referee(net, { roadOf: (r) => roads[r] ?? {}, carOf: (cid) => cars[String(cid)] ?? {}, send: (p, b) => { const s = peers.get(p); if (s && s.readyState === 1) s.send(b); } });
    ref.room.code = code;
    ref.room.hash = String(url.searchParams.get('hash') ?? '');
    ref.room.app = String(url.searchParams.get('app') ?? '');
    ref.quick = url.searchParams.get('quick') === '1';
    if (process.env.QUICK_LAPS) ref.room.laps = Number(process.env.QUICK_LAPS);   // dev only: short races for tests
    let lastPhase = ref.phase; ref.log = () => { if (lastPhase !== ref.phase) { console.log(`room ${code} phase ${lastPhase} -> ${ref.phase}`, ref.phase === 4 ? JSON.stringify(ref.results).slice(0, 1200) : ''); lastPhase = ref.phase; } };
    room = { ref, peers, next: 1, timer: setInterval(() => { ref.tick(Date.now()); ref.log(); }, 50) };
    rooms.set(code, room);
  }
  const peer = room.next++;
  room.peers.set(peer, ws);
  ws.on('message', (data) => {
    let b = new Uint8Array(data);
    if (b.length > MAX_BYTES) return;
    if (typeOf(b) === T.HELLO) { const d = body(b); d.pass = guest; b = ctl(T.HELLO, d); }
    room.ref.onPacket(peer, b, Date.now()); room.ref.log();
  });
  ws.on('close', () => {
    room.peers.delete(peer);
    room.ref.peerLost(peer, Date.now());
    if (room.peers.size === 0) { clearInterval(room.timer); rooms.delete(code); }
  });
}

server.listen(port, () => console.log(`dev server on ${port}`));
