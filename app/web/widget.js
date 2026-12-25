// Cambio: widget na iPhone do aplikacji Scriptable. Sam rozpoznaje rozmiar: maly, sredni albo duzy.
// Pokazuje tylko dane z Twojego panelu i niczego nie zmienia.
const URL_ = __URL__, KEY = __KEY__, OFF = __TEXT__;

const file = FileManager.local(), CACHE = file.joinPath(file.documentsDirectory(), 'cambio-widget.json');
async function load() {
  try {
    const r = new Request(URL_ + '/api/widget'); r.timeoutInterval = 15; if (KEY) r.headers = { 'X-Cambio-Widget': KEY };
    const d = await r.loadJSON(); if (!d || !Array.isArray(d.accounts)) throw new Error('dane');
    file.writeString(CACHE, JSON.stringify(d)); return d;
  } catch (e) {
    // Bez polaczenia zostaja ostatnie dane, z godzina odczytu.
    try { return Object.assign(JSON.parse(file.readString(CACHE)), { old: true }); } catch (x) { return null; }
  }
}

const d = await load();
// Wyglad ustawiasz w panelu: Ustawienia, Widgety. Zmiany przychodza razem z danymi, bez ponownego wklejania kodu.
const LOOK = (d && d.look) || {}, hex = (h, or) => /^#[0-9a-f]{6}$/i.test(h || '') ? h : or;
async function photo() {
  if (LOOK.bg !== 'photo' || !/^[0-9a-f]{16}$/.test(LOOK.photo || '')) return null;
  const p = file.joinPath(file.documentsDirectory(), 'cambio-' + LOOK.photo + '.jpg');
  try {
    if (file.fileExists(p)) return file.readImage(p);
    const r = new Request(URL_ + '/api/widget-photo'); r.timeoutInterval = 15; if (KEY) r.headers = { 'X-Cambio-Widget': KEY };
    const i = await r.loadImage(); if (!i || !i.size.width) return null; file.writeImage(p, i); return i;
  } catch (e) { return null; }
}
const PHOTO = await photo();
const own = LOOK.bg === 'color' ? hex(LOOK.color, '#1c1c1e') : '', lum = h => [1, 3, 5].reduce((s, i, k) => s + parseInt(h.slice(i, i + 2), 16) * [0.299, 0.587, 0.114][k], 0) / 255;
const light = !PHOTO && (own ? lum(own) > 0.6 : LOOK.bg === 'light' || (LOOK.bg === 'auto' && !Device.isUsingDarkAppearance()));
// Zapis '#kolor/0.3' to kolor z przezroczystoscia.
const C = light ? { bg: own || '#ffffff', t1: '#1c1c1e', t2: own ? '#000000/0.6' : '#6c6c72', track: '#000000/0.13', good: '#1E8A4B', warn: '#B86E00', crit: '#D70015' }
  : { bg: own || '#1c1c1e', t1: own || PHOTO ? '#ffffff' : '#f5f5f7', t2: own || PHOTO ? '#ffffff/0.75' : '#a1a1a8', track: own || PHOTO ? '#ffffff/0.25' : '#3a3a3d', good: '#30D158', warn: '#F5A524', crit: '#FF5A4F' };
const ACC = hex(LOOK.bar, '#D97757');
const T = d ? d.t : {};
const col = h => { const [x, a] = h.split('/'); return new Color(x, a ? Number(a) : 1); };
const reset = x => x && x.r && x.r <= Date.now();
const val = x => !x ? null : reset(x) ? 0 : x.p;
const tint = p => p >= 85 ? C.crit : ACC;
const two = n => String(n).padStart(2, '0'), hm = t => two(t.getHours()) + ':' + two(t.getMinutes());
function when(x) {
  if (!x || !x.r) return ''; if (reset(x)) return T.reset;
  const t = new Date(x.r); return T.until + ' ' + (x.r - Date.now() < 864e5 ? '' : t.toLocaleDateString(d.lang, { weekday: 'short' }) + ' ') + hm(t);
}
function num(n) { return n >= 1e9 ? (n / 1e9).toFixed(2) + ' ' + T.b : n >= 1e6 ? (n / 1e6).toFixed(1) + ' ' + T.m : n >= 1e3 ? Math.round(n / 1e3) + ' ' + T.k : String(n); }

