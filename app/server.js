// Panel WWW Cambio (PWA na iPhone'a). Tylko do podgladu.
//   node server.js lan    -> strona w tej samej sieci Wi-Fi, bez serwera; wejscie z kodem (data/web-code.txt)
//   node server.js serve  -> panel + powiadomienia push na serwerze (Docker, opis w docker/README.md)
//   node server.js agent  -> na komputerze z Claude: wysyla dane do panelu na serwerze, gdy sie zmienia
//   node server.js notify <plik> -> prosi serwer o powiadomienie na telefon, wypisuje { ok, sent, total, message }
//   node server.js check  -> sprawdza polaczenie z serwerem i wysyla dane raz, wypisuje { ok, url, message }
// Do panelu trafiaja limity, zuzycie, e-maile kont i tytuly czatow. Tokeny logowania nigdy.
'use strict';
const fs = require('fs');
const path = require('path');
const http = require('http');
const crypto = require('crypto');

const PORT = Number(process.env.KONTA_PORT) || 8377;
const env = n => process.env['CAMBIO_' + n] || process.env['ORBIT_' + n]; // ORBIT_ = dawna nazwa
const HOST = (env('HOST') || '').toLowerCase(), OWNER = (env('OWNER') || '').toLowerCase();
const KEY = env('KEY') || ''; // klucz do wysylania danych
let CODE = env('CODE') || ''; // kod do ogladania, gdy nie ma Tailscale
let LAN = false;
const DATA = process.env.KONTA_DATA || path.join(__dirname, 'data');
const WEB = path.join(__dirname, 'web');
const read = (f, d) => { try { return JSON.parse(fs.readFileSync(f, 'utf8').replace(/^\uFEFF/, '')); } catch (e) { return d; } };
const save = (f, v) => { fs.writeFileSync(f + '.tmp', JSON.stringify(v)); fs.renameSync(f + '.tmp', f); };

// ------------------------------------------------------------------ Web Push (RFC 8291 + VAPID), bez bibliotek
const b64 = b => Buffer.from(b).toString('base64url');
const hkdf = (salt, ikm, info, n) => Buffer.from(crypto.hkdfSync('sha256', ikm, salt, info, n));
function vapid() {
  const f = path.join(DATA, 'web-keys.json');
  let k = read(f, null);
  if (!k) {
    const { publicKey, privateKey } = crypto.generateKeyPairSync('ec', { namedCurve: 'P-256' });
    const p = publicKey.export({ format: 'jwk' });
    k = { pub: b64(Buffer.concat([Buffer.from([4]), Buffer.from(p.x, 'base64url'), Buffer.from(p.y, 'base64url')])), jwk: privateKey.export({ format: 'jwk' }) };
    save(f, k);
  }
  return k;
}
function encrypt(sub, text) {
  const ua = Buffer.from(sub.keys.p256dh, 'base64url'), auth = Buffer.from(sub.keys.auth, 'base64url');
  const me = crypto.createECDH('prime256v1'); me.generateKeys();
  const ikm = hkdf(auth, me.computeSecret(ua), Buffer.concat([Buffer.from('WebPush: info\0'), ua, me.getPublicKey()]), 32);
  const salt = crypto.randomBytes(16);
  const c = crypto.createCipheriv('aes-128-gcm', hkdf(salt, ikm, 'Content-Encoding: aes128gcm\0', 16), hkdf(salt, ikm, 'Content-Encoding: nonce\0', 12));
  const body = Buffer.concat([c.update(Buffer.concat([Buffer.from(text), Buffer.from([2])])), c.final(), c.getAuthTag()]);
  const head = Buffer.alloc(5); head.writeUInt32BE(4096); head[4] = 65;
  return Buffer.concat([salt, head, me.getPublicKey(), body]);
}
// Tylko prawdziwe serwery powiadomien przegladarek.
const pushHost = u => { try { const x = new URL(u); return x.protocol === 'https:' && !x.port && /(^|\.)(push\.apple\.com|fcm\.googleapis\.com|push\.services\.mozilla\.com|notify\.windows\.com)$/.test(x.hostname); } catch (e) { return false; } };
async function push(sub, msg) {
  const k = vapid();
  const jwt = [{ typ: 'JWT', alg: 'ES256' }, { aud: new URL(sub.endpoint).origin, exp: Math.floor(Date.now() / 1000) + 43200, sub: 'mailto:noreply@example.com' }].map(x => b64(JSON.stringify(x))).join('.');
  const sig = crypto.sign('sha256', Buffer.from(jwt), { key: crypto.createPrivateKey({ key: k.jwk, format: 'jwk' }), dsaEncoding: 'ieee-p1363' });
  const r = await fetch(sub.endpoint, { method: 'POST', body: encrypt(sub, JSON.stringify(msg)), headers: { TTL: '7200', Urgency: 'high', 'Content-Encoding': 'aes128gcm', 'Content-Type': 'application/octet-stream', Authorization: `vapid t=${jwt}.${b64(sig)}, k=${k.pub}` } });
  return r.status;
}
const SUBS = path.join(DATA, 'web-subs.json');
async function pushAll(msg) {
  const subs = read(SUBS, []), dead = [];
  let sent = 0;
  for (const s of subs) {
    try { const st = await push(s, msg); if (st === 404 || st === 410) dead.push(s.endpoint); else if (st < 300) sent++; } catch (e) { }
  }
  if (dead.length) save(SUBS, read(SUBS, []).filter(s => !dead.includes(s.endpoint)));
  return { sent, total: subs.length };
}

