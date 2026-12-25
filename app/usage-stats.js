// Statystyki z lokalnych transkryptow Claude Code: dni, modele, sesje, tok/s. Bez internetu.
// Pierwszy przebieg czyta cala historie, kolejne tylko nowe fragmenty plikow.
'use strict';
const fs = require('fs');
const path = require('path');
const os = require('os');
const crypto = require('crypto');

const root = path.join(process.env.CLAUDE_CONFIG_DIR || path.join(os.homedir(), '.claude'), 'projects');
const dataDir = path.join(__dirname, 'data');
const cacheFile = path.join(dataDir, 'stats-cache3.json');

// Cennik API w USD za 1 mln tokenow: [wejscie, wyjscie, odczyt cache]. Zapis cache: 1.25x (5 min) i 2x (1 h) ceny wejscia.
const PRICES = [
  [/fable-5-2|mythos-5-2/, [8, 40, 0.2]],
  [/fable|mythos/, [10, 50, 1]],
  [/opus-5-(5|6)/, [4, 20, 0.2]],
  [/opus/, [5, 25, 0.5]],
  [/sonnet-5-(5|6)/, [2, 10, 0.1]],
  [/sonnet-5/, [2, 10, 0.2]],
  [/sonnet/, [3, 15, 0.3]],
  [/haiku-5/, [0.1, 0.5, 0.01]],
  [/haiku/, [1, 5, 0.1]],
];

const dayKey = d => d.getFullYear() + '-' + String(d.getMonth() + 1).padStart(2, '0') + '-' + String(d.getDate()).padStart(2, '0');

let cache = { files: {}, msgs: {}, days: {}, sessions: {}, recent: [] };
try { cache = JSON.parse(fs.readFileSync(cacheFile, 'utf8')); } catch (e) { }

// Podzial na konta. Claude dopisuje przy zapytaniach skrot sha256(sesja:konto), wiec dla wlasnych kont wiadomo, ktore placilo.
// Sumy w days i sessions zostaja bez zmian: starszych rozmow nie ma juz na dysku. Czego nie da sie przypisac, ma puste konto.
const readData = (f, d) => { try { return JSON.parse(fs.readFileSync(f, 'utf8').replace(/^\uFEFF/, '')); } catch (e) { return d; } };
const slots = {};
{
  const l = readData(path.join(__dirname, 'accounts.json'), null), have = l && [].concat(Array.isArray(l) ? l : l.accounts || l).map(a => a.Id || a.id);
  for (const [id, s] of Object.entries(readData(path.join(dataDir, 'state.json'), {}))) if (s && s.accountId && !slots[s.accountId] && (!have || have.includes(id))) slots[s.accountId] = id;
}
const known = new Map(), sha = t => crypto.createHash('sha256').update(t).digest('hex');
function payerKey(sid, hash) {
  const k = sid + ':' + hash; if (!known.has(k)) known.set(k, Object.keys(slots).find(a => sha(sid + ':' + a) === hash) || '?' + k); return known.get(k);
}
const slotOf = key => { if (key[0] !== '?') return slots[key] || ''; const p = key.slice(1).split(':'), k = payerKey(p[0], p[1]); return k[0] === '?' ? '' : slots[k] || ''; };
const split = !cache.who; if (split) cache.who = { days: {}, turns: {} };
function setPayer(sid, ts, key) {
  const w = cache.who.turns[sid] || (cache.who.turns[sid] = []); let i = w.length; while (i && w[i - 1][0] > ts) i--;
  if (i && w[i - 1][1] === key) return; if (i < w.length && w[i][1] === key) w[i][0] = ts; else w.splice(i, 0, [ts, key]);
}
function payer(sid, ts) { const w = cache.who.turns[sid] || []; let i = w.length; while (i && w[i - 1][0] > ts) i--; return i ? w[i - 1][1] : ''; }
const add = (o, keys, v) => { for (const k of keys.slice(0, -1)) o = o[k] || (o[k] = {}); const l = keys[keys.length - 1], c = o[l] || (o[l] = [0, 0, 0]); v.forEach((x, i) => { c[i] += x; }); };