// Wymiary zaleza od telefonu: szerokosc ekranu -> bok malego i szerokosc sredniego widgetu.
function sizes() {
  const s = Device.screenSize(), w = Math.min(s.width, s.height);
  for (const [min, a, b] of [[428, 170, 364], [414, 169, 360], [390, 158, 338], [375, 148, 321], [0, 141, 292]]) if (w >= min) return { small: a, wide: b };
}
function text(s, t, size, color, bold) {
  const x = s.addText(String(t)); x.font = bold ? Font.semiboldSystemFont(size) : Font.systemFont(size); x.textColor = col(color); x.lineLimit = 1; x.minimumScaleFactor = 0.7; return x;
}
function row(s, w, h) { const r = s.addStack(); r.layoutHorizontally(); r.centerAlignContent(); if (w) r.size = new Size(w, h || 0); return r; }
function dot(s, color) { const x = s.addStack(); x.size = new Size(7, 7); x.cornerRadius = 3.5; x.backgroundColor = col(color); s.addSpacer(6); }
function bar(s, p, w) {
  const o = s.addStack(); o.layoutHorizontally(); o.size = new Size(w, 5); o.cornerRadius = 2.5; o.backgroundColor = col(C.track);
  const i = o.addStack(); i.size = new Size(Math.max(p ? 4 : 0.1, w * Math.min(100, p || 0) / 100), 5); i.cornerRadius = 2.5; i.backgroundColor = col(p ? tint(p) : '#000000/0'); o.addSpacer();
}
function ring(p, side) {
  const c = new DrawContext(), k = side * 0.1, r = (side - k) / 2; c.size = new Size(side, side); c.opaque = false; c.respectScreenScale = true;
  const arc = (to, color) => { c.setFillColor(col(color)); for (let a = 0; a <= to; a += 1.5) { const q = (a - 90) * Math.PI / 180; c.fillEllipse(new Rect(side / 2 + r * Math.cos(q) - k / 2, side / 2 + r * Math.sin(q) - k / 2, k, k)); } };
  c.setStrokeColor(col(C.track)); c.setLineWidth(k); c.strokeEllipse(new Rect(k / 2, k / 2, side - k, side - k)); if (p) arc(360 * Math.min(100, p) / 100, tint(p));
  c.setTextAlignedCenter(); c.setFont(Font.boldSystemFont(side * 0.27)); c.setTextColor(col(C.t1)); c.drawTextInRect(p === null ? '–' : p + '%', new Rect(0, side * 0.335, side, side * 0.36));
  return c.getImage();
}
function stamp(s) { if (d.old || Date.now() - d.at > 12 * 60000) text(s, T.state + ' ' + hm(new Date(d.at)), 10, C.warn); }

