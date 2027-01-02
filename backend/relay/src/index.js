// DriftLine online: Cloudflare Worker (free plan) with Durable Objects (Room, Lobby, SocialHub) + D1 (driftline_db).
// No secret is in this file: PASS_SECRET and optional FCM_SA_JSON are set via `wrangler secret put`.
import net from '../../../data/net.json';
import roads from './data/net_roads.json';
import cars from './data/net_cars.json';
import avatarsCfg from '../../../data/avatars.json';
import { Referee } from './referee.js';
import { T, ctl, typeOf, body, MAX_BYTES } from './codec.js';
import { cleanCode, isBlocked } from './names.js';
import { SocialHub, threadIdOf } from './social_hub.js';

export { SocialHub };

const JSON_HEADERS = {
  'content-type': 'application/json',
  'access-control-allow-origin': '*',
  'cache-control': 'no-store',
};
const json = (d, status = 200) => new Response(JSON.stringify(d), { status, headers: JSON_HEADERS });
const hex = (buf) => [...new Uint8Array(buf)].map((x) => x.toString(16).padStart(2, '0')).join('');
const VALID_PRESETS = new Set((avatarsCfg.presets || []).map((p) => p.id));
const MAX_AVATAR_BYTES = Number(avatarsCfg.max_upload_bytes || 25600);
const NAME_COOLDOWN_MS = 24 * 60 * 60 * 1000;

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

function extractPass(request, url) {
  return request.headers.get('x-pass') || url.searchParams.get('pass') || '';
}

function sanitizeDisplayName(raw) {
  let out = '';
  for (const ch of String(raw ?? '').trim()) if (/[A-Za-z0-9 ]/.test(ch)) out += ch;
  while (out.includes('  ')) out = out.replaceAll('  ', ' ');
  out = out.trim().slice(0, 12).trim();
  if (out.replaceAll(' ', '').length < 3 || isBlocked(out, net.blocked_words || [])) return '';
  return out;
}

function isWebp(bytes) {
  return bytes.length >= 12 &&
    bytes[0] === 0x52 && bytes[1] === 0x49 && bytes[2] === 0x46 && bytes[3] === 0x46 && // RIFF
    bytes[8] === 0x57 && bytes[9] === 0x45 && bytes[10] === 0x42 && bytes[11] === 0x50; // WEBP
}

async function ensurePlayer(db, id) {
  if (!db) return { id, display_name: 'Driver', tag: String(parseInt(id.slice(0, 4), 16) % 10000).padStart(4, '0'), avatar_type: 'preset', avatar_val: 'helmet_green', avatar_rev: 0, avatar_banned: 0, dm_privacy: 'everyone', name_changed_at: 0 };
  let row = await db.prepare(
    'SELECT id, display_name, tag, avatar_type, avatar_val, avatar_rev, avatar_banned, dm_privacy, name_changed_at FROM players WHERE id = ?'
  ).bind(id).first();
  if (!row) {
    const tag = String(parseInt(id.slice(0, 4), 16) % 10000).padStart(4, '0');
    const now = Date.now();
    await db.prepare(
      'INSERT OR IGNORE INTO players (id, display_name, tag, name_lower, avatar_type, avatar_val, avatar_rev, avatar_banned, dm_privacy, fcm_token, name_changed_at, created_at) VALUES (?, ?, ?, ?, ?, ?, 0, 0, ?, ?, 0, ?)'
    ).bind(id, 'Driver', tag, 'driver', 'preset', 'helmet_green', 'everyone', '', now).run();
    row = { id, display_name: 'Driver', tag, avatar_type: 'preset', avatar_val: 'helmet_green', avatar_rev: 0, avatar_banned: 0, dm_privacy: 'everyone', name_changed_at: 0 };
  }
  return row;
}