// seen: tylko dopisuje podzial na konta do tego, co juz jest policzone.
function addLine(line, sid, isSub, seen) {
  if (line.indexOf('"api-request"') >= 0 && line.indexOf('"account"') >= 0) {
    let q; try { q = JSON.parse(line); } catch (e) { return; }
    if (q.type === 'api-request') { const ts = Date.parse(q.timestamp); if (ts && /^[0-9a-f]{64}$/.test(q.account)) setPayer(sid, ts, payerKey(String(q.sessionId), q.account)); return; }
  }
  if (line.indexOf('"usage"') < 0) return;
  let j; try { j = JSON.parse(line); } catch (e) { return; }
  const m = j.message;
  if (!m || !m.usage || !m.id || !j.timestamp || m.model === '<synthetic>') return;
  const when = new Date(j.timestamp), ts = when.getTime();
  const model = String(m.model || '?').replace(/^claude-/, '').replace(/-\d{8}$/, '');
  const u = m.usage;
  const inp = u.input_tokens || 0, out = u.output_tokens || 0, read = u.cache_read_input_tokens || 0;
  const w1h = (u.cache_creation || {}).ephemeral_1h_input_tokens || 0;
  const w5m = Math.max(0, (u.cache_creation_input_tokens || 0) - w1h);
  const hit = PRICES.find(p => p[0].test(model));
  const [pi, po, pr] = hit ? hit[1] : [0, 0, 0];
  const tokens = inp + out + read + w5m + w1h;
  const cost = (inp * pi + out * po + read * pr + w5m * pi * 1.25 + w1h * pi * 2) / 1e6;

  const who = payer(sid, ts), dk = dayKey(when);
  const share = (dt, dc, dn) => { if (!who) return; add(cache.who.days, [dk, model, who], [dt, dc, dn]); const x = cache.sessions[sid]; if (x) add(x.a || (x.a = {}), [dk, who], [dt, dc, dn]); };
  if (seen) { const o = seen[m.id] || [0, 0]; if (tokens > o[0]) { share(tokens - o[0], cost - o[1], o[0] ? 0 : 1); seen[m.id] = [tokens, cost]; } return; }

  const s = cache.sessions[sid] || (cache.sessions[sid] = { t: 0, c: 0, m: {}, last: 0, ctx: 0, cm: '', cwd: '', d: {} });
  if (!isSub && ts >= s.last) { s.ctx = inp + read + w5m + w1h; s.cm = model; if (j.cwd) s.cwd = j.cwd; }
  if (ts > s.last) s.last = ts;

  // Ta sama odpowiedz bywa zapisana kilka razy: doliczam tylko roznice.
  const old = cache.msgs[m.id] || [0, 0, 0];
  if (tokens <= old[0]) return;
  const dt = tokens - old[0], dc = cost - old[1];
  cache.msgs[m.id] = [tokens, +cost.toFixed(6), out];
  const day = cache.days[dayKey(when)] || (cache.days[dayKey(when)] = {});
  const cell = day[model] || (day[model] = [0, 0, 0]);
  cell[0] += dt; cell[1] += dc; if (!old[0]) cell[2]++;
  const sd = s.d[dayKey(when)] || (s.d[dayKey(when)] = [0, 0, 0]);
  sd[0] += dt; sd[1] += dc; if (!old[0]) sd[2]++;
  s.t += dt; s.c += dc; s.m[model] = 1; share(dt, dc, old[0] ? 0 : 1);
  if (Date.now() - ts < 600000) cache.recent.push([ts, out - old[2]]);
}

function scanFile(file, size) {
  let off = cache.files[file] || 0;
  if (off > size) off = 0;
  if (off !== size) cache.files[file] = readLines(file, off, Infinity);
}
function readLines(file, off, end, seen) {
  const parts0 = path.relative(root, file).split(path.sep);
  const isSub = parts0.length > 2;
  const sid = isSub ? parts0[1] : path.basename(file, '.jsonl');
  const fd = fs.openSync(file, 'r');
  const buf = Buffer.alloc(4 * 1024 * 1024);
  let parts = [], pos = off, done = off, n;
  try {
    while (pos < end && (n = fs.readSync(fd, buf, 0, Math.min(buf.length, end - pos), pos)) > 0) {
      let start = 0, nl;
      while ((nl = buf.indexOf(10, start)) >= 0 && nl < n) {
        const b = parts.length ? Buffer.concat([...parts, buf.subarray(start, nl)]) : buf.subarray(start, nl);
        if (b.includes('"usage"') || b.includes('"api-request"')) addLine(b.toString('utf8'), sid, isSub, seen);
        parts = []; start = nl + 1; done = pos + start;
      }
      if (start < n) parts.push(Buffer.from(buf.subarray(start, n)));
      pos += n;
    }
  } finally { fs.closeSync(fd); }
  return done;
}

