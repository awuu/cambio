// Lista i porzadkowanie czatow Claude Code.
//   node chats.js list  <dirs.json>              -> JSON z czatami (najnowsza kopia kazdego)
//   node chats.js apply <dirs.json> <edits.json> -> zmiana nazwy / archiwizacja we wszystkich kopiach
//   node chats.js prefs <profil zrodlowy> <profil docelowy> -> kolejnosc przypietych i sekcje paska bocznego
// dirs.json: tablica folderow profili i folderu wspolnego. Nic nie jest kasowane.
'use strict';
const fs = require('fs');
const path = require('path');

const [mode, dirsFile, editsFile] = process.argv.slice(2);
const readJson = f => JSON.parse(fs.readFileSync(f, 'utf8').replace(/^\uFEFF/, ''));

function stores(dir) {
  const s = path.join(dir, 'claude-code-sessions');
  if (!fs.existsSync(s)) return [dir];
  const out = [];
  for (const a of fs.readdirSync(s, { withFileTypes: true })) {
    if (!a.isDirectory()) continue;
    for (const o of fs.readdirSync(path.join(s, a.name), { withFileTypes: true })) {
      if (o.isDirectory()) out.push(path.join(s, a.name, o.name));
    }
  }
  return out;
}

const all = mode === 'prefs' ? [] : [...new Set(readJson(dirsFile).flatMap(stores))];

function files(store) {
  try { return fs.readdirSync(store).filter(n => /^local_.*\.json$/.test(n)); } catch (e) { return []; }
}

