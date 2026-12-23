// Inne agenty obok Claude Code. Czyta tylko lokalne pliki tych programow, niczego w nich nie zmienia.
// Zwraca [{ id, name, found, five, seven, plan, rows: [{ d, m, t, c }] }]. c = null, gdy koszt nie jest znany.
'use strict';
const fs = require('fs');
const path = require('path');
const os = require('os');

const dayKey = d => d.getFullYear() + '-' + String(d.getMonth() + 1).padStart(2, '0') + '-' + String(d.getDate()).padStart(2, '0');

const has = f => { try { return fs.statSync(f).size > 5; } catch (e) { return false; } };
function antigravity() {
  let signedIn = false;
  const db = path.join(process.env.APPDATA || '', 'Antigravity IDE', 'User', 'globalStorage', 'state.vscdb');
  if (fs.existsSync(db)) {
    try {
      const { DatabaseSync } = require('node:sqlite');
      const d = new DatabaseSync(db, { readOnly: true });
      signedIn = d.prepare("select count(*) n from ItemTable where key = 'antigravityUnifiedStateSync.oauthToken' and length(value) > 50").get().n > 0;
      d.close();
    } catch (e) { }
  }
  return { id: 'antigravity', name: 'Antigravity', found: fs.existsSync(db), signedIn, plan: null, five: null, seven: null, rows: [], ...(() => { try { return require('./agents-ag.js')(); } catch (e) { return {}; } })() };
}

function add(rows, d, m, t, c) {
  const k = d + '|' + m, r = rows[k] || (rows[k] = { d, m, t: 0, c: c === null ? null : 0 });
  r.t += t; if (c !== null) r.c += c;
}

// Codex CLI: ~/.codex/sessions/**/rollout-*.jsonl, zdarzenia token_count (suma narastajaca + limity).
function codex(home) {
  const out = { id: 'codex', name: 'Codex', found: fs.existsSync(home), signedIn: has(path.join(home, 'auth.json')), five: null, seven: null, plan: null, rows: [] };
  const rows = {};
  let limitsAt = 0;
  (function walk(dir) {
    let list; try { list = fs.readdirSync(dir, { withFileTypes: true }); } catch (e) { return; }
    for (const e of list) {
      const p = path.join(dir, e.name);
      if (e.isDirectory()) { walk(p); continue; }
      if (!e.name.endsWith('.jsonl')) continue;
      let model = 'codex', prev = 0, text; try { text = fs.readFileSync(p, 'utf8'); } catch (err) { continue; }
      for (const line of text.split('\n')) {
        if (!line.includes('token_count') && !line.includes('turn_context')) continue;
        let j; try { j = JSON.parse(line); } catch (err) { continue; }
        const q = j.payload || {}, ts = Date.parse(j.timestamp);
        if (j.type === 'turn_context' && q.model) model = q.model;
        if (q.type !== 'token_count' || !ts) continue;
        const total = q.info && q.info.total_token_usage && q.info.total_token_usage.total_tokens;
        if (total) { if (total < prev) prev = 0; if (total > prev) add(rows, dayKey(new Date(ts)), model, total - prev, null); prev = total; }
        const rl = q.rate_limits;
        if (rl && ts >= limitsAt) {
          limitsAt = ts; out.plan = rl.plan_type || null;
          for (const w of [rl.primary, rl.secondary]) {
            if (!w || typeof w.used_percent !== 'number') continue;
            const at = w.resets_at ? w.resets_at * 1000 : ts + (w.resets_in_seconds || 0) * 1000;
            out[(w.window_minutes || 0) > 1440 ? 'seven' : 'five'] = { percent: w.used_percent, resetsAtMs: at };
          }
        }
      }
    }
  })(path.join(home, 'sessions'));
  out.rows = Object.values(rows);
  return out;
}

// OpenCode: lokalna baza SQLite, tokeny i koszt zapisane dla calej sesji (dzien = ostatnia aktywnosc sesji).
function opencode(db) {
  const out = { id: 'opencode', name: 'OpenCode', found: fs.existsSync(db), signedIn: has(path.join(path.dirname(db), 'auth.json')), five: null, seven: null, plan: null, rows: [] };
  if (!out.found) return out;
  const rows = {};
  try {
    const { DatabaseSync } = require('node:sqlite');
    const d = new DatabaseSync(db, { readOnly: true });
    for (const s of d.prepare('select model, cost, tokens_input+tokens_output+tokens_reasoning+tokens_cache_read+tokens_cache_write as t, time_updated as at from session_v2').all()) {
      if (!s.t) continue;
      let m = String(s.model || 'opencode'); try { const j = JSON.parse(m); m = j.id || j.modelID || m; } catch (e) { }
      add(rows, dayKey(new Date(Number(s.at))), m, Number(s.t), Number(s.cost) || 0);
    }
    try { if (d.prepare('select count(*) n from credential').get().n > 0) out.signedIn = true; } catch (e) { }
    d.close();
  } catch (e) { out.error = 'Nie udało się odczytać bazy OpenCode'; }
  out.rows = Object.values(rows);
  return out;
}

module.exports = () => [
  codex(process.env.CODEX_HOME || path.join(os.homedir(), '.codex')),
  opencode(path.join(os.homedir(), '.local', 'share', 'opencode', 'opencode.db')),
  antigravity(),
];
module.exports.codex = codex;
