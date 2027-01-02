// Hibernatable WebSocket Durable Object for DriftLine Public Chat (20s slowmode), real-time DMs, and Room Invites.
import net from '../../../data/net.json';
import { isBlocked } from './names.js';
import { sendFcmPush } from './fcm.js';

const PUBLIC_COOLDOWN_MS = 20_000;
const DM_COOLDOWN_MS = 1_500;
const INVITE_COOLDOWN_MS = 5_000;
const MAX_PUB_LEN = 140;
const MAX_DM_LEN = 240;
const HISTORY_MAX = 50;

function sanitizeText(raw, maxLen) {
  return String(raw ?? '')
    .replace(/[\r\n\t\x00-\x1f\x7f]/g, ' ')
    .replace(/\s+/g, ' ')
    .trim()
    .slice(0, maxLen);
}

export function threadIdOf(a, b) {
  return a < b ? `${a}:${b}` : `${b}:${a}`;
}

export class SocialHub {
  constructor(ctx, env) {
    this.ctx = ctx;
    this.env = env;
  }

  async fetch(request) {
    if (request.headers.get('Upgrade') !== 'websocket') {
      return new Response('Expected websocket', { status: 426 });
    }
    const playerId = request.headers.get('x-guest-id') || '';
    const name = request.headers.get('x-player-name') || 'Driver';
    const tag = request.headers.get('x-player-tag') || '0000';
    let av = { type: 'preset', val: 'helmet_green', rev: 0 };
    try { av = JSON.parse(request.headers.get('x-player-av') || '{}'); } catch { /* default */ }
    if (!playerId) return new Response('Unauthorized', { status: 401 });

    const [client, server] = Object.values(new WebSocketPair());
    // Hibernation API: tag each socket with playerId so we can target DMs/invites without waking idle timers
    this.ctx.acceptWebSocket(server, [playerId]);
    server.serializeAttachment({ id: playerId, name, tag, av });

    const history = (await this.ctx.storage.get('pub_history')) || [];
    const lastPub = Number((await this.ctx.storage.get(`pub_at:${playerId}`)) || 0);
    const retryMs = Math.max(0, PUBLIC_COOLDOWN_MS - (Date.now() - lastPub));
    try {
      server.send(JSON.stringify({
        t: 'hello',
        me: { id: playerId, name, tag, av },
        cooldown_ms: PUBLIC_COOLDOWN_MS,
        retry_ms: retryMs,
        history,
      }));
    } catch { /* closing */ }
    return new Response(null, { status: 101, webSocket: client });
  }

  async webSocketMessage(ws, message) {
    const raw = typeof message === 'string' ? message : new TextDecoder().decode(message);
    if (raw.length > 2048) return;
    let d;
    try { d = JSON.parse(raw); } catch { return; }
    if (!d || typeof d !== 'object') return;
    const me = ws.deserializeAttachment();
    if (!me?.id) return;
    const now = Date.now();

    if (d.t === 'pub') {
      await this.handlePublic(ws, me, d, now);
    } else if (d.t === 'dm') {
      await this.handleDm(ws, me, d, now);
    } else if (d.t === 'invite') {
      await this.handleInvite(ws, me, d, now);
    } else if (d.t === 'profile_sync') {
      // Refresh cached attachment from D1 after rename/avatar change
      if (this.env.driftline_db) {
        const row = await this.env.driftline_db.prepare(
          'SELECT display_name, tag, avatar_type, avatar_val, avatar_rev, avatar_banned FROM players WHERE id = ?'
        ).bind(me.id).first();
        if (row) {
          ws.serializeAttachment({
            id: me.id,
            name: row.display_name,
            tag: row.tag,
            av: { type: row.avatar_banned ? 'preset' : row.avatar_type, val: row.avatar_banned ? 'helmet_green' : row.avatar_val, rev: row.avatar_rev },
          });
        }
      }
    }
  }

  async handlePublic(ws, me, d, now) {
    const text = sanitizeText(d.text, MAX_PUB_LEN);
    if (!text) return;
    const lastAt = Number((await this.ctx.storage.get(`pub_at:${me.id}`)) || 0);
    const rem = PUBLIC_COOLDOWN_MS - (now - lastAt);
    if (rem > 0) {
      this.sendJson(ws, { t: 'err', scope: 'pub', code: 'cooldown', retry_ms: rem, text: `Wait ${Math.ceil(rem / 1000)}s before chatting again.` });
      return;
    }
    if (isBlocked(text, net.blocked_words || [])) {
      this.sendJson(ws, { t: 'err', scope: 'pub', code: 'blocked', text: 'Message contains blocked words.' });
      return;
    }
    await this.ctx.storage.put(`pub_at:${me.id}`, now);
    const entry = {
      t: 'pub',
      id: `${now}-${Math.floor(Math.random() * 1e5)}`,
      from: me.id,
      name: me.name,
      tag: me.tag,
      av: me.av,
      text,
      ts: now,
    };
    const history = (await this.ctx.storage.get('pub_history')) || [];
    history.push(entry);
    while (history.length > HISTORY_MAX) history.shift();
    await this.ctx.storage.put('pub_history', history);
    const payload = JSON.stringify(entry);
    for (const sock of this.ctx.getWebSockets()) {
      try { sock.send(payload); } catch { /* closing */ }
    }
  }

