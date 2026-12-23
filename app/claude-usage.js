// Odczyt limitow konta Claude (5 godzin i tydzien) dla jednego profilu Claude Desktop.
//
// Wejscie (stdin, jedna linia JSON): { "key": "<klucz AES w hex>", "blob": "<oauth:tokenCacheV2 z config.json, base64>", "mode": "describe"|"fetch" }
// Wyjscie (stdout, JSON): wylacznie liczby i daty. Token NIE jest wypisywany, zapisywany ani logowany;
// zyje tylko w pamieci tego procesu przez czas jednego zapytania.
// Jedyny adres, z ktorym sie laczy: https://api.anthropic.com (nieoficjalny, ale powszechnie uzywany endpoint /api/oauth/usage).
// Tokenu NIE odswieza (odswiezenie z zewnatrz moglo by wylogowac konto w aplikacji).
'use strict';
const crypto = require('crypto');
const https = require('https');

function out(o) { process.stdout.write(JSON.stringify(o)); }

function decrypt(blobB64, keyHex) {
  const buf = Buffer.from(blobB64, 'base64');
  if (buf.slice(0, 3).toString('latin1') !== 'v10') throw new Error('nieznany format zapisu (oczekiwano v10)');
  const nonce = buf.slice(3, 15);
  const tag = buf.slice(buf.length - 16);
  const data = buf.slice(15, buf.length - 16);
  const d = crypto.createDecipheriv('aes-256-gcm', Buffer.from(keyHex, 'hex'), nonce);
  d.setAuthTag(tag);
  return Buffer.concat([d.update(data), d.final()]).toString('utf8');
}

// Opis struktury bez wartosci: nazwy kluczy, typy, dlugosci.
function shape(v, depth) {
  if (v === null) return 'null';
  if (typeof v === 'string') return 'string(' + v.length + ')';
  if (typeof v === 'number') return 'number';
  if (typeof v === 'boolean') return 'bool';
  if (Array.isArray(v)) return 'array(' + v.length + ')';
  if (typeof v === 'object') {
    if (depth > 3) return 'object';
    const o = {};
    for (const k of Object.keys(v)) o[k] = shape(v[k], depth + 1);
    return o;
  }
  return typeof v;
}

// Wybiera najlepszy token: z zakresem user:profile (+inference), najdluzej wazny. Wartosci nie sa wypisywane.
function findToken(v) {
  let best = null;
  for (const [k, e] of Object.entries(v || {})) {
    if (!e || typeof e.token !== 'string') continue;
    const exp = typeof e.expiresAt === 'number' ? e.expiresAt : (Date.parse(e.expiresAt) || 0);
    const score = (k.includes('user:profile') ? 2 : 0) + (k.includes('user:inference') ? 1 : 0) + (exp > Date.now() ? 8 : 0);
    if (!best || score > best.score || (score === best.score && exp > best.expiresAt)) {
      const ids = /^acct:([0-9a-f-]{36})\|[^:]*:([0-9a-f-]{36}):/.exec(k) || [];
      best = { score, accountId: ids[1], orgId: ids[2], token: e.token, expiresAt: exp, subscriptionType: e.subscriptionType, rateLimitTier: e.rateLimitTier };
    }
  }
  return best;
}

function get(token, path) {
  return new Promise((resolve, reject) => {
    const req = https.request({
      hostname: 'api.anthropic.com', path: path || '/api/oauth/usage', method: 'GET', timeout: 15000,
      headers: {
        'Authorization': 'Bearer ' + token,
        'anthropic-beta': 'oauth-2025-04-20',
        'Accept': 'application/json',
        'User-Agent': 'claude-konta-usage/1.0'
      }
    }, res => {
      let body = '';
      res.on('data', c => { body += c; if (body.length > 200000) req.destroy(); });
      res.on('end', () => resolve({ status: res.statusCode, retryAfter: res.headers['retry-after'] || null, body }));
    });
    req.on('timeout', () => req.destroy(new Error('timeout')));
    req.on('error', reject);
    req.end();
  });
}

function win(w) {
  if (!w || typeof w !== 'object') return null;
  const u = typeof w.utilization === 'number' ? w.utilization : null;
  const ms = w.resets_at ? Date.parse(w.resets_at) : null;
  return { percent: u, resetsAtMs: (typeof ms === 'number' && !isNaN(ms)) ? ms : null };
}

let input = '';
process.stdin.on('data', c => input += c);
process.stdin.on('end', async () => {
  try {
    const req = JSON.parse(input.replace(/^﻿/, ''));
    const plain = decrypt(req.blob, req.key);
    let parsed;
    try { parsed = JSON.parse(plain); } catch (e) { parsed = null; }
    if (req.mode === 'describe') {
      const f = parsed ? findToken(parsed) : null;
      out({ ok: true, structure: parsed ? shape(parsed, 0) : 'nie-JSON(' + plain.length + ')',
            tokenFound: !!f, expiresAt: f ? f.expiresAt : null, scopes: f ? f.scopes : null });
      return;
    }
    const f = parsed ? findToken(parsed) : null;
    if (!f) { out({ ok: false, error: 'no-token' }); return; }
    if (f.expiresAt) {
      const t = typeof f.expiresAt === 'number' ? f.expiresAt : Date.parse(f.expiresAt);
      if (t && t < Date.now()) { out({ ok: false, error: 'token-expired', expiredAt: new Date(t).toISOString() }); return; }
    }
    const r = await get(f.token);
    if (r.status === 401 || r.status === 403) { out({ ok: false, error: 'unauthorized', status: r.status }); return; }
    if (r.status === 429) { out({ ok: false, error: 'rate-limited', retryAfter: r.retryAfter }); return; }
    if (r.status !== 200) { out({ ok: false, error: 'http-' + r.status }); return; }
    const j = JSON.parse(r.body);
    // Profil konta: e-mail i nazwa planu (pokazywane w oknie, zeby bylo widac, ktore konto jest w ktorym profilu).
    let who = {};
    try {
      const pr = await get(f.token, '/api/oauth/profile');
      if (pr.status === 200) {
        const p = JSON.parse(pr.body);
        who = { email: p.account && p.account.email, name: p.account && (p.account.display_name || p.account.full_name),
                org: p.organization && p.organization.name, seatTier: p.organization && p.organization.seat_tier };
      }
    } catch (e) { /* limity wazniejsze niz profil */ }
    out({ ok: true, ...who, accountId: f.accountId, orgId: f.orgId, plan: f.subscriptionType, tier: f.rateLimitTier, fiveHour: win(j.five_hour), sevenDay: win(j.seven_day),
          sevenDayOpus: win(j.seven_day_opus), sevenDaySonnet: win(j.seven_day_sonnet), fetchedAt: new Date().toISOString() });
  } catch (e) {
    out({ ok: false, error: String(e && e.message ? e.message : e).slice(0, 200) });
  }
});