function publicProfile(row) {
  return {
    id: row.id,
    name: row.display_name,
    tag: row.tag,
    av: {
      type: row.avatar_banned ? 'preset' : row.avatar_type,
      val: row.avatar_banned ? 'helmet_green' : row.avatar_val,
      rev: Number(row.avatar_rev || 0),
    },
  };
}

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    if (request.method === 'OPTIONS') {
      return new Response(null, {
        headers: {
          ...JSON_HEADERS,
          'access-control-allow-methods': 'GET,POST,DELETE,OPTIONS',
          'access-control-allow-headers': 'content-type,x-pass',
        },
      });
    }
    if (url.pathname === '/status') {
      return json({ open: String(env.ONLINE_OPEN ?? '1') === '1', min_app: String(env.MIN_APP ?? ''), message: String(env.STATUS_MESSAGE ?? ''), protocol: net.protocol });
    }
    if (String(env.ONLINE_OPEN ?? '1') !== '1') {
      return json({ error: 'closed', text: String(env.STATUS_MESSAGE || 'Online play is closed for now.') }, 503);
    }

    // --- Guest pass creation ---
    if (url.pathname === '/guest' && request.method === 'POST') {
      if (!env.PASS_SECRET) return json({ error: 'setup', text: 'The server has no secret set.' }, 500);
      const id = hex(crypto.getRandomValues(new Uint8Array(8)));
      const row = await ensurePlayer(env.driftline_db, id);
      return json({ id, pass: `${id}.${await sign(env.PASS_SECRET, id)}`, profile: publicProfile(row) });
    }

    // --- Public immutable custom avatar serving (D1 BLOB, $0 / no R2 card) ---
    const avMatch = url.pathname.match(/^\/avatars\/([a-f0-9]{16})$/);
    if (avMatch && request.method === 'GET') {
      if (!env.driftline_db) return json({ error: 'not_found' }, 404);
      const row = await env.driftline_db.prepare(
        'SELECT avatar_blob, avatar_banned, avatar_type FROM players WHERE id = ?'
      ).bind(avMatch[1]).first();
      if (!row || row.avatar_banned || row.avatar_type !== 'custom' || !row.avatar_blob) {
        return new Response(null, { status: 404, headers: { 'access-control-allow-origin': '*' } });
      }
      const bytes = row.avatar_blob instanceof Uint8Array ? row.avatar_blob : new Uint8Array(row.avatar_blob);
      return new Response(bytes, {
        status: 200,
        headers: {
          'content-type': 'image/webp',
          'access-control-allow-origin': '*',
          'cache-control': 'public, max-age=31536000, immutable',
        },
      });
    }

    // --- Quick match ---
    if (url.pathname === '/quick' && request.method === 'POST') {
      const lobby = env.LOBBY.get(env.LOBBY.idFromName('lobby'));
      return lobby.fetch(new Request('https://lobby/find', { method: 'POST', body: await request.text() }));
    }

    // --- Online Leaderboards (server-verified D1 standings & track records) ---
    if (url.pathname === '/leaderboard/wins' && request.method === 'GET') {
      if (!env.driftline_db) return json({ rows: [], me: null });
      const limit = Math.min(Math.max(Number(url.searchParams.get('limit') || 50), 1), 100);
      const res = await env.driftline_db.prepare(
        `SELECT s.player_id, s.wins, s.podiums, s.races, s.rating,
                p.display_name, p.tag, p.avatar_type, p.avatar_val, p.avatar_rev, p.avatar_banned
         FROM online_stats s
         JOIN players p ON p.id = s.player_id
         ORDER BY s.wins DESC, s.rating DESC, s.podiums DESC
         LIMIT ?`
      ).bind(limit).all();
      const rows = (res.results || []).map((r, i) => ({
        rank: i + 1,
        id: r.player_id,
        name: r.display_name,
        tag: r.tag,
        av: { type: r.avatar_banned ? 'preset' : r.avatar_type, val: r.avatar_banned ? 'helmet_green' : r.avatar_val, rev: Number(r.avatar_rev || 0) },
        wins: Number(r.wins || 0),
        podiums: Number(r.podiums || 0),
        races: Number(r.races || 0),
        rating: Number(r.rating || 1000),
      }));
      let me = null;
      const myId = await checkPass(env.PASS_SECRET, extractPass(request, url));
      if (myId) {
        const mine = await env.driftline_db.prepare(
          'SELECT wins, podiums, races, rating FROM online_stats WHERE player_id = ?'
        ).bind(myId).first();
        if (mine) {
          const better = await env.driftline_db.prepare(
            'SELECT COUNT(*) AS n FROM online_stats WHERE wins > ? OR (wins = ? AND rating > ?)'
          ).bind(mine.wins, mine.wins, mine.rating).first();
          me = { rank: Number(better?.n || 0) + 1, wins: Number(mine.wins), podiums: Number(mine.podiums), races: Number(mine.races), rating: Number(mine.rating) };
        }
      }
      return new Response(JSON.stringify({ rows, me }), {
        status: 200,
        headers: { ...JSON_HEADERS, 'cache-control': myId ? 'no-store' : 'public, max-age=30' },
      });
    }

    if (url.pathname === '/leaderboard/track' && request.method === 'GET') {
      if (!env.driftline_db) return json({ rows: [], me: null });
      const route = String(url.searchParams.get('route') || '').slice(0, 64);
      const tier = String(url.searchParams.get('tier') || 'F').slice(0, 2);
      const mode = url.searchParams.get('mode') === 'sprint' ? 'sprint' : 'circuit';
      const laps = mode === 'sprint' ? 1 : Math.min(Math.max(Number(url.searchParams.get('laps') || 3), 1), 5);
      const ownParts = url.searchParams.get('own_parts') === '1' ? 1 : 0;
      const limit = Math.min(Math.max(Number(url.searchParams.get('limit') || 50), 1), 100);
      if (!route) return json({ rows: [], me: null });
      const res = await env.driftline_db.prepare(
        `SELECT t.player_id, t.car_id, t.best_ms, t.achieved_at,
                p.display_name, p.tag, p.avatar_type, p.avatar_val, p.avatar_rev, p.avatar_banned
         FROM track_records t
         JOIN players p ON p.id = t.player_id
         WHERE t.route = ? AND t.tier = ? AND t.mode = ? AND t.laps = ? AND t.own_parts = ?
         ORDER BY t.best_ms ASC
         LIMIT ?`
      ).bind(route, tier, mode, laps, ownParts, limit).all();
      const rows = (res.results || []).map((r, i) => ({
        rank: i + 1,
        id: r.player_id,
        name: r.display_name,
        tag: r.tag,
        av: { type: r.avatar_banned ? 'preset' : r.avatar_type, val: r.avatar_banned ? 'helmet_green' : r.avatar_val, rev: Number(r.avatar_rev || 0) },
        car: Number(r.car_id || 1),
        best_ms: Number(r.best_ms || 0),
        achieved_at: Number(r.achieved_at || 0),
      }));
      let me = null;
      const myId = await checkPass(env.PASS_SECRET, extractPass(request, url));
      if (myId) {
        const mine = await env.driftline_db.prepare(
          'SELECT car_id, best_ms FROM track_records WHERE route = ? AND tier = ? AND mode = ? AND laps = ? AND own_parts = ? AND player_id = ?'
        ).bind(route, tier, mode, laps, ownParts, myId).first();
        if (mine) {
          const faster = await env.driftline_db.prepare(
            'SELECT COUNT(*) AS n FROM track_records WHERE route = ? AND tier = ? AND mode = ? AND laps = ? AND own_parts = ? AND best_ms < ?'
          ).bind(route, tier, mode, laps, ownParts, mine.best_ms).first();
          me = { rank: Number(faster?.n || 0) + 1, car: Number(mine.car_id), best_ms: Number(mine.best_ms) };
        }
      }
      return new Response(JSON.stringify({ rows, me }), {
        status: 200,
        headers: { ...JSON_HEADERS, 'cache-control': myId ? 'no-store' : 'public, max-age=30' },
      });
    }

    // --- Authenticated Profile, DM, Block, Report, and Social WebSocket routes ---
    if (url.pathname === '/ws/social') {
      if (request.headers.get('Upgrade') !== 'websocket') return json({ error: 'upgrade' }, 426);
      const id = await checkPass(env.PASS_SECRET, extractPass(request, url));
      if (!id) return json({ error: 'pass', text: 'Sign-in failed.' }, 401);
      const row = await ensurePlayer(env.driftline_db, id);
      const prof = publicProfile(row);
      const hub = env.SOCIAL.get(env.SOCIAL.idFromName('global'));
      const fwd = new Request(request);
      fwd.headers.set('x-guest-id', id);
      fwd.headers.set('x-player-name', prof.name);
      fwd.headers.set('x-player-tag', prof.tag);
      fwd.headers.set('x-player-av', JSON.stringify(prof.av));
      return hub.fetch(fwd);
    }

    if (url.pathname.startsWith('/profile') || url.pathname.startsWith('/dm') || url.pathname.startsWith('/block') || url.pathname === '/report') {
      const id = await checkPass(env.PASS_SECRET, extractPass(request, url));
      if (!id) return json({ error: 'pass', text: 'Sign-in failed.' }, 401);
      if (!env.driftline_db) return json({ error: 'db', text: 'Social database not configured.' }, 503);
      const me = await ensurePlayer(env.driftline_db, id);

      if (url.pathname === '/profile/me' && request.method === 'GET') {
        const unreadRow = await env.driftline_db.prepare(
          'SELECT COUNT(*) AS n FROM direct_messages WHERE recipient_id = ? AND read_at = 0'
        ).bind(id).first();
        return json({ ...publicProfile(me), dm_privacy: me.dm_privacy, unread_dms: Number(unreadRow?.n || 0), name_changed_at: Number(me.name_changed_at || 0) });
      }

      if (url.pathname === '/profile/name' && request.method === 'POST') {
        const d = await request.json().catch(() => ({}));
        const clean = sanitizeDisplayName(d.name);
        if (!clean) return json({ error: 'invalid_name', text: 'Use 3–12 letters or numbers (no blocked words).' }, 400);
        const now = Date.now();
        if (me.name_changed_at > 0 && now - me.name_changed_at < NAME_COOLDOWN_MS && clean.toLowerCase() !== me.display_name.toLowerCase()) {
          const hrs = Math.ceil((NAME_COOLDOWN_MS - (now - me.name_changed_at)) / 3600000);
          return json({ error: 'cooldown', text: `You can rename again in ${hrs}h.` }, 429);
        }
        await env.driftline_db.prepare(
          'UPDATE players SET display_name = ?, name_lower = ?, name_changed_at = ? WHERE id = ?'
        ).bind(clean, clean.toLowerCase(), now, id).run();
        return json({ ok: true, name: clean, tag: me.tag });
      }

      if (url.pathname === '/profile/avatar' && request.method === 'POST') {
        const ct = request.headers.get('content-type') || '';
        if (ct.includes('image/webp') || ct.includes('application/octet-stream')) {
          const buf = new Uint8Array(await request.arrayBuffer());
          if (buf.length < 12 || buf.length > MAX_AVATAR_BYTES || !isWebp(buf)) {
            return json({ error: 'bad_image', text: 'Avatar must be a WebP image under 25 KB.' }, 400);
          }
          const nextRev = Number(me.avatar_rev || 0) + 1;
          await env.driftline_db.prepare(
            'UPDATE players SET avatar_type = ?, avatar_val = ?, avatar_blob = ?, avatar_rev = ?, avatar_banned = 0 WHERE id = ?'
          ).bind('custom', id, buf, nextRev, id).run();
          return json({ ok: true, av: { type: 'custom', val: id, rev: nextRev } });
        }
        const d = await request.json().catch(() => ({}));
        const avType = d.type === 'driver' ? 'driver' : 'preset';
        const val = avType === 'preset' ? (VALID_PRESETS.has(String(d.val)) ? String(d.val) : 'helmet_green') : String(d.val || 'driver').slice(0, 32);
        const nextRev = Number(me.avatar_rev || 0) + 1;
        await env.driftline_db.prepare(
          'UPDATE players SET avatar_type = ?, avatar_val = ?, avatar_rev = ? WHERE id = ?'
        ).bind(avType, val, nextRev, id).run();
        return json({ ok: true, av: { type: avType, val, rev: nextRev } });
      }

      if (url.pathname === '/profile/settings' && request.method === 'POST') {
        const d = await request.json().catch(() => ({}));
        const priv = d.dm_privacy === 'none' ? 'none' : 'everyone';
        await env.driftline_db.prepare('UPDATE players SET dm_privacy = ? WHERE id = ?').bind(priv, id).run();
        return json({ ok: true, dm_privacy: priv });
      }

      if (url.pathname === '/profile/push-token' && request.method === 'POST') {
        const d = await request.json().catch(() => ({}));
        const tok = String(d.token || '').trim().slice(0, 512);
        await env.driftline_db.prepare('UPDATE players SET fcm_token = ? WHERE id = ?').bind(tok, id).run();
        return json({ ok: true });
      }

      if (url.pathname === '/dm/inbox' && request.method === 'GET') {
        const rows = await env.driftline_db.prepare(
          `SELECT dm.thread_id, dm.sender_id, dm.recipient_id, dm.body, dm.created_at,
            (SELECT COUNT(*) FROM direct_messages u WHERE u.thread_id = dm.thread_id AND u.recipient_id = ? AND u.read_at = 0) AS unread
           FROM direct_messages dm
           WHERE dm.id IN (
             SELECT MAX(id) FROM direct_messages WHERE sender_id = ? OR recipient_id = ? GROUP BY thread_id
           )
           ORDER BY dm.id DESC LIMIT 30`
        ).bind(id, id, id).all();
        const threads = [];
        for (const r of rows.results || []) {
          const otherId = r.sender_id === id ? r.recipient_id : r.sender_id;
          const p = await ensurePlayer(env.driftline_db, otherId);
          threads.push({
            thread_id: r.thread_id,
            other: publicProfile(p),
            last_body: r.body,
            last_at: r.created_at,
            unread: Number(r.unread || 0),
          });
        }
        return json({ threads });
      }

      const thMatch = url.pathname.match(/^\/dm\/thread\/([a-f0-9]{16})$/);
      if (thMatch && request.method === 'GET') {
        const otherId = thMatch[1];
        const tid = threadIdOf(id, otherId);
        const rows = await env.driftline_db.prepare(
          'SELECT id, sender_id, recipient_id, body, created_at FROM direct_messages WHERE thread_id = ? ORDER BY id DESC LIMIT 50'
        ).bind(tid).all();
        await env.driftline_db.prepare(
          'UPDATE direct_messages SET read_at = ? WHERE thread_id = ? AND recipient_id = ? AND read_at = 0'
        ).bind(Date.now(), tid, id).run();
        const other = await ensurePlayer(env.driftline_db, otherId);
        return json({ other: publicProfile(other), messages: (rows.results || []).reverse() });
      }

      if (url.pathname === '/block' && request.method === 'POST') {
        const d = await request.json().catch(() => ({}));
        const target = String(d.target || '').trim();
        if (target.length !== 16 || target === id) return json({ error: 'bad_target' }, 400);
        await env.driftline_db.prepare('INSERT OR IGNORE INTO blocks (blocker_id, blocked_id, created_at) VALUES (?, ?, ?)').bind(id, target, Date.now()).run();
        return json({ ok: true });
      }

      const unblk = url.pathname.match(/^\/block\/([a-f0-9]{16})$/);
      if (unblk && request.method === 'DELETE') {
        await env.driftline_db.prepare('DELETE FROM blocks WHERE blocker_id = ? AND blocked_id = ?').bind(id, unblk[1]).run();
        return json({ ok: true });
      }

      if (url.pathname === '/blocks' && request.method === 'GET') {
        const rows = await env.driftline_db.prepare('SELECT blocked_id FROM blocks WHERE blocker_id = ?').bind(id).all();
        return json({ blocks: (rows.results || []).map((r) => r.blocked_id) });
      }

      if (url.pathname === '/report' && request.method === 'POST') {
        const d = await request.json().catch(() => ({}));
        const target = String(d.target || '').slice(0, 32);
        const kind = ['name', 'avatar', 'chat', 'taunt'].includes(d.kind) ? d.kind : 'chat';
        const sample = String(d.sample || '').slice(0, 200);
        if (!target) return json({ error: 'bad_target' }, 400);
        await env.driftline_db.prepare(
          'INSERT INTO reports (reporter_id, target_id, kind, sample, created_at) VALUES (?, ?, ?, ?, ?)'
        ).bind(id, target, kind, sample, Date.now()).run();
        return json({ ok: true });
      }
    }

    // --- Race Room WebSocket ---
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
      if (env.driftline_db) {
        const prof = publicProfile(await ensurePlayer(env.driftline_db, id));
        fwd.headers.set('x-player-name', prof.name);
        fwd.headers.set('x-player-tag', prof.tag);
        fwd.headers.set('x-player-av', JSON.stringify(prof.av));
      }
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
    this.peers = new Map();
    this.next = 1;
    this.timer = null;
  }

  async fetch(request) {
    const url = new URL(request.url);
    const [client, server] = Object.values(new WebSocketPair());
    server.accept();
    if (!this.ref) {
      this.ref = new Referee(net, {
        roadOf: (r) => roads[r] ?? {},
        carOf: (id) => cars[String(id)] ?? {},
        send: (p, b) => this.send(p, b),
        onEnd: (summary) => this.recordLeaderboard(summary),
      });
      this.ref.room.code = request.headers.get('x-room-code');
      this.ref.room.hash = String(url.searchParams.get('hash') ?? '');
      this.ref.room.app = String(url.searchParams.get('app') ?? '');
      this.ref.quick = url.searchParams.get('quick') === '1';
    }
    const peer = this.next++;
    const guest = request.headers.get('x-guest-id');
    const verifiedName = request.headers.get('x-player-name') || '';
    const verifiedTag = request.headers.get('x-player-tag') || '';
    let verifiedAv = null;
    try { const raw = request.headers.get('x-player-av'); if (raw) verifiedAv = JSON.parse(raw); } catch { /* ignore */ }
    this.peers.set(peer, server);
    server.addEventListener('message', (ev) => this.onMessage(peer, guest, verifiedName, verifiedTag, verifiedAv, ev.data));
    const gone = () => { if (this.peers.delete(peer)) { this.ref.peerLost(peer, Date.now()); this.stopIfEmpty(); } };
    server.addEventListener('close', gone);
    server.addEventListener('error', gone);
    if (!this.timer) this.timer = setInterval(() => this.ref.tick(Date.now()), 50);
    return new Response(null, { status: 101, webSocket: client });
  }

  onMessage(peer, guest, verifiedName, verifiedTag, verifiedAv, data) {
    let b = typeof data === 'string' ? new TextEncoder().encode(data) : new Uint8Array(data);
    if (b.length > MAX_BYTES) return;
    if (typeOf(b) === T.HELLO) {
      const d = body(b);
      d.pass = guest;
      if (verifiedName && verifiedName !== 'Driver') d.name = verifiedName;
      if (verifiedTag) d.tag = Number(verifiedTag);
      if (verifiedAv) d.av = verifiedAv;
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

  /** Persists server-verified online finishes to D1 leaderboards (clients can never submit scores). */
  async recordLeaderboard({ room, rows }) {
    if (!this.env?.driftline_db || !Array.isArray(rows)) return;
    const now = Date.now();
    const humans = rows.filter((r) => !r.ai && r.pid && r.pid.length === 16);
    const verifiedFinishers = humans.filter((r) => r.verified && Number(r.time) > 0);
    const route = String(room.route || '').slice(0, 64);
    const tier = String(room.tier || 'F').slice(0, 2);
    const mode = room.mode === 'sprint' ? 'sprint' : 'circuit';
    const laps = mode === 'sprint' ? 1 : Math.min(Math.max(Number(room.laps || 3), 1), 5);
    const ownParts = room.own_parts ? 1 : 0;

    try {
      // 1) Track Records: upsert fastest verified finish per player
      if (route) {
        for (const r of verifiedFinishers) {
          const bestMs = Math.round(Number(r.time));
          await this.env.driftline_db.prepare(
            `INSERT INTO track_records (route, tier, mode, laps, own_parts, player_id, car_id, best_ms, achieved_at)
             VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
             ON CONFLICT(route, tier, mode, laps, own_parts, player_id)
             DO UPDATE SET best_ms = excluded.best_ms, car_id = excluded.car_id, achieved_at = excluded.achieved_at
             WHERE excluded.best_ms < track_records.best_ms`
          ).bind(route, tier, mode, laps, ownParts, r.pid, Number(r.car || 1), bestMs, now).run();
        }
      }
      // 2) Global Online Wins & Rating: requires >= 2 human racers to prevent solo AI farming
      if (humans.length >= 2) {
        const half = Math.ceil(rows.length / 2);
        for (const r of humans) {
          if (!r.verified) continue;
          const isWin = r.place === 1 && Number(r.time) > 0 ? 1 : 0;
          const isPodium = r.place <= 3 && Number(r.time) > 0 ? 1 : 0;
          const delta = isWin ? 25 : (isPodium ? 12 : (r.place <= half ? 4 : -8));
          await this.env.driftline_db.prepare(
            `INSERT INTO online_stats (player_id, wins, podiums, races, rating, updated_at)
             VALUES (?, ?, ?, 1, MAX(500, 1000 + ?), ?)
             ON CONFLICT(player_id)
             DO UPDATE SET
               wins = online_stats.wins + excluded.wins,
               podiums = online_stats.podiums + excluded.podiums,
               races = online_stats.races + 1,
               rating = MAX(500, online_stats.rating + ?),
               updated_at = excluded.updated_at`
          ).bind(r.pid, isWin, isPodium, delta, now, delta).run();
        }
      }
    } catch { /* never disrupt race results delivery */ }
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