  async handleDm(ws, me, d, now) {
    const to = String(d.to || '').trim();
    const text = sanitizeText(d.text, MAX_DM_LEN);
    if (!to || !text || to === me.id) return;
    const lastAt = Number((await this.ctx.storage.get(`dm_at:${me.id}`)) || 0);
    if (now - lastAt < DM_COOLDOWN_MS) {
      this.sendJson(ws, { t: 'err', scope: 'dm', code: 'cooldown', retry_ms: DM_COOLDOWN_MS - (now - lastAt) });
      return;
    }
    if (isBlocked(text, net.blocked_words || [])) {
      this.sendJson(ws, { t: 'err', scope: 'dm', code: 'blocked', text: 'Message contains blocked words.' });
      return;
    }
    await this.ctx.storage.put(`dm_at:${me.id}`, now);

    let msgId = now;
    const threadId = threadIdOf(me.id, to);
    let recipientToken = '';
    if (this.env.driftline_db) {
      const blocked = await this.env.driftline_db.prepare(
        'SELECT 1 FROM blocks WHERE (blocker_id = ? AND blocked_id = ?) OR (blocker_id = ? AND blocked_id = ?) LIMIT 1'
      ).bind(to, me.id, me.id, to).first();
      if (blocked) {
        this.sendJson(ws, { t: 'err', scope: 'dm', code: 'blocked_user', text: 'Cannot send message to this player.' });
        return;
      }
      const recip = await this.env.driftline_db.prepare(
        'SELECT dm_privacy, fcm_token FROM players WHERE id = ?'
      ).bind(to).first();
      if (!recip) {
        this.sendJson(ws, { t: 'err', scope: 'dm', code: 'not_found', text: 'Player not found.' });
        return;
      }
      if (recip.dm_privacy === 'none') {
        this.sendJson(ws, { t: 'err', scope: 'dm', code: 'privacy', text: 'This player has disabled private messages.' });
        return;
      }
      recipientToken = String(recip.fcm_token || '');
      const ins = await this.env.driftline_db.prepare(
        'INSERT INTO direct_messages (thread_id, sender_id, recipient_id, body, created_at, read_at) VALUES (?, ?, ?, ?, ?, 0)'
      ).bind(threadId, me.id, to, text, now).run();
      msgId = ins.meta?.last_row_id ?? now;
      // Keep thread capped at latest 100 messages
      await this.env.driftline_db.prepare(
        'DELETE FROM direct_messages WHERE thread_id = ? AND id NOT IN (SELECT id FROM direct_messages WHERE thread_id = ? ORDER BY id DESC LIMIT 100)'
      ).bind(threadId, threadId).run();
    }

    const packet = {
      t: 'dm',
      id: msgId,
      thread_id: threadId,
      from: me.id,
      to,
      name: me.name,
      tag: me.tag,
      av: me.av,
      text,
      ts: now,
    };
    const payload = JSON.stringify(packet);
    // Echo to all of sender's sockets
    for (const s of this.ctx.getWebSockets(me.id)) {
      try { s.send(payload); } catch { /* closing */ }
    }
    // Deliver live to recipient if connected; otherwise send optional FCM push
    const recipSockets = this.openSockets(to);
    if (recipSockets.length > 0) {
      for (const s of recipSockets) {
        try { s.send(payload); } catch { /* closing */ }
      }
    } else if (recipientToken) {
      await sendFcmPush(this.env, recipientToken, `${me.name}#${me.tag}`, text, {
        kind: 'dm', from: me.id, thread_id: threadId,
      });
    }
  }

  async handleInvite(ws, me, d, now) {
    const to = String(d.to || '').trim();
    const code = String(d.code || '').toUpperCase().replace(/[^A-Z0-9]/g, '').slice(0, 8);
    const tier = String(d.tier || 'F').slice(0, 2);
    const mode = d.mode === 'sprint' ? 'sprint' : 'circuit';
    if (!to || !code || to === me.id) return;
    const lastAt = Number((await this.ctx.storage.get(`inv_at:${me.id}`)) || 0);
    if (now - lastAt < INVITE_COOLDOWN_MS) return;
    await this.ctx.storage.put(`inv_at:${me.id}`, now);

    let recipientToken = '';
    if (this.env.driftline_db) {
      const blocked = await this.env.driftline_db.prepare(
        'SELECT 1 FROM blocks WHERE blocker_id = ? AND blocked_id = ? LIMIT 1'
      ).bind(to, me.id).first();
      if (blocked) return;
      const recip = await this.env.driftline_db.prepare(
        'SELECT fcm_token FROM players WHERE id = ?'
      ).bind(to).first();
      recipientToken = String(recip?.fcm_token || '');
    }

    const packet = {
      t: 'invite',
      from: me.id,
      name: me.name,
      tag: me.tag,
      av: me.av,
      code,
      tier,
      mode,
      ts: now,
    };
    const recipSockets = this.openSockets(to);
    if (recipSockets.length > 0) {
      const payload = JSON.stringify(packet);
      for (const s of recipSockets) {
        try { s.send(payload); } catch { /* closing */ }
      }
    } else if (recipientToken) {
      await sendFcmPush(this.env, recipientToken, `Room Invite • ${me.name}#${me.tag}`, `Join Tier ${tier} ${mode} — Room ${code}`, {
        kind: 'invite', code, tier, mode,
      });
    }
    this.sendJson(ws, { t: 'invite_sent', to, code });
  }

  // A socket that is closing still shows up in getWebSockets; that player needs a push instead.
  openSockets(playerId) {
    return this.ctx.getWebSockets(playerId).filter((s) => s.readyState === 1);
  }

  sendJson(ws, obj) {
    try { ws.send(JSON.stringify(obj)); } catch { /* closing */ }
  }

  webSocketClose(ws) {
    try { ws.close(); } catch { /* already closed */ }
  }
  webSocketError() { /* Hibernation cleans up automatically */ }
}