// ------------------------------------------------------------------ Dane i ostrzezenia
const windowOf = w => (w && typeof w.percent === 'number') ? { percent: w.resetsAtMs && w.resetsAtMs <= Date.now() ? 0 : w.percent, resetsAtMs: w.resetsAtMs || null } : null;
// Panel: dane przyslane z komputera, z przeliczonymi oknami limitow.
function panel() {
  const d = read(path.join(DATA, 'panel.json'), null); if (!d) return { accounts: [], agents: [], threshold: 90, table: [], top: {}, running: 0, now: Date.now() };
  for (const a of [...d.accounts, ...d.agents]) { a.five = windowOf(a.five); a.seven = windowOf(a.seven); }
  return d;
}
// Ustawienia, ktore widac w panelu. Bez adresow i kluczy.
const SHOWN = ['theme', 'accent', 'lang', 'autoFolder', 'hotAcc', 'hotFind', 'island', 'isleMode', 'isleChats', 'isleOff', 'clip', 'agents', 'watch', 'threshold', 'pick', 'order', 'sumSkip', 'noteReset', 'noteDone', 'notePhone', 'awake', 'webMode', 'weekBackup', 'lastBackup', 'backSend', 'weekReport', 'autoUpdate'];
const planName = s => ({ team: /premium|tier_1/.test(s.seatTier || '') ? 'Team Premium' : 'Team Standard', max: /20x/.test(s.tier || '') ? 'Max 20x' : 'Max 5x', pro: 'Pro', enterprise: 'Enterprise' }[s.plan] || '');
// Zdjecie konta idzie osobno od danych, pod skrotem swojej tresci.
function photo(id, all) {
  try { const b = fs.readFileSync(path.join(DATA, 'avatars', String(id).replace(/[^\p{L}\p{N} _-]/gu, '_') + '.png')); if (b.length > 1e6) return null; const h = crypto.createHash('sha256').update(b).digest('hex').slice(0, 16); all[h] = b.toString('base64'); return h; } catch (e) { return null; }
}
// Lista czatow jak w aplikacji: ze zmianami, folderami i przypomnieniami. Bez tresci rozmow i sciezek.
function chats() {
  const tags = read(path.join(DATA, 'etykiety.json'), {}), own = tags.chats || {}, rem = read(path.join(DATA, 'przypomnienia.json'), {}) || {};
  const edits = new Map([].concat(read(path.join(DATA, 'pending-edits.json'), [])).flat().filter(e => e && e.id).map(e => [e.id, e]));
  const list = [].concat(read(path.join(DATA, 'chats-cache.json'), [])).map(c => {
    const e = edits.get(c.id) || {}, t = own[c.id] || {}, v = k => e[k] !== undefined && e[k] !== null ? e[k] : c[k], r = rem[c.id];
    return { id: c.id, title: v('title'), folder: c.folder, last: c.last, tokens: c.tokens, pinned: !!v('pinned') || undefined, pin: c.pin, archived: !!v('archived') || undefined, disk: !!c.disk || undefined, f: t.f || undefined, c: [].concat(t.c || []).length ? [].concat(t.c) : undefined, rem: r && r.at ? r.at : undefined };
  });
  list.sort((a, b) => !!b.pinned - !!a.pinned || (a.pinned ? (a.pin ?? 999) - (b.pin ?? 999) : 0) || b.last - a.last);
  return { chats: list, folders: [].concat(tags.folders || []).filter(Boolean).map(f => ({ id: f.id, name: f.name, color: f.color })) };
}
// Czaty, ktore teraz pracuja: od kiedy, ilu agentow i rodzaj zajecia. Tresci rozmow ani nazw plikow tu nie ma.
const PROJECTS = path.join(process.env.CLAUDE_CONFIG_DIR || path.join(require('os').homedir(), '.claude'), 'projects'), LIVE = path.join(DATA, 'live.json'), talks = new Map();
const DOES = [[/^(AskUserQuestion|ExitPlanMode)$/, 'Czeka na Ciebie'], [/^(Bash|PowerShell|Monitor)$/, 'Uruchamia polecenia'], [/^(Edit|Write|NotebookEdit|MultiEdit)$/, 'Zmienia pliki'], [/^(Read|Glob|Grep|LS)$/, 'Czyta pliki'], [/^Web/, 'Szuka w internecie'], [/^(Agent|Task|Workflow)$/, 'Zleca pracę agentom'], [/browser|chrome/i, 'Używa przeglądarki']];
function talk(cli) {
  if (!/^[0-9a-f-]{36}$/.test(cli || '')) return null;
  const f = talks.get(cli); if (f && fs.existsSync(f)) return f;
  try { for (const d of fs.readdirSync(PROJECTS)) { const p = path.join(PROJECTS, d, cli + '.jsonl'); if (fs.existsSync(p)) { talks.set(cli, p); return p; } } } catch (e) { }
  return null;
}
function doing(file) {
  let fd; try {
    fd = fs.openSync(file, 'r'); const z = fs.fstatSync(fd).size, n = Math.min(z, 262144), b = Buffer.alloc(n); fs.readSync(fd, b, 0, n, z - n);
    const l = b.toString('utf8').split('\n');
    for (let i = l.length - 1; i >= 0; i--) {
      let j; try { j = JSON.parse(l[i]); } catch (e) { continue; }
      if (!j || j.isSidechain || !j.message || (j.type !== 'assistant' && j.type !== 'user')) continue;
      if (j.type === 'user') return 'Myśli';
      const c = [].concat(j.message.content || []), t = c.filter(x => x && x.type === 'tool_use').pop();
      if (t) return (DOES.find(x => x[0].test(t.name)) || [0, 'Używa narzędzi'])[1];
      return c.some(x => x && x.type === 'text') ? 'Pisze odpowiedź' : 'Myśli';
    }
  } catch (e) { } finally { if (fd !== undefined) fs.closeSync(fd); }
  return 'Pracuje';
}
function helpers(file) {
  let n = 0;
  const walk = (d, deep) => {
    let l; try { l = fs.readdirSync(d, { withFileTypes: true }); } catch (e) { return; }
    for (const x of l) {
      const p = path.join(d, x.name);
      if (x.isDirectory()) { if (deep < 3) walk(p, deep + 1); } else if (x.name.endsWith('.jsonl')) { try { if (Date.now() - fs.statSync(p).mtimeMs < 60000) n++; } catch (e) { } }
    }
  };
  walk(path.join(file.slice(0, -6), 'subagents'), 0); return n;
}
function live() {
  const d = read(LIVE, null); if (!d || !Array.isArray(d.chats) || !(Date.now() - d.at < 150000)) return [];
  if (HOST || !d.chats.length) return d.chats;
  const names = new Map(chats().chats.map(c => [c.id, c.title]));
  return d.chats.map(c => { const f = talk(c.cli); return { id: c.id, title: c.name || names.get(c.id) || '', since: c.since, act: f ? doing(f) : 'Pracuje', agents: f ? helpers(f) : 0, url: chatUrl(c.url) ? c.url : undefined }; });
}
// Zegary komputera i serwera moga sie roznic, dlatego poczatek pracy przesuwa sie o te roznice.
function takeLive(j) {
  if (!j || !Array.isArray(j.chats) || typeof j.now !== 'number') return false;
  const s = (v, n) => String(v || '').slice(0, n), gap = Date.now() - j.now;
  save(LIVE, { at: Date.now(), chats: j.chats.slice(0, 50).map(c => ({ id: s(c.id, 80), title: s(c.title, 200), since: (Number(c.since) || j.now) + gap, act: s(c.act, 40), agents: Math.min(99, Math.max(0, Number(c.agents) | 0)), url: chatUrl(c.url) ? c.url : undefined })) }); return true;
}
function data() {
  const state = read(path.join(DATA, 'state.json'), {}), st = read(path.join(DATA, 'stats.json'), {}), cfg = read(path.join(DATA, 'settings.json'), {});
  const on = [].concat(cfg.agents || ['codex', 'opencode', 'antigravity']), photos = {};
  const open = read(path.join(DATA, 'otwarte.json'), null); // null: jeszcze nie wiadomo
  const accounts = (l => Array.isArray(l) ? l : l.accounts || [])(read(path.join(__dirname, 'accounts.json'), [])).map(a => {
    const id = a.Id || a.id, s = state[id] || {};
    return { id, label: a.Label || a.label || id, email: s.email || null, plan: s.plan || null, five: windowOf(s.five), seven: windowOf(s.seven), at: s.at || null, planName: planName(s), open: open ? [].concat(open).includes(id) : null, photo: photo(id, photos) };
  });
  const c = chats(), names = new Map(c.chats.map(x => [x.id, x.title]));
  const top = Object.fromEntries(Object.entries(st.top || {}).map(([k, l]) => [k, (l || []).map(x => ({ title: names.get(x.local) || x.title, t: x.t, c: x.c, n: x.n, h: x.h }))]));
  const share = (st.share || []).map(x => ({ title: names.get(x.local) || x.title, u: x.u }));
  const agents = (st.agents || []).filter(a => a.signedIn && on.includes(a.id)).map(a => ({ id: a.id, name: a.name, found: a.found, plan: a.plan, tokens: a.tokens, five: windowOf(a.five), seven: windowOf(a.seven) }));
  const who = cfg.name || Object.values(state).map(x => x && x.name).find(Boolean);
  return { lang: cfg.lang || 'pl', name: who ? String(who).trim().split(/\s+/)[0].slice(0, 24) : '', accounts, agents, threshold: cfg.threshold || 90, table: (st.table || []).filter(r => r.a === 'claude' || on.includes(r.a)), top, share, since: st.since || null, ...c, photos, set: Object.fromEntries(SHOWN.filter(k => k in cfg).map(k => [k, cfg[k]])), version: read(path.join(__dirname, 'wersja.json'), {}).version || '', running: (st.sessions || []).filter(s => s.running).length, tokPerSec: st.tokPerSec || 0, now: Date.now() };
}
const LANG = read(path.join(__dirname, 'web', 'lang.json'), { exact: [], patterns: [] });
function tr(t, lang) {
  const c = ['pl', 'en', 'ru', 'zh'].indexOf(lang); if (c < 1 || !t) return t;
  const e = LANG.exact.find(x => x[0] === t); if (e) return e[c];
  for (const p of LANG.patterns) { const m = t.match(new RegExp(p[0])); if (m) return p[c].replace(/\$(\d)/g, (_, i) => tr(m[i], lang)); }
  return t;
}
// Skrot danych dla widgetu na telefonie. Uzywane konto jest pierwsze. Bez e-maili, zdjec i listy czatow.
const LOOK = path.join(DATA, 'widget.json'), PHOTO = path.join(DATA, 'widget.jpg'), HEX = /^#[0-9a-f]{6}$/i;
function look(s = {}) {
  const l = read(LOOK, {}) || {}; let photo; try { photo = crypto.createHash('sha256').update(fs.readFileSync(PHOTO)).digest('hex').slice(0, 16); } catch (e) { }
  return { bg: ['dark', 'light', 'color', 'photo'].includes(l.bg) && (l.bg !== 'photo' || photo) ? l.bg : { light: 'light', auto: 'auto' }[s.theme] || 'dark', color: HEX.test(l.color) ? l.color : '#24405c', bar: HEX.test(l.bar) ? l.bar : HEX.test(s.accent) ? s.accent : '#D97757', own: HEX.test(l.bar) || undefined, dim: [.25, .45, .65].includes(l.dim) ? l.dim : .45, photo };
}
function setLook(j) {
  if (!j || typeof j !== 'object') return false; const l = read(LOOK, {}) || {};
  if (j.photo !== undefined) { const b = Buffer.from(String(j.photo), 'base64'); if (b.length < 100 || b[0] !== 0xff || b[1] !== 0xd8 || b[2] !== 0xff) return false; fs.writeFileSync(PHOTO + '.tmp', b); fs.renameSync(PHOTO + '.tmp', PHOTO); l.bg = 'photo'; }
  if (['dark', 'light', 'color', 'photo'].includes(j.bg)) l.bg = j.bg; if (HEX.test(j.color)) l.color = j.color; if (j.bar === '' || HEX.test(j.bar)) l.bar = j.bar; if ([.25, .45, .65].includes(j.dim)) l.dim = j.dim;
  save(LOOK, l); return true;
}
function widget(d, work) {
  const L = t => tr(t, d.lang), w = x => x ? { p: Math.round(x.percent), r: x.resetsAtMs || null } : null, a = d.accounts.filter(x => x.email), on = a.find(x => x.open), days = {};
  for (const r of d.table) if (r.d) days[r.d] = (days[r.d] || 0) + (r.t || 0);
  const item = x => ({ n: x.label || x.name, on: x === on, f: w(x.five), s: w(x.seven) });
  return {
    now: Date.now(), at: d.now, lang: d.lang || 'pl', look: look(d.set),
    accounts: (on ? [on, ...a.filter(x => x !== on)] : a).map(item), agents: d.agents.filter(x => x.five || x.seven).map(item),
    work: work.map(c => ({ n: c.title || L('Nowy czat'), a: L(c.act), w: c.act === 'Czeka na Ciebie', s: c.since })),
    days: Object.fromEntries(Object.entries(days).sort().slice(-8)),
    t: { five: L('5 godzin'), week: L('Tydzień'), accounts: L('Konta'), work: L('Teraz pracują'), idle: L('Żaden czat teraz nie pracuje'), today: L('Dzisiaj'), days7: L('7 dni'), reset: L('odnowiony'), until: L('do'), since: L('od'), state: L('Stan z'), k: L('tys.'), m: L('mln'), b: L('mld') },
  };
}
// Gotowy kod do wklejenia w Scriptable, z adresem tego panelu. Klucz otwiera tylko dane widgetu.
const widgetPreview = code => fs.readFileSync(path.join(WEB, 'widget-preview.js'), 'utf8').replace('/*KOD*/', () => code);
function widgetCode(host, lang) {
  const L = t => tr(t, lang), put = { __URL__: (LAN || !HOST ? 'http://' : 'https://') + host, __KEY__: byCode() ? widgetKey() : '', __TEXT__: { offline: L(!LAN && /\.ts\.net(:|$)/.test(host) ? 'Brak połączenia z panelem. Włącz Tailscale.' : 'Brak połączenia z panelem.'), empty: L('Panel czeka na dane z komputera'), pick: L('Wybierz rozmiar do podglądu'), sizes: [L('Mały'), L('Średni'), L('Duży')], close: L('Zamknij') } };
  return fs.readFileSync(path.join(WEB, 'widget.js'), 'utf8').replace(/__(URL|KEY|TEXT)__/g, k => JSON.stringify(put[k]));
}
function alerts(d, sent) {
  const out = [], seen = new Set();
  const items = [...d.accounts.map(a => ({ key: a.email || a.id, name: a.label, five: a.five, seven: a.seven })), ...d.agents.map(a => ({ key: a.id, name: a.name, five: a.five, seven: a.seven }))];
  for (const i of items) {
    if (seen.has(i.key)) continue; seen.add(i.key);
    for (const [w, label] of [['five', 'limitu 5 godzin'], ['seven', 'limitu tygodniowego']]) {
      const x = i[w]; if (!x) continue;
      const level = x.percent >= d.threshold ? 2 : x.percent >= 65 ? 1 : 0;
      const id = [i.key, w, Math.round((x.resetsAtMs || 0) / 3600000)].join('|');
      if (level <= (sent[id] || 0)) continue;
      sent[id] = level;
      const h = x.resetsAtMs ? Math.max(1, Math.round((x.resetsAtMs - Date.now()) / 60000)) : 0;
      const left = !h ? '' : h >= 2880 ? ` Odnowi się za ${Math.round(h / 1440)} dni.` : h >= 90 ? ` Odnowi się za ${Math.round(h / 60)} godz.` : ` Odnowi się za ${h} min.`;
      out.push({ title: level === 2 ? `${i.name}: limit się kończy` : `${i.name}: ${Math.round(x.percent)}% limitu`, body: `Wykorzystane ${Math.round(x.percent)}% ${label}.${left}`, tag: i.key + w });
      const o = out[out.length - 1]; o.title = tr(o.title, d.lang); o.body = tr(o.body, d.lang);
    }
  }
  return out;
}
async function watch() {
  const f = path.join(DATA, 'web-sent.json'), sent = read(f, {});
  const list = alerts(panel(), sent);
  if (!list.length || !read(SUBS, []).length) return;
  save(f, Object.fromEntries(Object.entries(sent).slice(-200)));
  for (const m of list) await pushAll(m);
}