if (mode === 'list') {
  const best = {};
  const deleted = new Set();
  for (const s of all) {
    try { for (const n of fs.readdirSync(s)) if (n.startsWith('deleted_')) deleted.add(n.slice(8)); } catch (e) { }
    for (const n of files(s)) {
      const p = path.join(s, n);
      try {
        const m = fs.statSync(p).mtimeMs;
        if (!best[n] || m > best[n].m) best[n] = { p, m };
      } catch (e) { }
    }
  }
  const chats = [];
  const known = new Set();
  for (const { p } of Object.values(best)) {
    try {
      const j = readJson(p);
      if (j.cliSessionId) known.add(j.cliSessionId);
      if (deleted.has(String(j.sessionId).replace(/^local_/, '')) || deleted.has(j.cliSessionId)) continue;
      const cwd = j.originCwd || j.cwd || '';
      chats.push({
        id: j.sessionId, title: j.title || '(bez tytulu)',
        folder: /scratch-workspace|[\\/]scratchpad/.test(cwd) ? 'Bez folderu' : (path.basename(cwd) || 'Bez folderu'),
        cwd, last: j.lastActivityAt || j.createdAt || 0, archived: !!j.isArchived, pinned: !!j.isStarred, cli: j.cliSessionId,
      });
    } catch (e) { }
  }
  // Rozmowy, ktore sa tylko w historii na dysku (np. z terminala): do podgladu, bez edycji.
  let hist = {};
  try { hist = readJson(path.join(__dirname, 'data', 'stats-cache3.json')).sessions; } catch (e) { }
  const root = path.join(process.env.CLAUDE_CONFIG_DIR || path.join(require('os').homedir(), '.claude'), 'projects');
  const onDisk = {};
  try {
    for (const d of fs.readdirSync(root)) {
      try { for (const n of fs.readdirSync(path.join(root, d))) if (n.endsWith('.jsonl')) onDisk[n.slice(0, -6)] = path.join(root, d, n); } catch (e) { }
    }
  } catch (e) { }
  // Claude nie zawsze zapisuje date ostatniej odpowiedzi, wiec liczy sie pozniejsza z obu.
  for (const c of chats) if (hist[c.cli]) { c.tokens = hist[c.cli].t; c.last = Math.max(c.last, hist[c.cli].last || 0); }
  // Kolejnosc przypietych z ostatnio uzywanego profilu.
  let order = [], at = 0;
  for (const d of readJson(dirsFile)) {
    try {
      const f = path.join(d, 'claude_desktop_config.json'), m = fs.statSync(f).mtimeMs, o = readJson(f).preferences.epitaxyPrefs['dframe-local-slice'].pinnedOrder;
      if (m > at && o.length) { order = o; at = m; }
    } catch (e) { }
  }
  for (const c of chats) { const i = order.indexOf('code:' + c.id); if (c.pinned && i >= 0) c.pin = i; }
  for (const [id, h] of Object.entries(hist)) {
    if (known.has(id) || deleted.has(id) || !onDisk[id]) continue;
    let title = '';
    try {
      const fd = fs.openSync(onDisk[id], 'r'), b = Buffer.alloc(262144), n = fs.readSync(fd, b, 0, b.length, 0);
      fs.closeSync(fd);
      for (const line of b.toString('utf8', 0, n).split('\n')) {
        let j; try { j = JSON.parse(line); } catch (e) { continue; }
        if (j.type !== 'user' || j.isMeta || !j.message) continue;
        const c = j.message.content;
        const t = typeof c === 'string' ? c : ((c || []).filter(x => x.type === 'text').map(x => x.text).find(x => !x.startsWith('<')) || '');
        if (t && !t.startsWith('<')) { title = t.replace(/\s+/g, ' ').slice(0, 90); break; }
      }
    } catch (e) { }
    const cwd = h.cwd || '';
    chats.push({ id, title: title || 'Rozmowa bez tytułu', folder: path.basename(cwd) || 'Bez folderu', cwd, last: h.last, archived: false, pinned: false, disk: true, tokens: h.t });
  }
  chats.sort((a, b) => b.last - a.last);
  process.stdout.write(JSON.stringify(chats));
} else if (mode === 'apply') {
  const edits = readJson(editsFile);
  let n = 0;
  for (const s of all) {
    for (const e of edits) {
      if (!/^local_[\w-]+$/.test(e.id)) continue;
      const p = path.join(s, e.id + '.json');
      if (!fs.existsSync(p)) continue;
      try {
        const j = readJson(p);
        if (typeof e.title === 'string') { j.title = e.title; j.titleSource = 'user'; }
        if (typeof e.archived === 'boolean') j.isArchived = e.archived;
        if (typeof e.pinned === 'boolean') j.isStarred = e.pinned;
        fs.writeFileSync(p, JSON.stringify(j));
        n++;
      } catch (err) { }
    }
    // Lista zarchiwizowanych czatow obok plikow.
    const idx = path.join(s, 'archived-sessions.idx');
    if (fs.existsSync(idx)) {
      try {
        const j = readJson(idx);
        const set = new Set(j.archived || []);
        for (const e of edits) if (typeof e.archived === 'boolean') e.archived ? set.add(e.id) : set.delete(e.id);
        fs.writeFileSync(idx, JSON.stringify({ ...j, archived: [...set] }));
      } catch (err) { }
    }
  }
  process.stdout.write(JSON.stringify({ changed: n }));
}
else if (mode === 'prefs') {
  const [src, dst] = [dirsFile, editsFile];
  const cfg = d => path.join(d, 'claude_desktop_config.json');
  const from = readJson(cfg(src)).preferences.epitaxyPrefs || {};
  let target = {};
  try { target = readJson(cfg(dst)); } catch (e) { if (fs.existsSync(cfg(dst))) throw e; }
  const prefs = target.preferences = target.preferences || {};
  const to = prefs.epitaxyPrefs = prefs.epitaxyPrefs || {};
  const before = JSON.stringify(target);

  if (from['dframe-local-slice']) to['dframe-local-slice'] = from['dframe-local-slice'];

  // Sekcje sa zapisane osobno dla kazdego <konto>/<organizacja>: uklad ostatnio uzywanego konta trafia do pozostalych.
  const all = from['dframe-code-sections'] || {};
  let uuid = ''; try { uuid = readJson(path.join(src, 'config.json')).lastKnownAccountUuid || ''; } catch (e) { }
  const keys = Object.keys(all).filter(k => k.startsWith(uuid + '/'));
  const best = keys.sort((a, b) => JSON.stringify(all[b]).length - JSON.stringify(all[a]).length)[0];
  if (uuid && best) {
    const out = to['dframe-code-sections'] = to['dframe-code-sections'] || {};
    const ids = new Set(Object.keys(out));
    for (const d of [src, dst]) {
      const r = path.join(d, 'claude-code-sessions');
      try { for (const a of fs.readdirSync(r)) for (const o of fs.readdirSync(path.join(r, a))) ids.add(a + '/' + o); } catch (e) { }
    }
    for (const k of ids) out[k] = all[best];
  }
  if (JSON.stringify(target) !== before) {
    if (fs.existsSync(cfg(dst))) fs.copyFileSync(cfg(dst), cfg(dst) + '.konta-backup');
    fs.writeFileSync(cfg(dst) + '.konta-tmp', JSON.stringify(target, null, 2));
    fs.renameSync(cfg(dst) + '.konta-tmp', cfg(dst));
  }
  process.stdout.write(JSON.stringify({ pinned: ((to['dframe-local-slice'] || {}).pinnedOrder || []).length, sections: Object.keys(to['dframe-code-sections'] || {}).length }));
}
