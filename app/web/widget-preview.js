// Podglad widgetu w panelu: uruchamia prawdziwy kod widgetu, a zamiast Scriptable rysuje zwyklymi elementami strony.
const css = (e, o) => Object.assign(e.style, o), SIZE = { small: [158, 158], medium: [338, 158], large: [338, 354] };
class Color { constructor(h, a = 1) { if (!/^#[0-9a-f]{6}$/i.test(h)) throw new Error('kolor ' + h); this.h = h + Math.round(a * 255).toString(16).padStart(2, '0'); } }
class Size { constructor(w, h) { this.width = w; this.height = h; } } class Rect { constructor(x, y, w, h) { Object.assign(this, { x, y, w, h }); } }
const Font = { systemFont: s => ({ s, w: 400 }), semiboldSystemFont: s => ({ s, w: 600 }), boldSystemFont: s => ({ s, w: 700 }) };
class Stack {
  constructor(e) { this.e = e; css(e, { display: 'flex', flexDirection: 'row', minWidth: 0, flexShrink: 0 }); }
  addStack() { return new Stack(this.e.appendChild(document.createElement('div'))); }
  addText(t) { const e = this.e.appendChild(document.createElement('span')); e.textContent = t; e.className = 'tx'; css(e, { overflow: 'hidden', textOverflow: 'ellipsis', minWidth: 0, flexShrink: 1, padding: '3px 0', margin: '-3px 0' }); return { set font(f) { css(e, { fontSize: f.s + 'px', fontWeight: f.w, lineHeight: 1.22 }); }, set textColor(c) { e.style.color = c.h; }, set lineLimit(n) { e.style.whiteSpace = 'nowrap'; }, set minimumScaleFactor(n) { } }; }
  addSpacer(n) { css(this.e.appendChild(document.createElement('i')), n === undefined ? { flex: '1 1 0' } : { flex: '0 0 ' + n + 'px' }); }
  addImage(i) { const e = this.e.appendChild(i.cloneNode()); e.getContext('2d').drawImage(i, 0, 0); return { set imageSize(s) { css(e, { width: s.width + 'px', height: s.height + 'px' }); } }; }
  layoutHorizontally() { this.e.style.flexDirection = 'row'; } layoutVertically() { this.e.style.flexDirection = 'column'; } centerAlignContent() { this.e.style.alignItems = 'center'; }
  set size(s) { css(this.e, { width: s.width ? s.width + 'px' : '', height: s.height ? s.height + 'px' : '' }); } set cornerRadius(r) { css(this.e, { borderRadius: r + 'px', overflow: 'hidden' }); } set backgroundColor(c) { this.e.style.backgroundColor = c.h; }
  set backgroundImage(i) { css(this.e, { backgroundImage: 'url(' + i.toDataURL('image/jpeg', .85) + ')', backgroundSize: 'cover', backgroundPosition: 'center' }); }
  setPadding(t, l, b, r) { this.e.style.padding = [t, r, b, l].map(x => x + 'px').join(' '); }
}
class ListWidget extends Stack { constructor() { super(document.createElement('div')); css(this.e, { flexDirection: 'column', boxSizing: 'border-box', borderRadius: '22px', overflow: 'hidden', textAlign: 'left' }); } }
class DrawContext {
  set size(s) { this.c = document.createElement('canvas'); this.c.width = s.width * 3; this.c.height = s.height * 3; this.g = this.c.getContext('2d'); this.g.scale(3, 3); }
  setFillColor(c) { this.g.fillStyle = c.h; } setStrokeColor(c) { this.g.strokeStyle = c.h; } setLineWidth(n) { this.g.lineWidth = n; } round(r) { this.g.beginPath(); this.g.ellipse(r.x + r.w / 2, r.y + r.h / 2, r.w / 2, r.h / 2, 0, 0, 7); }
  fillEllipse(r) { this.round(r); this.g.fill(); } strokeEllipse(r) { this.round(r); this.g.stroke(); } fillRect(r) { this.g.fillRect(r.x, r.y, r.w, r.h); } drawImageInRect(i, r) { this.g.drawImage(i.el, r.x, r.y, r.w, r.h); }
  setTextAlignedCenter() { this.g.textAlign = 'center'; } setFont(f) { this.g.font = f.w + ' ' + f.s + 'px system-ui'; } setTextColor(c) { this.tc = c.h; } drawTextInRect(t, r) { this.g.fillStyle = this.tc; this.g.textBaseline = 'top'; this.g.fillText(t, r.x + r.w / 2, r.y + r.h * .08); } getImage() { return this.c; }
}
class Request {
  constructor(u) { this.u = new URL(new URL(u).pathname, location.href).href; }
  async loadJSON() { return (await fetch(this.u, { headers: this.headers || {} })).json(); }
  async loadImage() { const r = await fetch(this.u, { headers: this.headers || {} }); if (!r.ok) return null; const el = await createImageBitmap(await r.blob()); return { el, size: { width: el.width, height: el.height } }; }
}
const store = globalThis.widgetStore || {}, FileManager = { local: () => ({ documentsDirectory: () => '', joinPath: (a, b) => a + '/' + b, fileExists: f => f in store, writeString: (f, s) => { store[f] = s; }, readString: f => store[f], writeImage: (f, i) => { store[f] = i; }, readImage: f => store[f] }) };
const Device = { screenSize: () => new Size(390, 844), isUsingDarkAppearance: () => matchMedia('(prefers-color-scheme:dark)').matches };
export async function view(kind) {
  let out; const config = { runsInWidget: true, widgetFamily: kind }, Script = { setWidget: w => { out = w.e; }, complete() { } };
  await (async () => {
/*KOD*/
  })();
  css(out, { width: SIZE[kind][0] + 'px', height: SIZE[kind][1] + 'px' }); return out;
}