const subs = {}, mains = [], helpers = [];
(function walk(dir) {
  let entries; try { entries = fs.readdirSync(dir, { withFileTypes: true }); } catch (e) { return; }
  for (const e of entries) {
    const p = path.join(dir, e.name);
    if (e.isDirectory()) walk(p);
    else if (e.name.endsWith('.jsonl')) {
      const rel = path.relative(root, p).split(path.sep);
      if (rel.length > 2) subs[rel[1]] = (subs[rel[1]] || 0) + 1;
      (rel.length > 2 ? helpers : mains).push(p);
    }
  }
})(root);
// Najpierw czaty, potem ich pomocnicy: konto pomocnika bierze sie z czatu.
const seen = {};
for (const back of split ? [true, false] : [false]) for (const p of mains.concat(helpers)) try { const size = fs.statSync(p).size, off = cache.files[p] || 0; if (!back) scanFile(p, size); else if (off && off <= size) readLines(p, 0, off, seen); } catch (e) { }

// Tytuly czatow z plikow aplikacji Claude (cliSessionId -> tytul).
const titles = {}, locals = {}, stars = {};
try {
  const dirs = JSON.parse(fs.readFileSync(path.join(dataDir, 'chat-dirs.json'), 'utf8').replace(/^\uFEFF/, ''));
  const age = {};
  const readStore = s => {
    for (const n of fs.readdirSync(s)) {
      if (!/^local_.*\.json$/.test(n)) continue;
      try {
        const p = path.join(s, n), m = fs.statSync(p).mtimeMs;
        const j = JSON.parse(fs.readFileSync(p, 'utf8'));
        if (j.cliSessionId && j.title && !(age[j.cliSessionId] >= m)) { titles[j.cliSessionId] = j.title; locals[j.cliSessionId] = j.sessionId; stars[j.cliSessionId] = !!j.isStarred && !j.isArchived; age[j.cliSessionId] = m; }
      } catch (e) { }
    }
  };
  for (const d of dirs) {
    const s = path.join(d, 'claude-code-sessions');
    if (!fs.existsSync(s)) { if (fs.existsSync(d)) readStore(d); continue; }
    for (const a of fs.readdirSync(s)) for (const o of fs.readdirSync(path.join(s, a))) { try { readStore(path.join(s, a, o)); } catch (e) { } }
  }
} catch (e) { }

const now = Date.now();
cache.recent = cache.recent.filter(r => now - r[0] < 600000);

const today = dayKey(new Date());
const weekStart = new Date(); weekStart.setHours(0, 0, 0, 0); weekStart.setDate(weekStart.getDate() - 6);
const ranges = { today: d => d === today, week: d => d >= dayKey(weekStart), month: d => d.slice(0, 7) === today.slice(0, 7), total: () => true };
const res = { days: {}, models: {} };
for (const [name, test] of Object.entries(ranges)) {
  const sum = { tokens: 0, cost: 0 }, models = {};
  for (const [d, ms] of Object.entries(cache.days)) {
    if (!test(d)) continue;
    for (const [m, [t, c]] of Object.entries(ms)) { sum.tokens += t; sum.cost += c; models[m] = (models[m] || 0) + t; }
  }
  res[name] = sum;
  res.models[name] = Object.entries(models).map(([m, t]) => ({ name: m, tokens: t })).sort((a, b) => b.tokens - a.tokens).slice(0, 6);
}
const from = new Date(); from.setDate(from.getDate() - 200);
for (const [d, ms] of Object.entries(cache.days)) if (d >= dayKey(from)) res.days[d] = Object.values(ms).reduce((a, x) => a + x[0], 0);