// ------------------------------------------------------------------ HTTP
const TYPES = { '.json': 'application/json', '.html': 'text/html; charset=utf-8', '.js': 'text/javascript; charset=utf-8', '.png': 'image/png', '.webmanifest': 'application/manifest+json' };
const FILES = { '/lang.json': 'lang.json', '/': 'index.html', '/sw.js': 'sw.js', '/manifest.webmanifest': 'manifest.webmanifest', '/icon-180.png': 'icon-180.png', '/icon-512.png': 'icon-512.png' };
const same = (a, b) => { const h = x => crypto.createHash('sha256').update(String(x)).digest(); return crypto.timingSafeEqual(h(a), h(b)); };
const ticket = () => crypto.createHmac('sha256', CODE).update('cambio-panel').digest('base64url');
const widgetKey = () => crypto.createHmac('sha256', CODE).update('cambio-widget').digest('base64url');
const byCode = () => LAN || (HOST && !OWNER);
function allowed(req) {
  const host = String(req.headers.host || '').toLowerCase();
  if (byCode()) return !!CODE && (LAN || host === HOST) && same((/(?:^|; )cambio=([\w-]+)/.exec(req.headers.cookie || '') || [])[1] || '', ticket());
  if (!HOST) return host === `127.0.0.1:${PORT}` || host === `localhost:${PORT}`; // podglad na wlasnym komputerze
  return !!OWNER && host === HOST && String(req.headers['tailscale-user-login'] || '').toLowerCase() === OWNER;
}
const mayUpload = req => HOST && (KEY ? same(String(req.headers.authorization || ''), 'Bearer ' + KEY) : !!OWNER && allowed(req));
let fails = [], asked = [];
const chatUrl = u => /^https:\/\/claude\.ai\/code\/session_\w+$/.test(String(u || ''));
function serve() {
  const srv = http.createServer(async (req, res) => {
    const send = (code, body, type) => { res.writeHead(code, { 'Content-Type': type || 'application/json', 'Cache-Control': 'no-store', 'X-Content-Type-Options': 'nosniff', 'Referrer-Policy': 'no-referrer', 'Content-Security-Policy': "default-src 'self'; style-src 'self' 'unsafe-inline'; script-src 'self' 'unsafe-inline'; img-src 'self' data:; frame-ancestors 'none'" }); res.end(body); };
    try {
      const url = req.url.split('?')[0];
      if (url === '/api/ingest' && req.method === 'POST') {
        if (!mayUpload(req)) return send(403, '{}');
        if (req.headers['x-cambio'] !== '1' || req.headers.origin) return send(405, '{}');
        let b = ''; for await (const c of req) { b += c; if (b.length > 4e6) return send(413, '{}'); }
        const d = JSON.parse(b); if (!Array.isArray(d.accounts) || !Array.isArray(d.agents) || !Array.isArray(d.table)) return send(400, '{}');
        save(path.join(DATA, 'panel.json'), d); return send(200, '{"ok":true}');
      }
      if (url === '/api/live' && req.method === 'POST') {
        if (!mayUpload(req)) return send(403, '{}');
        if (req.headers['x-cambio'] !== '1' || req.headers.origin) return send(405, '{}');
        let b = ''; for await (const c of req) { b += c; if (b.length > 65536) return send(413, '{}'); }
        return takeLive(JSON.parse(b)) ? send(200, '{"ok":true}') : send(400, '{}');
      }
      if (url === '/api/notify' && req.method === 'POST') {
        // Komputer prosi o powiadomienie na telefon: Claude skonczyl albo czeka.
        if (!mayUpload(req)) return send(403, '{}');
        if (req.headers['x-cambio'] !== '1' || req.headers.origin) return send(405, '{}');
        let b = ''; for await (const c of req) { b += c; if (b.length > 4000) return send(413, '{}'); }
        const m = JSON.parse(b), s = (v, n) => String(v || '').slice(0, n); if (!m.title) return send(400, '{}');
        asked = asked.filter(t => Date.now() - t < 60000); if (asked.length >= 10) return send(429, '{}'); asked.push(Date.now());
        return send(200, JSON.stringify({ ok: true, ...await pushAll({ title: s(m.title, 80), body: s(m.body, 200), tag: s(m.tag, 80), url: chatUrl(m.url) ? m.url : undefined }) }));
      }
      if (byCode() && url === '/api/login' && req.method === 'POST') {
        fails = fails.filter(t => Date.now() - t < 600000); if (fails.length >= 10) return send(429, '{}');
        if (!req.headers.origin || new URL(req.headers.origin).host !== req.headers.host) return send(405, '{}');
        let b = ''; for await (const c of req) { b += c; if (b.length > 500) return send(413, '{}'); }
        if (!CODE || !same(String(JSON.parse(b).code || '').trim().toLowerCase(), CODE.toLowerCase())) { fails.push(Date.now()); return send(403, '{}'); }
        res.setHeader('Set-Cookie', `cambio=${ticket()}; HttpOnly; SameSite=Strict; Path=/; Max-Age=2592000${LAN ? '' : '; Secure'}`); return send(200, '{"ok":true}');
      }
      if ((url === '/api/widget' || url === '/api/widget-photo') && req.method === 'GET') {
        const key = byCode() && CODE && (LAN || String(req.headers.host || '').toLowerCase() === HOST) && same(req.headers['x-cambio-widget'] || '', widgetKey());
        if ((key || allowed(req)) && url === '/api/widget-photo') { let b; try { b = fs.readFileSync(PHOTO); } catch (e) { return send(404, '{}'); } return send(200, b, 'image/jpeg'); }
        return key || allowed(req) ? send(200, JSON.stringify(widget(HOST ? panel() : data(), live()))) : send(byCode() ? 401 : 403, '{}');
      }
      if (!allowed(req)) {
        if (byCode() && req.method === 'GET' && FILES[url]) return send(200, fs.readFileSync(path.join(WEB, FILES[url])), TYPES[path.extname(FILES[url])]);
        return send(byCode() ? 401 : 403, '{"error":"brak dostepu"}');
      }
      if (req.method === 'GET') {
        if (url === '/api/data') { const d = HOST ? panel() : data(); delete d.photos; if (LAN) d.server = panelUrl() || ''; return send(200, JSON.stringify(d)); }
        if (url === '/api/live') return send(200, JSON.stringify({ now: Date.now(), chats: live() }));
        const ph = /^\/api\/photo\/([0-9a-f]{16})$/.exec(url);
        if (ph) { const b = ((HOST ? panel() : data()).photos || {})[ph[1]]; return b ? send(200, Buffer.from(b, 'base64'), 'image/png') : send(404, '{}'); }
        if (url === '/api/widget.js' || url === '/api/widget-preview.js') { const c = widgetCode(req.headers.host, (HOST ? panel() : data()).lang); return url === '/api/widget.js' ? send(200, c, 'text/plain; charset=utf-8') : send(200, widgetPreview(c), TYPES['.js']); }
        if (url === '/api/key') return send(200, JSON.stringify({ key: vapid().pub }));
        if (FILES[url]) return send(200, fs.readFileSync(path.join(WEB, FILES[url])), TYPES[path.extname(FILES[url])]);
        return send(404, '{}');
      }
      const origin = req.headers.origin ? new URL(req.headers.origin).host : '';
      if (req.method !== 'POST' || origin !== req.headers.host || !/^application\/json/.test(req.headers['content-type'] || '')) return send(405, '{}');
      let body = ''; const most = url === '/api/widget-look' ? 1.5e6 : 8192; for await (const c of req) { body += c; if (body.length > most) return send(413, '{}'); }
      const j = JSON.parse(body || '{}');
      if (url === '/api/widget-look') return setLook(j) ? send(200, JSON.stringify(look((HOST ? panel() : data()).set))) : send(400, '{}');
      if (url === '/api/subscribe') {
        if (!pushHost(j.endpoint) || !j.keys || Buffer.from(String(j.keys.p256dh), 'base64url').length !== 65 || Buffer.from(String(j.keys.auth), 'base64url').length !== 16) return send(400, '{}');
        const subs = read(SUBS, []).filter(s => s.endpoint !== j.endpoint).slice(-9);
        save(SUBS, [...subs, { endpoint: j.endpoint, keys: { p256dh: j.keys.p256dh, auth: j.keys.auth } }]);
        if (j.quiet) return send(200, '{"ok":true}');
        return send(200, JSON.stringify({ ok: true, status: await push(j, { title: 'Powiadomienia działają', body: 'Dam znać, gdy limit zacznie się kończyć.', tag: 'test' }) }));
      }
      if (url === '/api/unsubscribe') { save(SUBS, read(SUBS, []).filter(s => s.endpoint !== j.endpoint)); return send(200, '{"ok":true}'); }
      send(404, '{}');
    } catch (e) { send(500, '{}'); }
  });
  // Zajety port: w tej sieci probuje kolejnych dziesieciu, a na koncu dowolnego wolnego.
  let port = PORT; const bind = () => srv.listen(port, HOST || LAN ? '0.0.0.0' : '127.0.0.1');
  srv.on('error', e => {
    if (LAN && port && (e.code === 'EADDRINUSE' || e.code === 'EACCES')) { port = port < PORT + 10 ? port + 1 : 0; return bind(); }
    if (LAN) lanInfo({ error: 'Nie udało się uruchomić strony.' }); process.exit(1);
  });
  if (LAN) srv.on('listening', () => { const ip = lanIp(); if (!ip) return lanInfo({ error: 'Komputer nie jest w żadnej sieci lokalnej.' }); const url = `http://${ip}:${srv.address().port}/`; lanInfo({ url, code: CODE, qr: qr(url + '#' + CODE) }); });
  bind();
  if (HOST) setInterval(() => watch().catch(() => { }), 60000);
}