// Maly: uzywane konto z pierscieniem limitu 5 godzin.
function small(w) {
  const S = sizes().small, a = d.accounts[0]; w.setPadding(13, 13, 12, 13);
  const h = row(w); dot(h, a.on ? C.good : C.track); text(h, a.n, 13, C.t1, true); w.addSpacer();
  const m = row(w); m.addSpacer(); const side = Math.round(S * 0.46), g = m.addImage(ring(val(a.f), side)); g.imageSize = new Size(side, side); m.addSpacer(); w.addSpacer();
  const x = row(w); text(x, T.five, 11, C.t2); x.addSpacer(); text(x, when(a.f), 11, C.t2);
  w.addSpacer(2); const y = row(w); if (d.old) stamp(y); else { text(y, T.week, 11, C.t2); y.addSpacer(); text(y, val(a.s) === null ? '–' : val(a.s) + '%', 11, C.t1, true); }
}
// Wiersz konta: nazwa i dwa paski limitow. Uzywaja go sredni i duzy.
function account(w, a, W) {
  const n = Math.round(W * 0.36), b = Math.round((W - n) / 2) - 12, r = row(w);
  const l = r.addStack(); l.layoutVertically(); l.size = new Size(n, 30); const t = row(l); if (a.on) dot(t, C.good); text(t, a.n, 13, C.t1, true); t.addSpacer();
  const u = row(l); text(u, when(a.f) || when(a.s) || ' ', 10, C.t2); u.addSpacer();
  for (const x of [a.f, a.s]) { r.addSpacer(12); const v = r.addStack(); v.layoutVertically(); v.size = new Size(b, 30); const q = val(x); const z = row(v); text(z, q === null ? '–' : q + '%', 13, q >= 85 ? C.crit : C.t1, true); z.addSpacer(); v.addSpacer(4); bar(v, q, b); }
}
function heads(w, W, title) {
  const n = Math.round(W * 0.36), b = Math.round((W - n) / 2) - 12, r = row(w);
  const l = row(r, n, 14); text(l, title, 11, C.t2, true); l.addSpacer();
  for (const t of [T.five, T.week]) { r.addSpacer(12); const v = row(r, b, 14); text(v, t, 11, C.t2); v.addSpacer(); }
}
// Sredni: wszystkie konta obok siebie.
function medium(w) {
  const W = sizes().wide - 32; w.setPadding(13, 16, 12, 16);
  heads(w, W, T.accounts); const l = d.accounts.concat(d.agents).slice(0, 3);
  for (const a of l) { w.addSpacer(l.length > 2 ? 5 : 9); account(w, a, W); }
  w.addSpacer(); if (l.length < 3) stamp(row(w));
}
// Duzy: pracujace czaty, konta i tokeny.
function large(w) {
  const W = sizes().wide - 32; w.setPadding(16, 16, 14, 16);
  const h = row(w); text(h, T.work, 11, C.t2, true); h.addSpacer(); stamp(h);
  const l = d.work.slice(0, 3);
  if (!l.length) { w.addSpacer(8); text(w, T.idle, 13, C.t2); }
  for (const c of l) {
    w.addSpacer(7); const r = row(w); dot(r, c.w ? C.warn : C.good); const x = r.addStack(); x.layoutVertically(); text(x, c.n, 13, C.t1, true); text(x, c.a, 11, C.t2);
    r.addSpacer(); text(r, T.since + ' ' + hm(new Date(c.s)), 11, C.t2);
  }
  w.addSpacer(); heads(w, W, T.accounts);
  for (const a of d.accounts.concat(d.agents).slice(0, l.length > 2 ? 3 : 4)) { w.addSpacer(7); account(w, a, W); }
  w.addSpacer(); const f = row(w), key = t => t.getFullYear() + '-' + two(t.getMonth() + 1) + '-' + two(t.getDate());
  let week = 0; for (let i = 0; i < 7; i++) { const t = new Date(); t.setDate(t.getDate() - i); week += d.days[key(t)] || 0; }
  text(f, T.today, 12, C.t2); f.addSpacer(5); text(f, num(d.days[key(new Date())] || 0), 12, C.t1, true); f.addSpacer(); text(f, T.days7, 12, C.t2); f.addSpacer(5); text(f, num(week), 12, C.t1, true);
}

// Zdjecie przyciete do ksztaltu widgetu i przyciemnione, zeby tekst byl czytelny.
function cover(kind) {
  const s = sizes(), W = kind === 'small' ? s.small : s.wide, H = kind === 'large' ? Math.round(s.wide * 1.05) : s.small, i = PHOTO.size, k = Math.max(W / i.width, H / i.height), c = new DrawContext();
  c.size = new Size(W, H); c.opaque = true; c.respectScreenScale = true; c.drawImageInRect(PHOTO, new Rect((W - i.width * k) / 2, (H - i.height * k) / 2, i.width * k, i.height * k));
  c.setFillColor(new Color('#000000', LOOK.dim >= 0 ? LOOK.dim : 0.45)); c.fillRect(new Rect(0, 0, W, H)); return c.getImage();
}
const VIEWS = { small, medium, large };
function build(kind) {
  const w = new ListWidget(); w.setPadding(14, 16, 14, 16); w.backgroundColor = col(C.bg); if (PHOTO) w.backgroundImage = cover(kind); w.url = URL_ + '/';
  if (!d || !d.accounts.length) { const t = w.addText(d ? OFF.empty : OFF.offline); t.font = Font.systemFont(13); t.textColor = col(C.t1); t.minimumScaleFactor = 0.7; w.refreshAfterDate = new Date(Date.now() + 5 * 60000); return w; }
  VIEWS[kind](w);
  // iOS sam decyduje o chwili odswiezenia. Prosze o nia za 10 minut albo zaraz po odnowieniu limitu.
  const soon = d.accounts.flatMap(a => [a.f, a.s]).filter(x => x && x.r > Date.now()).map(x => x.r + 5000);
  w.refreshAfterDate = new Date(Math.min(Date.now() + 10 * 60000, ...soon)); return w;
}
if (config.runsInWidget) Script.setWidget(build(VIEWS[config.widgetFamily] ? config.widgetFamily : config.widgetFamily === 'extraLarge' ? 'large' : 'small'));
else {
  const a = new Alert(); a.title = 'Cambio'; a.message = OFF.pick; for (const t of OFF.sizes) a.addAction(t); a.addCancelAction(OFF.close);
  const i = await a.presentSheet();
  if (i === 0) await build('small').presentSmall(); else if (i === 1) await build('medium').presentMedium(); else if (i === 2) await build('large').presentLarge();
}
Script.complete();