// Okno kontekstu: 1 mln dla modeli 4.6+, 200 tys. dla starszych i Haiku 4.5.
const window = m => /(haiku-4|opus-4-[015]|sonnet-4-[05]|3-)/.test(m) ? 200000 : 1000000;
const row = ([id, s]) => ({
  id, local: locals[id] || null, title: titles[id] || (path.basename(s.cwd || '') || 'Sesja'), tokens: s.t, cost: s.c, models: Object.keys(s.m), subagents: subs[id] || 0,
  last: s.last, context: Math.min(100, Math.round(100 * s.ctx / window(s.cm))), running: now - s.last < 120000,
});
const used = Object.entries(cache.sessions).filter(([, s]) => s.t > 0).sort((a, b) => b[1].last - a[1].last);
res.sessions = used.slice(0, 12).map(row);
res.pinned = used.filter(([id]) => stars[id]).map(row);
// Suma [t, c, n] rozlozona na konta, reszta pod pustym kluczem.
function shares(all, parts) {
  const o = {}, rest = all.slice();
  for (const [k, v] of Object.entries(parts || {})) { const u = slotOf(k); if (!u) continue; const x = o[u] || (o[u] = [0, 0, 0]); v.forEach((y, i) => { x[i] += y; rest[i] -= y; }); }
  if (rest[0] > 0) o[''] = rest.map(y => Math.max(0, y)); return o;
}
res.table = Object.entries(cache.days).flatMap(([d, ms]) => Object.entries(ms).flatMap(([m, all]) => Object.entries(shares(all, (cache.who.days[d] || {})[m])).map(([u, [t, c, n]]) => ({ a: 'claude', d, m, t, c: +c.toFixed(4), n, u }))));
res.since = res.table.filter(r => r.u).map(r => r.d).sort()[0] || null;
// Inne agenty: wiersze do tej samej tabeli, limity osobno.
res.agents = [];
try {
  for (const { rows, ...a } of require('./agents.js')()) {
    res.agents.push({ ...a, tokens: rows.reduce((x, r) => x + r.t, 0) });
    for (const r of rows) res.table.push({ a: a.id, ...r });
  }
} catch (e) { }
// Ranking czatow: dzis, 7 dni, miesiac, calosc. h = ostatnie 14 dni.
const last14 = Array.from({ length: 14 }, (_, i) => { const d = new Date(); d.setDate(d.getDate() - 13 + i); return dayKey(d); });
res.top = {};
for (const [name, test] of Object.entries(ranges)) {
  res.top[name] = Object.entries(cache.sessions).map(([id, x]) => {
    let t = 0, c = 0, n = 0;
    for (const [d, v] of Object.entries(x.d)) if (test(d)) { t += v[0]; c += v[1]; n += v[2]; }
    return { id, local: locals[id] || null, title: titles[id] || (path.basename(x.cwd || '') || 'Sesja'), t, c, n, h: last14.map(d => (x.d[d] || [0])[0]) };
  }).filter(x => x.t).sort((a, b) => b.t - a.t);
  res[name].chats = res.top[name].length;
  res.top[name] = res.top[name].slice(0, 15);
}
// Te same czaty z podzialem na konta: t = dzis, 7 dni, miesiac, calosc. Bez konta: znak -, bo PowerShell nie wczyta pustej nazwy pola.
res.share = Object.entries(cache.sessions).filter(([, x]) => x.t > 0).map(([id, x]) => {
  const u = {};
  for (const [d, v] of Object.entries(x.d)) for (const [k0, [t]] of Object.entries(shares(v, (x.a || {})[d]))) {
    const k = k0 || '-', o = u[k] || (u[k] = { t: [0, 0, 0, 0], h: last14.map(() => 0) }); Object.values(ranges).forEach((test, i) => { if (test(d)) o.t[i] += t; }); const i = last14.indexOf(d); if (i >= 0) o.h[i] += t;
  }
  return { local: locals[id] || null, title: titles[id] || (path.basename(x.cwd || '') || 'Sesja'), u };
});
cache.who.slots = Object.fromEntries([...new Set(Object.values(cache.sessions).flatMap(x => Object.values(x.a || {}).flatMap(Object.keys)))].map(k => [k, slotOf(k)]));
// Krotkie czaty z 7 dni prowadzone tylko na Opus albo Fable: ile kosztowaly i ile kosztowalyby na Sonnet.
{
  const h = { n: 0, cost: 0, save: 0 };
  for (const x of Object.values(cache.sessions)) {
    const ms = Object.keys(x.m); if (!ms.length || !ms.every(m => /opus|fable/.test(m))) continue;
    let c = 0, n = 0, all = 0; for (const [d, v] of Object.entries(x.d)) { all += v[2]; if (ranges.week(d)) { c += v[1]; n += v[2]; } }
    if (!n || all > 12) continue;
    const pi = Math.min(...ms.map(m => (PRICES.find(p => p[0].test(m)) || [0, [4]])[1][0]));
    h.n++; h.cost += c; h.save += c * Math.max(0, 1 - 2 / pi);
  }
  res.hint = h;
}
const span = 120000;
res.tokPerSec = Math.round(cache.recent.filter(r => now - r[0] < span).reduce((a, r) => a + r[1], 0) / (span / 1000));

fs.mkdirSync(dataDir, { recursive: true });
fs.writeFileSync(cacheFile + '.tmp', JSON.stringify(cache));
fs.renameSync(cacheFile + '.tmp', cacheFile);
process.stdout.write(JSON.stringify(res));