// ------------------------------------------------------------------ Strona w tej sieci
const lanInfo = o => save(path.join(DATA, 'web-lan.json'), { ...o, at: Date.now() });
function lanIp() {
  const l = Object.entries(require('os').networkInterfaces()).flatMap(([n, a]) => a.map(x => ({ n, ...x }))).filter(x => x.family === 'IPv4' && !x.internal && /^(192\.168\.|10\.|172\.(1[6-9]|2\d|3[01])\.)/.test(x.address) && !/vethernet|virtual|vmware|docker|wsl|tailscale/i.test(x.n));
  l.sort((a, b) => (b.address.startsWith('192.168.') ? 1 : 0) - (a.address.startsWith('192.168.') ? 1 : 0));
  return l.length ? l[0].address : null;
}
// Kod QR: tylko wersja 3-L, bajty (do 53 znakow), maska 0. Tyle wystarcza na adres z kodem.
function qr(text) {
  const N = 29, d = Buffer.from(text); if (d.length > 53) return null;
  let bits = '0100' + d.length.toString(2).padStart(8, '0') + [...d].map(b => b.toString(2).padStart(8, '0')).join('') + '0000';
  bits = bits.slice(0, 440); while (bits.length % 8) bits += '0';
  const cw = bits.match(/.{8}/g).map(b => parseInt(b, 2)); for (let i = 0; cw.length < 55; i++) cw.push(i % 2 ? 17 : 236);
  const E = [], G = []; for (let i = 0, x = 1; i < 255; i++) { E[i] = x; G[x] = i; x <<= 1; if (x > 255) x ^= 285; }
  const mul = (a, b) => a && b ? E[(G[a] + G[b]) % 255] : 0;
  let gen = [1]; for (let i = 0; i < 15; i++) { const n = Array(gen.length + 1).fill(0); gen.forEach((g, k) => { n[k] ^= g; n[k + 1] ^= mul(g, E[i]); }); gen = n; }
  const rem = [...cw, ...Array(15).fill(0)]; for (let i = 0; i < 55; i++) { const f = rem[i]; gen.forEach((g, k) => { rem[i + k] ^= mul(g, f); }); }
  const all = [...cw, ...rem.slice(55)].map(b => b.toString(2).padStart(8, '0')).join('') + '0000000';
  const m = Array.from({ length: N }, () => Array(N).fill(null));
  const finder = (r, c) => { for (let y = -1; y < 8; y++) for (let x = -1; x < 8; x++) if (m[r + y] && m[r + y][c + x] !== undefined) m[r + y][c + x] = +(y >= 0 && y < 7 && x >= 0 && x < 7 && (y === 0 || y === 6 || x === 0 || x === 6 || (y > 1 && y < 5 && x > 1 && x < 5))); };
  finder(0, 0); finder(0, N - 7); finder(N - 7, 0);
  for (let y = -2; y < 3; y++) for (let x = -2; x < 3; x++) m[22 + y][22 + x] = +(Math.max(Math.abs(y), Math.abs(x)) !== 1);
  for (let i = 8; i < N - 8; i++) m[6][i] = m[i][6] = +(i % 2 === 0);
  const fmt = '111011111000100'; // korekcja L, maska 0
  const A = [[8, 0], [8, 1], [8, 2], [8, 3], [8, 4], [8, 5], [8, 7], [8, 8], [7, 8], [5, 8], [4, 8], [3, 8], [2, 8], [1, 8], [0, 8]];
  const B = [...Array(7).keys()].map(i => [N - 1 - i, 8]).concat([...Array(8).keys()].map(i => [8, N - 8 + i]));
  [...fmt].forEach((b, i) => { m[A[i][0]][A[i][1]] = +b; m[B[i][0]][B[i][1]] = +b; }); m[N - 8][8] = 1;
  let k = 0, up = true;
  for (let c = N - 1; c > 0; c -= 2) { if (c === 6) c--; for (let i = 0; i < N; i++) { const r = up ? N - 1 - i : i; for (const x of [c, c - 1]) if (m[r][x] === null) m[r][x] = +all[k++] ^ +((r + x) % 2 === 0); } up = !up; }
  return m.map(r => r.join(''));
}

