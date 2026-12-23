// Wspolna lista czatow: scala kopie ze wszystkich profili do folderu wspolnego i dopisuje brakujace do otwieranego konta.
//   node sync.js <args.json>   {shared, local, targets:[{dir, acct, org}], dry}  -> {ok, read, merged, copied, ms}
// Zasady: nowszy plik wygrywa, znaczniki deleted_* i lista archived sie sumuja, wiekszy scheduled-tasks.json wygrywa. Nic nie jest kasowane.
'use strict';
const fs = require('fs'), path = require('path');
const t0 = Date.now(), a = JSON.parse(fs.readFileSync(process.argv[2], 'utf8').replace(/^\uFEFF/, ''));
const dirs = d => { try { return fs.readdirSync(d, { withFileTypes: true }).filter(x => x.isDirectory() || x.isSymbolicLink()); } catch (e) { return []; } };
let read = 0;
function list(dir) {
  const out = new Map();
  const walk = (d, rel) => {
    let l; try { l = fs.readdirSync(d, { withFileTypes: true }); } catch (e) { if (e.code === 'ENOENT') return; throw e; }
    for (const x of l) {
      const r = rel ? rel + '\\' + x.name : x.name, p = path.join(d, x.name);
      if (x.isDirectory()) walk(p, r); else if (x.isFile() && !x.name.endsWith('.synctmp')) { try { const s = fs.statSync(p); out.set(r.toLowerCase(), { r, p, m: s.mtimeMs, z: s.size }); read++; } catch (e) { if (e.code !== 'ENOENT') throw e; } }
    }
  };
  walk(dir, ''); return out;
}
const idx = f => { try { return (JSON.parse(fs.readFileSync(f, 'utf8').replace(/^\uFEFF/, '')).archived || []).map(String); } catch (e) { return []; } };
function put(p, write, m) { fs.mkdirSync(path.dirname(p), { recursive: true }); const t = p + '.synctmp'; write(t); if (m) fs.utimesSync(t, m / 1000, m / 1000); fs.renameSync(t, p); }
function merge(src, dst, to) {
  let n = 0;
  for (const [k, f] of src) {
    const d = dst.get(k), p = path.join(to, f.r);
    if (k === 'archived-sessions.idx') {
      const have = d ? idx(d.p) : [], all = [...new Set([...idx(f.p), ...have])]; if (d && all.length === have.length) continue;
      if (!a.dry) put(p, t => fs.writeFileSync(t, JSON.stringify({ v: 1, archived: all }))); dst.set(k, { r: f.r, p: a.dry ? f.p : p, m: Date.now(), z: 0 }); n++; continue;
    }
    if (d && (k === 'scheduled-tasks.json' ? f.z <= d.z : k.startsWith('deleted_') || f.m <= d.m + 2000)) continue;
    if (!a.dry) put(p, t => fs.copyFileSync(f.p, t), f.m);
    dst.set(k, { r: f.r, p: a.dry ? f.p : p, m: f.m, z: f.z }); n++;
  }
  return n;
}
try {
  const roots = new Set(dirs(path.join(a.local, 'Claude-Data')).map(x => path.join(a.local, 'Claude-Data', x.name)));
  const places = [a.local, ...dirs(path.join(a.local, 'Packages')).filter(x => /^Claude_/i.test(x.name)).map(x => path.join(a.local, 'Packages', x.name, 'LocalCache', 'Local'))];
  for (const p of places) for (const x of dirs(p)) if (/^ClaudeProfile-/i.test(x.name)) roots.add(path.join(p, x.name));
  for (const t of a.targets) roots.add(t.dir);
  const stores = [];
  for (const r of roots) for (const c of dirs(path.join(r, 'claude-code-sessions'))) for (const o of dirs(path.join(r, 'claude-code-sessions', c.name))) {
    // Stare dowiazania zdejmuje Link-ClaudeChats.ps1.
    if (o.isSymbolicLink()) throw new Error('link');
    stores.push({ root: r, p: path.join(r, 'claude-code-sessions', c.name, o.name) });
  }
  if (!a.dry) fs.mkdirSync(a.shared, { recursive: true });
  const shared = list(a.shared); let merged = 0, copied = 0; const lists = new Map();
  for (const s of stores) { const l = list(s.p); lists.set(s.p.toLowerCase(), l); merged += merge(l, shared, a.shared); }
  for (const t of a.targets) {
    // Bez znanego konta i organizacji: wszystkie foldery, ktore ten profil juz ma.
    const to = t.acct && t.org ? [path.join(t.dir, 'claude-code-sessions', t.acct, t.org)] : stores.filter(s => s.root.toLowerCase() === t.dir.toLowerCase()).map(s => s.p);
    for (const p of to) copied += merge(shared, lists.get(p.toLowerCase()) || new Map(), p);
  }
  process.stdout.write(JSON.stringify({ ok: true, stores: stores.length, read, merged, copied, ms: Date.now() - t0 }));
} catch (e) { process.stdout.write(JSON.stringify({ ok: false, error: e.message })); }
