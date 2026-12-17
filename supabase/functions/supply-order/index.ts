// CSMD supply-order — an admin approves a supply order; this emails the list + PDF to the store's receiver.
//
// Supabase → Edge Functions → Deploy a new function → Via Editor → name it "supply-order" → paste this file → Deploy.
// Then turn OFF "Verify JWT" for it (this function checks the signed-in admin itself), and add these secrets:
//   RESEND_API_KEY   from resend.com, after csginc.com is verified there
//   ORDER_FROM       CSG Floor Care <orders@csginc.com>
//   ORDER_REPLY_TO   where receivers' replies go
//   ORDER_TEST_TO    who gets the test emails. Leave out to send them to the admin who approved the order.
//   ORDERS_LIVE      leave out while testing. Until it is exactly  yes  every email goes
//                    to ORDER_TEST_TO, never to a store.
// (SUPABASE_URL and SUPABASE_SERVICE_ROLE_KEY are provided automatically.)

import { createClient } from 'npm:@supabase/supabase-js@2.45.4';
import { PDFDocument, StandardFonts, rgb } from 'npm:pdf-lib@1.17.1';

type Item = { name: string; eam?: string; op_supp?: string; part?: string; supplier?: string; uom?: string; qty: number };
type Order = { id: number; store_id: string; items: Item[]; note: string; created_at: string };
type Store = { name: string; address: string | null };

const env = (k: string) => (Deno.env.get(k) ?? '').trim();
const db = createClient(env('SUPABASE_URL'), env('SUPABASE_SERVICE_ROLE_KEY'), { auth: { persistSession: false } });

const CORS = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS'
};
const json = (body: unknown, status = 200) => new Response(JSON.stringify(body), { status, headers: { ...CORS, 'Content-Type': 'application/json' } });
const esc = (s: string) => s.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;');
const day = (iso: string) => new Date(iso).toLocaleDateString('en-CA', { timeZone: 'America/New_York' });
const longDay = (iso: string) => new Date(iso).toLocaleDateString('en-US', { timeZone: 'America/New_York', month: 'long', day: 'numeric', year: 'numeric' });
// "3900 W Tilghman St, Allentown, PA 18104" → "Allentown, PA"
const town = (a: string | null) => { const m = (a ?? '').match(/,\s*([^,]+),\s*([A-Z]{2})\b[^,]*$/); return m ? `${m[1].trim()}, ${m[2]}` : a ?? ''; };
const TEST_LINE = 'This is a test of the CSMD ordering app. Please do not order anything.';
const total = (items: Item[]) => items.reduce((n, i) => n + i.qty, 0);

