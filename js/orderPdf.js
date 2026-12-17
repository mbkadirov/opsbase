// Builds the supply order PDF (a table with the same columns as the Wegmans order guide).
// Fonts (Liberation Sans) go inside the file and it is saved in the older, plain layout: some mail previews
// show an empty page otherwise.
let parts = null;
const load = async () => {
  const font = async (n) => { const r = await fetch(`/fonts/order-${n}.ttf`); if (!r.ok) throw new Error('font'); return r.arrayBuffer(); };
  // vendor/pdf.js = pdf-lib 1.17.1 + @pdf-lib/fontkit 1.1.1, bundled
  const [lib, regular, bold] = await Promise.all([import('./vendor/pdf.js'), font('Regular'), font('Bold')]);
  return { ...lib, regular, bold };
};
export const loadPdf = () => (parts ||= load().catch((e) => { parts = null; throw e; }));

// o: { id, place, items, note, date, test } → PDF file
export async function orderPdf(o) {
  const { PDFDocument, rgb, fontkit, regular, bold: boldFile } = await loadPdf();
  const doc = await PDFDocument.create();
  doc.registerFontkit(fontkit);
  doc.setTitle(`Floor Care Supply Order ${o.id}`);
  const reg = await doc.embedFont(regular, { subset: false });
  const bold = await doc.embedFont(boldFile, { subset: false });
  const known = new Set(reg.getCharacterSet());
  const clean = (t) => [...String(t).replace(/[\r\n\t]+/g, ' ')].map((c) => (known.has(c.codePointAt(0)) ? c : '?')).join('');
  const wrap = (t, w, size) => {
    const out = []; let line = '';
    for (let word of clean(t).split(' ')) {
      while (reg.widthOfTextAtSize(word, size) > w) { // one very long word
        let n = word.length; while (n > 1 && reg.widthOfTextAtSize(word.slice(0, n), size) > w) n--;
        if (line) { out.push(line); line = ''; }
        out.push(word.slice(0, n)); word = word.slice(n);
      }
      const next = line ? `${line} ${word}` : word;
      if (reg.widthOfTextAtSize(next, size) > w) { out.push(line); line = word; } else line = next;
    }
    if (line) out.push(line);
    return out.length ? out : [''];
  };

  const L = 44, W = 704, dark = rgb(.13, .13, .13), grey = rgb(.6, .6, .6);
  const cols = [['UOM', 76], ['Supplier', 126], ['Supplier Part/CAO Number', 168], ['Description', 246], ['QTY. Needed', 88]];
  const qw = cols[4][1], qx = L + W - qw;
  let page, y;
  const newPage = (top) => {
    page = doc.addPage([792, 612]); y = 612 - top;
    // One name per font per page; the library would otherwise add a new one for every line of text.
    const keys = new Map(), make = page.node.newFontDictionary.bind(page.node);
    page.node.newFontDictionary = (name, ref) => { const k = String(ref); if (!keys.has(k)) keys.set(k, make(name, ref)); return keys.get(k); };
  };
  const header = () => {
    page.drawRectangle({ x: L, y: y - 24, width: W, height: 24, color: dark });
    let x = L; for (const [t, w] of cols) { page.drawText(t, { x: x + 7, y: y - 16, size: 11, font: bold, color: rgb(1, 1, 1) }); x += w; }
    y -= 24;
  };
  newPage(60);
  if (o.test) { page.drawText('TEST ONLY. Please do not order anything.', { x: L, y, size: 14, font: bold }); y -= 28; }
  page.drawText('Floor Care Supply Order', { x: L, y, size: 20, font: bold }); y -= 28;
  page.drawText(clean(o.place), { x: L, y, size: 14, font: bold }); y -= 20;
  page.drawText(clean(`Date: ${o.date}   |   Order ${o.id}   |   Requested by: CSG Inc. Floor Care`), { x: L, y, size: 11, font: reg }); y -= 20;
  header();
  for (const i of o.items) {
    const cells = [i.uom || '-', i.supplier || '-', i.part || '-', i.name].map((t, n) => wrap(t, cols[n][1] - 14, 11));
    const h = Math.max(...cells.map((c) => c.length)) * 14 + 11;
    if (y - h < 50) { newPage(54); header(); }
    let x = L;
    cells.forEach((lines, n) => {
      page.drawRectangle({ x, y: y - h, width: cols[n][1], height: h, borderColor: grey, borderWidth: .5 });
      lines.forEach((t, k) => page.drawText(t, { x: x + 7, y: y - 17 - k * 14, size: 11, font: reg }));
      x += cols[n][1];
    });
    page.drawRectangle({ x: qx, y: y - h, width: qw, height: h, borderColor: grey, borderWidth: .5 });
    const q = String(i.qty);
    page.drawText(q, { x: qx + (qw - bold.widthOfTextAtSize(q, 12)) / 2, y: y - 17, size: 12, font: bold });
    y -= h;
  }
  const note = o.note ? wrap(`Note: ${o.note}`, W, 11) : [];
  if (note.length && y - 24 - note.length * 15 < 36) newPage(54); else y -= 24;
  for (const t of note) { page.drawText(t, { x: L, y, size: 11, font: reg }); y -= 15; }
  return new Blob([await doc.save({ useObjectStreams: false })], { type: 'application/pdf' });
}
