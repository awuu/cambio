// Antigravity: tokeny z lokalnych baz rozmow (tylko odczyt), limity z oficjalnego programu agy (polecenie /usage).
// Pola w bazie: steps.metadata 1 = czas, 9 = zuzycie; gen_metadata.data 1 = dane modelu (4 = zuzycie, 19 i 21 = nazwa).
'use strict';
const fs = require('fs'), path = require('path'), os = require('os');
const { execFileSync } = require('child_process');
const dataDir = path.join(__dirname, 'data'), cacheFile = path.join(dataDir, 'antigravity-cache.json');
const base = path.join(os.homedir(), '.gemini');
const dayKey = d => d.getFullYear() + '-' + String(d.getMonth() + 1).padStart(2, '0') + '-' + String(d.getDate()).padStart(2, '0');

// Prosty czytnik protobuf: zwraca pierwsze wystapienie kazdego pola.
function fields(b) {
  const o = {}; let i = 0;
  const varint = () => { let v = 0n, s = 0n; while (i < b.length) { const x = b[i++]; v |= BigInt(x & 127) << s; if (x < 128) return Number(v); s += 7n; if (s > 63n) break; } throw 0; };
  try {
    while (i < b.length) {
      const k = varint(), n = Math.floor(k / 8), w = k & 7; let v;
      if (w === 0) v = varint(); else if (w === 2) { const len = varint(); if (len > b.length - i) break; v = b.subarray(i, i + len); i += len; } else if (w === 1) i += 8; else if (w === 5) i += 4; else break;
      if (v !== undefined && !(n in o)) o[n] = v;
    }
  } catch (e) { }
  return o;
}
const sub = (o, n) => Buffer.isBuffer(o[n]) ? fields(o[n]) : {}, str = v => Buffer.isBuffer(v) ? v.toString('utf8') : '', num = v => typeof v === 'number' ? v : 0;

const varints = b => { const o = []; let v = 0, m = 1; for (const x of b || []) { v += (x & 127) * m; if (x < 128) { o.push(v); v = 0; m = 1; } else m *= 128; } return o; };
const nice = n => /^gemini-/.test(n) ? n.replace(/-a$/, '').split('-').map(x => x[0].toUpperCase() + x.slice(1)).join(' ') : n;
function readDb(file) {
  const { DatabaseSync } = require('node:sqlite'), d = new DatabaseSync(file, { readOnly: true }), byEnum = {}, when = {}, gens = [], steps = [], out = {};
  const id = u => str(u[11]) || str(u[7]), sum = u => num(u[2]) + num(u[3]) + num(u[4]) + num(u[5]);
  try {
    // Nowsze rozmowy maja zuzycie przy krokach, starsze tylko w gen_metadata (czas biore z kroku, ktory powstal).
    for (const r of d.prepare('select idx, metadata from steps where metadata is not null').iterate()) {
      const m = fields(Buffer.from(r.metadata)), u = sub(m, 9), at = num(sub(m, 1)[1]); if (at) when[r.idx] = at; if (at && id(u) && sum(u)) steps.push([u, at]);
    }
    try {
      for (const r of d.prepare('select data from gen_metadata where data is not null').iterate()) {
        const f = fields(Buffer.from(r.data)), chat = sub(f, 1), u = sub(chat, 4), name = str(chat[21]).trim() || nice(str(chat[19]));
        if (name && num(u[1]) && !byEnum[u[1]]) byEnum[u[1]] = name;
        const at = (Buffer.isBuffer(f[2]) ? varints(f[2]) : [f[2]]).map(i => when[i]).find(Boolean); if (id(u) && sum(u) && at) gens.push([u, at, name]);
      }
    } catch (e) { }
    for (const [u, at, name] of [...steps, ...gens]) out[id(u)] = [dayKey(new Date(at * 1000)), name || byEnum[num(u[1])] || 'Gemini', sum(u)];
  } finally { d.close(); }
  return out;
}

function limits(cache) {
  // agy ma wlasne logowanie. Pytam tylko, gdy byl juz uzywany, i najwyzej co 10 minut (po bledzie co godzine).
  const exe = [path.join(base, 'bin', 'agy.exe'), path.join(process.env.LOCALAPPDATA || '', 'agy', 'bin', 'agy.exe')].find(f => fs.existsSync(f));
  if (!exe || !fs.existsSync(path.join(base, 'antigravity-cli'))) return;
  const l = cache.limits || (cache.limits = { at: 0, ok: true, rows: [] });
  if (Date.now() - l.at < (l.ok ? 10 : 60) * 60000) return;
  l.at = Date.now(); l.ok = false;
  try {
    const text = execFileSync(exe, ['-p', '/usage'], { timeout: 20000, windowsHide: true, cwd: os.tmpdir(), stdio: ['ignore', 'pipe', 'ignore'] }).toString('utf8'), rows = parse(text);
    if (rows.length) { l.rows = rows; l.ok = true; }
  } catch (e) { }
}
// Wiersz raportu: "Gemini Models <tab> Weekly Limit Remaining <tab> 97% <tab> 2026-12-30T00:03:21Z"
function parse(text) {
  const rows = [];
  for (const line of text.split(/\r?\n/)) {
    const c = line.split('\t').map(x => x.trim()), left = c.length > 2 && /^(\d+(?:\.\d+)?)%$/.exec(c[2]); if (!left) continue;
    rows.push({ name: c[0], week: /week/i.test(c[1]), percent: Math.max(0, Math.min(100, 100 - left[1])), resetsAtMs: Date.parse(c[3]) || null });
  }
  return rows;
}

module.exports = () => {
  let cache = { dbs: {} }; try { cache = JSON.parse(fs.readFileSync(cacheFile, 'utf8')); } catch (e) { }
  const all = {}, seen = {};
  for (const f of ['antigravity', 'antigravity-ide', 'antigravity-cli']) {
    const dir = path.join(base, f, 'conversations'); let list = []; try { list = fs.readdirSync(dir).filter(n => n.endsWith('.db')); } catch (e) { continue; }
    for (const n of list) {
      const p = path.join(dir, n), stamp = 'v2|' + [p, p + '-wal'].map(x => { try { const s = fs.statSync(x); return s.size + ':' + Math.round(s.mtimeMs); } catch (e) { return '-'; } }).join('|');
      let c = cache.dbs[p]; if (!c || c.stamp !== stamp) { try { c = { stamp, m: readDb(p) }; } catch (e) { c = c || { stamp: '', m: {} }; } }
      seen[p] = c; Object.assign(all, c.m);
    }
  }
  cache.dbs = seen; limits(cache);
  try { fs.mkdirSync(dataDir, { recursive: true }); fs.writeFileSync(cacheFile + '.tmp', JSON.stringify(cache)); fs.renameSync(cacheFile + '.tmp', cacheFile); } catch (e) { }
  const rows = {}; for (const [d, m, t] of Object.values(all)) { const r = rows[d + '|' + m] || (rows[d + '|' + m] = { d, m, t: 0, c: null, n: 0 }); r.t += t; r.n++; }
  // Kilka grup modeli: pokazuje te najbardziej zuzyta.
  const l = (cache.limits && cache.limits.rows || []).filter(r => !r.resetsAtMs || r.resetsAtMs > Date.now()), top = w => l.filter(r => r.week === w).sort((a, b) => b.percent - a.percent)[0] || null;
  const pick = r => r && { percent: r.percent, resetsAtMs: r.resetsAtMs };
  return { rows: Object.values(rows), five: pick(top(false)), seven: pick(top(true)) };
};
module.exports.parse = parse;
