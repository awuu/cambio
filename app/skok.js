// Ktory czat zuzyl najwiecej w podanym czasie: node skok.js <args.json> {since, until} -> {ok, rows:[{id, share}]}
// Czyta tylko koncowki rozmow zmienionych w tym czasie. Wszystko lokalnie, bez internetu.
'use strict';
const fs = require('fs'), path = require('path'), os = require('os');
const root = path.join(process.env.CLAUDE_CONFIG_DIR || path.join(os.homedir(), '.claude'), 'projects');
// Wagi jak w cenniku API: wejscie, wyjscie, odczyt z pamieci. Liczy sie tylko proporcja miedzy czatami.
const PRICES = [[/fable|mythos/, [8, 40, 0.2]], [/opus-5-[56]/, [4, 20, 0.2]], [/opus/, [5, 25, 0.5]], [/sonnet-5/, [2, 10, 0.1]], [/sonnet/, [3, 15, 0.3]], [/haiku-5/, [0.1, 0.5, 0.01]], [/haiku/, [1, 5, 0.1]]];
function tail(file, since) {
  const size = fs.statSync(file).size, fd = fs.openSync(file, 'r');
  try {
    for (let n = Math.min(size, 4 << 20); ; n = Math.min(size, n * 4)) {
      const b = Buffer.alloc(n); fs.readSync(fd, b, 0, n, size - n);
      const l = b.toString('utf8').split('\n'); if (n < size) l.shift();
      const m = /"timestamp":"([^"]+)"/.exec(l.find(x => x.includes('"timestamp":"')) || '');
      if (n === size || n >= 64 << 20 || (m && Date.parse(m[1]) < since)) return l;
    }
  } finally { fs.closeSync(fd); }
}
try {
  const { since, until } = JSON.parse(fs.readFileSync(process.argv[2], 'utf8').replace(/^\uFEFF/, '')), sum = {};
  (function walk(dir) {
    let list; try { list = fs.readdirSync(dir, { withFileTypes: true }); } catch (e) { return; }
    for (const e of list) {
      const p = path.join(dir, e.name); if (e.isDirectory()) { walk(p); continue; }
      if (!e.name.endsWith('.jsonl')) continue;
      try {
        if (fs.statSync(p).mtimeMs < since) continue;
        const rel = path.relative(root, p).split(path.sep), id = rel.length > 2 ? rel[1] : e.name.slice(0, -6), seen = {};
        for (const x of tail(p, since)) {
          if (!x.includes('"usage"')) continue;
          let j; try { j = JSON.parse(x); } catch (err) { continue; }
          const m = j.message, at = Date.parse(j.timestamp); if (!m || !m.usage || !m.id || at < since || at > until) continue;
          const u = m.usage, w = (PRICES.find(q => q[0].test(m.model || '')) || [0, [1, 5, 0.1]])[1];
          seen[m.id] = Math.max(seen[m.id] || 0, (u.input_tokens || 0) * w[0] + (u.output_tokens || 0) * w[1] + (u.cache_read_input_tokens || 0) * w[2] + (u.cache_creation_input_tokens || 0) * w[0] * 1.25);
        }
        sum[id] = (sum[id] || 0) + Object.values(seen).reduce((a, b) => a + b, 0);
      } catch (err) { }
    }
  })(root);
  const all = Object.values(sum).reduce((a, b) => a + b, 0);
  process.stdout.write(JSON.stringify({ ok: true, rows: Object.entries(sum).filter(x => x[1] > 0).sort((a, b) => b[1] - a[1]).slice(0, 3).map(([id, v]) => ({ id, share: Math.round(100 * v / all) })) }));
} catch (e) { process.stdout.write(JSON.stringify({ ok: false, error: e.message })); }
