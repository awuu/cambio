// Lokalna baza RTK, tylko odczyt: node rtk-dni.js -> {ok, days:[{d, n, i, t}], rows:[{d, c, n, t}]}
// Dni wedlug czasu tego komputera (samo RTK liczy je wedlug UTC). rows: polecenia, ktore maja szanse byc na liscie najlepszych.
'use strict';
const fs = require('fs'), path = require('path');
process.removeAllListeners('warning');
try {
  let db = process.env.RTK_DB_PATH;
  if (!db) try { const m = /^\s*database_path\s*=\s*(?:"((?:\\.|[^"\\])*)"|'([^']*)')/m.exec(fs.readFileSync(path.join(process.env.APPDATA, 'rtk', 'config.toml'), 'utf8')); if (m) db = m[2] || JSON.parse('"' + m[1] + '"'); } catch (e) { }
  const { DatabaseSync } = require('node:sqlite'), q = new DatabaseSync(db || path.join(process.env.LOCALAPPDATA, 'rtk', 'history.db'), { readOnly: true });
  const day = "date(timestamp, 'localtime')";
  const days = q.prepare(`select ${day} d, count(*) n, sum(input_tokens) i, sum(saved_tokens) t from commands group by 1 order by 1`).all();
  const all = q.prepare(`select ${day} d, rtk_cmd c, count(*) n, sum(saved_tokens) t from commands group by 1, 2 having t > 0 order by t desc`).all();
  const sum = {}, per = {}, keep = new Set();
  for (const r of all) { sum[r.c] = (sum[r.c] || 0) + r.t; per[r.d] = (per[r.d] || 0) + 1; if (per[r.d] <= 10) keep.add(r.c); }
  Object.keys(sum).sort((a, b) => sum[b] - sum[a]).slice(0, 40).forEach(c => keep.add(c));
  // Dlugie polecenia: poczatek wystarczy, a ten sam poczatek daje jedna pozycje.
  const rows = {}; for (const r of all) if (keep.has(r.c)) { const c = r.c.replace(/^rtk\s+/, '').replace(/\s+/g, ' ').slice(0, 80), k = r.d + c, o = rows[k] || (rows[k] = { d: r.d, c, n: 0, t: 0 }); o.n += r.n; o.t += r.t; }
  process.stdout.write(JSON.stringify({ ok: true, days, rows: Object.values(rows) }));
} catch (e) { process.stdout.write(JSON.stringify({ ok: false, error: e.message })); }
