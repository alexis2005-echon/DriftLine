// Free Firebase Cloud Messaging (HTTP v1) sender for Cloudflare Workers using Web Crypto (zero npm dependencies).
// Requires `wrangler secret put FCM_SA_JSON` containing the downloaded Firebase Service Account JSON.
const b64url = (input) => {
  const bytes = typeof input === 'string' ? new TextEncoder().encode(input) : new Uint8Array(input);
  let bin = '';
  for (let i = 0; i < bytes.length; i++) bin += String.fromCharCode(bytes[i]);
  return btoa(bin).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
};

function pemToArrayBuffer(pem) {
  const clean = pem.replace(/-----BEGIN PRIVATE KEY-----/g, '')
    .replace(/-----END PRIVATE KEY-----/g, '')
    .replace(/\s+/g, '');
  const bin = atob(clean);
  const buf = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) buf[i] = bin.charCodeAt(i);
  return buf.buffer;
}

let cachedToken = { token: '', exp: 0 };

async function getAccessToken(sa) {
  const now = Math.floor(Date.now() / 1000);
  if (cachedToken.token && cachedToken.exp - 60 > now) return cachedToken.token;
  const header = b64url(JSON.stringify({ alg: 'RS256', typ: 'JWT' }));
  const claim = b64url(JSON.stringify({
    iss: sa.client_email,
    scope: 'https://www.googleapis.com/auth/firebase.messaging',
    aud: 'https://oauth2.googleapis.com/token',
    iat: now,
    exp: now + 3600,
  }));
  const unsigned = `${header}.${claim}`;
  const key = await crypto.subtle.importKey(
    'pkcs8',
    pemToArrayBuffer(sa.private_key),
    { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' },
    false,
    ['sign']
  );
  const sig = await crypto.subtle.sign('RSASSA-PKCS1-v1_5', key, new TextEncoder().encode(unsigned));
  const jwt = `${unsigned}.${b64url(sig)}`;
  const res = await fetch('https://oauth2.googleapis.com/token', {
    method: 'POST',
    headers: { 'content-type': 'application/x-www-form-urlencoded' },
    body: `grant_type=urn%3Aietf%3Aparams%3Aoauth%3Agrant-type%3Ajwt-bearer&assertion=${encodeURIComponent(jwt)}`,
  });
  if (!res.ok) return '';
  const data = await res.json();
  cachedToken = { token: String(data.access_token || ''), exp: now + Number(data.expires_in || 3500) };
  return cachedToken.token;
}

/** Sends an Android push notification via FCM HTTP v1. Safe no-op if FCM_SA_JSON or token is missing. */
export async function sendFcmPush(env, fcmToken, title, body, data = {}) {
  if (!env?.FCM_SA_JSON || !fcmToken) return false;
  try {
    const sa = JSON.parse(env.FCM_SA_JSON);
    if (!sa.project_id || !sa.client_email || !sa.private_key) return false;
    const accessToken = await getAccessToken(sa);
    if (!accessToken) return false;
    const stringData = {};
    for (const [k, v] of Object.entries(data)) stringData[k] = String(v ?? '');
    const res = await fetch(`https://fcm.googleapis.com/v1/projects/${sa.project_id}/messages:send`, {
      method: 'POST',
      headers: {
        authorization: `Bearer ${accessToken}`,
        'content-type': 'application/json',
      },
      body: JSON.stringify({
        message: {
          token: fcmToken,
          notification: { title: String(title).slice(0, 80), body: String(body).slice(0, 160) },
          data: stringData,
          android: { priority: 'HIGH' },
        },
      }),
    });
    return res.ok;
  } catch {
    return false;
  }
}