async function orderPdf(o: Order, s: Store): Promise<string> {
  const doc = await PDFDocument.create();
  const when = new Date(o.created_at);
  doc.setCreationDate(when); doc.setModificationDate(when); // same order → same file, so a retry is recognised as a repeat
  doc.setTitle(`Floor Care Supply Order - ${s.name}`);
  const reg = await doc.embedFont(StandardFonts.Helvetica);
  const bold = await doc.embedFont(StandardFonts.HelveticaBold);
  const known = new Set(reg.getCharacterSet());
  const clean = (t: string) => [...String(t).replace(/[\r\n\t]+/g, ' ')].map((c) => (known.has(c.codePointAt(0)!) ? c : '?')).join('');
  const wrap = (t: string, w: number, size: number) => {
    const out: string[] = []; let line = '';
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
  const cols = [{ t: 'EAM #', w: 56 }, { t: 'Thru Op. Supp.', w: 92 }, { t: 'UOM', w: 66 }, { t: 'Supplier', w: 112 }, { t: 'Supplier Part / CAO #', w: 138 }, { t: 'Description', w: 196 }, { t: 'Qty', w: 44 }];
  const qw = cols[cols.length - 1].w;
  let page = doc.addPage([792, 612]); let y = 612 - 60;
  const header = () => {
    page.drawRectangle({ x: L, y: y - 22, width: W, height: 22, color: dark });
    let x = L; for (const c of cols) { page.drawText(c.t, { x: x + 6, y: y - 15, size: 10, font: bold, color: rgb(1, 1, 1) }); x += c.w; }
    y -= 22;
  };
  page.drawText('Floor Care Supply Order', { x: L, y, size: 20, font: bold }); y -= 28;
  page.drawText(clean(`${s.name}${town(s.address) ? ', ' + town(s.address) : ''}`), { x: L, y, size: 14, font: bold }); y -= 20;
  page.drawText(`Date: ${longDay(o.created_at)}   |   Order ${o.id}   |   Requested by: CSG Inc. Floor Care`, { x: L, y, size: 11, font: reg }); y -= 20;
  header();
  for (const i of o.items) {
    const cells = [i.eam || '-', i.op_supp || '-', i.uom || '-', i.supplier || '-', i.part || '-', i.name].map((t, n) => wrap(t, cols[n].w - 12, 11));
    const h = Math.max(...cells.map((c) => c.length)) * 14 + 10;
    if (y - h < 60) { page = doc.addPage([792, 612]); y = 612 - 54; header(); }
    let x = L;
    cells.forEach((lines, n) => {
      page.drawRectangle({ x, y: y - h, width: cols[n].w, height: h, borderColor: grey, borderWidth: .5 });
      lines.forEach((t, k) => page.drawText(t, { x: x + 6, y: y - 16 - k * 14, size: 11, font: reg }));
      x += cols[n].w;
    });
    page.drawRectangle({ x, y: y - h, width: qw, height: h, borderColor: grey, borderWidth: .5 });
    const q = String(i.qty);
    page.drawText(q, { x: x + (qw - bold.widthOfTextAtSize(q, 12)) / 2, y: y - 16, size: 12, font: bold });
    y -= h;
  }
  const noteLines = o.note ? wrap(`Note: ${o.note}`, W, 11) : [];
  if (y - 30 - noteLines.length * 15 < 40) { page = doc.addPage([792, 612]); y = 612 - 54; }
  const sum = String(total(o.items));
  page.drawText('Total items', { x: L + 470, y: y - 18, size: 11, font: bold });
  page.drawText(sum, { x: L + W - qw + (qw - bold.widthOfTextAtSize(sum, 12)) / 2, y: y - 18, size: 12, font: bold });
  y -= 44;
  for (const t of noteLines) { page.drawText(t, { x: L, y, size: 11, font: reg }); y -= 15; }
  return doc.saveAsBase64();
}

function orderEmail(o: Order, s: Store, receiver: string) {
  const place = `${s.name}${town(s.address) ? ', ' + town(s.address) : ''}`;
  const hello = `Hello${receiver ? ' ' + receiver : ''},`;
  const ask = `Could you please order the floor care supplies below for our overnight crew at ${place}? The same list is attached as a PDF.`;
  const check = 'If any of this is already on order, or a quantity looks wrong for your store, please reply before placing it and we will fix the list.';
  const td = 'style="padding:8px 10px;border:1px solid #bbb;text-align:left;vertical-align:top"';
  const rows = o.items.map((i) => `<tr><td ${td}><b>${i.qty}</b></td><td ${td}>${esc(i.name)}</td><td ${td}>${esc(i.eam || '-')}</td><td ${td}>${esc(i.part || '-')}</td><td ${td}>${esc(i.supplier || '-')}${i.op_supp === 'Yes' ? '<br>Order thru Op. Supp.' : ''}</td><td ${td}>${esc(i.uom || '-')}</td></tr>`).join('');
  return {
    subject: `Floor care supply order: ${place}`.replace(/[\r\n]+/g, ' '),
    html: `<div style="font-family:Arial,sans-serif;font-size:15px;line-height:1.5;color:#1a1a1a"><p>${esc(hello)}</p><p>${esc(ask)}</p>
<table style="border-collapse:collapse;font-size:15px"><tr><th ${td}>Qty</th><th ${td}>Item</th><th ${td}>EAM #</th><th ${td}>Part / CAO #</th><th ${td}>Supplier</th><th ${td}>Unit</th></tr>${rows}</table>
${o.note ? `<p><b>Note:</b> ${esc(o.note)}</p>` : ''}<p>${esc(check)}</p><p>Thank you,<br>CSG Inc. Floor Care<br>Order ${o.id}</p></div>`,
    text: [hello, '', ask, '', ...o.items.map((i) => `${i.qty} x ${i.name}${[i.eam && `EAM ${i.eam}`, i.part && `Part/CAO ${i.part}`, i.supplier, i.uom, i.op_supp === 'Yes' && 'Order thru Op. Supp.'].filter(Boolean).map((t) => `, ${t}`).join('')}`),
      ...(o.note ? ['', `Note: ${o.note}`] : []), '', check, '', 'Thank you,', 'CSG Inc. Floor Care', `Order ${o.id}`].join('\n')
  };
}

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response(null, { headers: CORS });
  if (req.method !== 'POST') return json({ ok: false, error: 'Use CSMD to send orders.' }, 405);

  // Only a signed-in admin can send.
  const token = (req.headers.get('Authorization') ?? '').replace(/^Bearer\s+/i, '');
  const { data: who } = token ? await db.auth.getUser(token) : { data: null };
  if (!who?.user) return json({ ok: false, error: 'Sign in again, then retry.' }, 401);
  const { data: me } = await db.from('profiles').select('role, full_name, email').eq('id', who.user.id).maybeSingle();
  if (me?.role !== 'admin') return json({ ok: false, error: 'Only an admin can approve orders.' }, 403);

  const id = Number((await req.json().catch(() => ({}))).order_id);
  if (!Number.isSafeInteger(id) || id < 1) return json({ ok: false, error: 'Order missing.' }, 400);
  if (!env('RESEND_API_KEY') || !env('ORDER_FROM')) return json({ ok: false, error: 'Order email is not set up yet.' });

  const live = env('ORDERS_LIVE') === 'yes';
  const { data: before } = await db.from('supply_orders').select('store_id').eq('id', id).maybeSingle();
  if (!before) return json({ ok: false, error: 'Order not found.' });
  const [{ data: store }, { data: rec }] = await Promise.all([
    db.from('stores').select('name, address').eq('id', before.store_id).single(),
    db.from('store_receivers').select('name, emails').eq('store_id', before.store_id).maybeSingle()
  ]);
  const testTo = env('ORDER_TEST_TO').split(/[,;\s]+/).filter(Boolean);
  const to: string[] = live ? rec?.emails ?? [] : testTo.length ? testTo : [me.email ?? who.user.email!];
  if (!store || !to.length) return json({ ok: false, error: "Add the receiver's email for this store first." });

  // Take the order so two taps (or two admins) can't send it twice. One stuck for 5 minutes can be taken again.
  const stale = new Date(Date.now() - 5 * 60_000).toISOString();
  const { data: took } = await db.from('supply_orders')
    .update({ status: 'sending', error: null, reviewed_by_name: me.full_name || me.email, reviewed_at: new Date().toISOString() })
    .eq('id', id).or(`status.in.(pending,failed),and(status.eq.sending,reviewed_at.lt.${stale})`).select('*');
  const o = took?.[0] as Order | undefined;
  if (!o) return json({ ok: false, error: 'This order was already handled.' });

  let error = '';
  try {
    const mail = orderEmail(o, store, rec?.name ?? '');
    const r = await fetch('https://api.resend.com/emails', {
      method: 'POST',
      // The same order sent twice within a day is ignored by the email service.
      headers: { Authorization: `Bearer ${env('RESEND_API_KEY')}`, 'Content-Type': 'application/json', 'Idempotency-Key': `csmd-supply-${live ? 'live' : 'test'}-${o.id}` },
      body: JSON.stringify({
        from: env('ORDER_FROM'), to, ...(env('ORDER_REPLY_TO') ? { reply_to: env('ORDER_REPLY_TO') } : {}),
        subject: live ? mail.subject : `[TEST] ${mail.subject}`,
        html: live ? mail.html : `<p style="font-family:Arial,sans-serif;font-size:15px"><b>${TEST_LINE}</b></p>${mail.html}`,
        text: live ? mail.text : `${TEST_LINE}\n\n${mail.text}`,
        attachments: [{ filename: `${store.name.replace(/[^A-Za-z0-9]+/g, '_')}_Floor_Care_Order_${day(o.created_at)}.pdf`, content: await orderPdf(o, store) }]
      }),
      signal: AbortSignal.timeout(20_000)
    });
    if (!r.ok) error = `Email service said: ${(await r.json().catch(() => ({})))?.message ?? r.status}`;
  } catch (e) {
    console.error('supply order failed', id, String(e));
    error = "Couldn't reach the email service.";
  }
  if (error) {
    await db.from('supply_orders').update({ status: 'failed', error: error.slice(0, 300) }).eq('id', id);
    return json({ ok: false, error });
  }
  await db.from('supply_orders').update({ status: 'sent', sent_to: to, sent_at: new Date().toISOString(), is_test: !live }).eq('id', id);
  return json({ ok: true, test: !live, to });
});