const keyFile = path.join(DATA, 'web-key.txt');
const post = url => send(url, '/api/ingest', data());
async function send(url, to, what) {
  const r = await fetch(new URL(to, url), { method: 'POST', body: JSON.stringify(what), headers: { 'Content-Type': 'application/json', 'X-Cambio': '1', ...(fs.existsSync(keyFile) ? { Authorization: 'Bearer ' + fs.readFileSync(keyFile, 'utf8').trim() } : {}) }, redirect: 'error', signal: AbortSignal.timeout(12000) });
  if (!r.ok) throw new Error(r.status === 403 ? (/\.ts\.net$/.test(new URL(url).hostname) ? 'Serwer odrzucił połączenie. Sprawdź klucz albo konto Tailscale.' : 'Serwer odrzucił połączenie. Sprawdź klucz.') : 'Panel odpowiedział błędem ' + r.status + '.');
  return r.json();
}
const panelUrl = () => read(path.join(DATA, 'settings.json'), {}).webUrl;
const status = (ok, message) => save(path.join(DATA, 'web-status.json'), { ok, message, at: Date.now() });
async function agent(when = () => true) {
  let last = '', at = 0, full = 0, seen = '[]', seenAt = 0;
  for (;;) {
    if (!when()) { await new Promise(r => setTimeout(r, 30000)); continue; }
    // Pracujace czaty ida osobno i czesciej, bo to tylko kilka linijek.
    const l = live(), k = JSON.stringify(l);
    if (k !== seen || (l.length && Date.now() - seenAt > 60000)) { try { await send(panelUrl(), '/api/live', { now: Date.now(), chats: l }); seen = k; seenAt = Date.now(); } catch (e) { } }
    if (Date.now() - full < 29000) { await new Promise(r => setTimeout(r, 10000)); continue; }
    full = Date.now();
    const d = data(); delete d.now;
    const now = JSON.stringify(d);
    if (now !== last || Date.now() - at > 300000) {
      try { await post(panelUrl()); last = now; at = Date.now(); status(true, ''); } catch (e) { status(false, 'Brak połączenia z serwerem'); }
    }
    await new Promise(r => setTimeout(r, 10000));
  }
}
async function main() {
  const mode = process.argv[2];
  // Uruchomiony przez Cambio konczy sie razem z nim, takze po naglym zamknieciu.
  if (mode === 'lan' || mode === 'agent') { const boss = process.ppid; setInterval(() => { try { process.kill(boss, 0); } catch (e) { if (e.code === 'ESRCH') process.exit(0); } }, 3000).unref(); }
  if (mode === 'agent') return agent();
  if (mode === 'check') {
    const url = panelUrl();
    try { await post(url); status(true, ''); console.log(JSON.stringify({ ok: true, url })); }
    catch (e) { console.log(JSON.stringify({ ok: false, message: /^(Panel|Serwer)/.test(e.message) ? e.message : 'Nie mogę połączyć się z serwerem. Sprawdź adres i sieć.' })); }
    return;
  }
  // Kod QR z adresem panelu na serwerze, do wlaczenia powiadomien.
  if (mode === 'qr') return console.log(JSON.stringify({ qr: qr(panelUrl() + '#ustawienia') || qr(panelUrl()) }));
  if (mode === 'notify') {
    let o; try { o = await send(panelUrl(), '/api/notify', read(process.argv[3], {})); } catch (e) { o = { ok: false, message: /^(Panel|Serwer)/.test(e.message) ? e.message : 'Nie mogę połączyć się z serwerem. Sprawdź adres i sieć.' }; }
    return console.log(JSON.stringify(o));
  }
  if (mode === 'lan') {
    LAN = true; const f = path.join(DATA, 'web-code.txt');
    if (!fs.existsSync(f)) { const abc = 'abcdefghjkmnpqrstuvwxyz23456789'; fs.writeFileSync(f, Array.from({ length: 8 }, () => abc[crypto.randomInt(abc.length)]).join('')); }
    CODE = fs.readFileSync(f, 'utf8').trim();
    // Powiadomienia wysyla serwer, wiec potrzebuje swiezych limitow takze wtedy, gdy podglad dziala w tej sieci.
    agent(() => { const s = read(path.join(DATA, 'settings.json'), {}); return !!s.notePhone && /^https:/.test(s.webUrl || ''); });
  }
  serve();
}
module.exports = { qr, tr, encrypt, alerts, pushHost, data, live, takeLive, doing, widget, widgetCode, look, setLook };
if (require.main === module) main();
