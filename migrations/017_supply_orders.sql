-- CSMD: supply orders. A supervisor enters what a store needs, an admin approves it,
-- and Outlook opens on the admin's phone or computer with the email to the store's receiver filled in.
-- Run AFTER 016. Paste all in Supabase → SQL Editor, nothing highlighted, Run. Safe to run again.

-- ── What can be ordered ───────────────────────────────────────────────
create table if not exists public.supply_items (
  id         bigserial primary key,
  account    text not null default 'Wegmans',
  name       text not null,
  part       text not null default '',
  supplier   text not null default '',
  uom        text not null default 'Each',
  sort       int not null default 100,
  active     boolean not null default true
);
alter table public.supply_items add column if not exists eam text not null default '';
alter table public.supply_items add column if not exists op_supp text not null default '';  -- "Order thru Op. Supp." on the guide
alter table public.supply_items add column if not exists category text not null default 'Other';
alter table public.supply_items drop constraint if exists supply_items_account_name_key;
update public.supply_items set part = '208095501/413974CAO' where account = 'Wegmans' and part = '413974';
create unique index if not exists supply_items_part_idx on public.supply_items(account, part) where part <> '';

-- All 57 items on the 2026 Wegmans Floor Care Order Guide. Codes are exactly as printed on the guide.
-- Running this again puts these back to the guide, but keeps items you turned off (active = false) off.
insert into public.supply_items (account, name, eam, part, supplier, uom, op_supp, category, sort) values
  ('Wegmans', 'Freezer cleaner', '100855', '16900356/130969CAO', 'Bunzl', '4/1 Gal', '', 'Chemicals', 104),
  ('Wegmans', 'Stripper, foam, heavy duty, baseboard, 12/18 oz cans', '', 'B2270174/586680', 'Bunzl', '4-1 Gal', '', 'Chemicals', 105),
  ('Wegmans', 'Defoamer, 4/1 gal, RMC', '120471', '17600048/870721CAO', 'Bunzl', '4-1 Gal', '', 'Chemicals', 106),
  ('Wegmans', 'EZ Care floor coating, 5 gal bag in box', '246516', '31600568/867845CAO', 'Bunzl', '5 Gal BIB', '', 'Chemicals', 107),
  ('Wegmans', 'EZ Care concentrated floor stripper, 2 gal bag in box', '246519', '31600568/867847CAO', 'Bunzl', '2 Gal BIB', '', 'Chemicals', 108),
  ('Wegmans', 'EZ Care dispenser head', '246520', '685503051/867848CAO', 'Bunzl', 'Each', '', 'Chemicals', 109),
  ('Wegmans', 'Hose kit for dispenser, Trufill, EZ Care, SCJ', '261163', '316002931', 'Bunzl', 'Each', '', 'Chemicals', 110),
  ('Wegmans', 'Trufill neutral floor cleaner (every night floor cleaning)', '', '31600241/867849 CAO', 'Bunzl', '2/Case', '', 'Chemicals', 111),
  ('Wegmans', 'Spic and Span floor cleaner, closed loop (BOH tile and restroom floors)', '', '16902326/591344CAO', 'Bunzl', '3/Case', '', 'Chemicals', 112),
  ('Wegmans', 'Stainless steel cleaner', '', 'C5740002/591289CAO', 'Bunzl', '4/Case', '', 'Chemicals', 113),
  ('Wegmans', '24" Aqua ultra high speed burnishing pad', '', '66557528/413949CAO', 'Bunzl', '5/Case', '', 'Floor pads', 215),
  ('Wegmans', '27" Aqua ultra high speed burnishing pad', '', '66553405/413947CAO', 'Bunzl', '5/Case', '', 'Floor pads', 216),
  ('Wegmans', '27" Natural tan burnishing pad', '246543', '66553401/869107CAO', 'Bunzl', '5/Case', '', 'Floor pads', 217),
  ('Wegmans', '16" Black strip pad', '', '66557216/413932CAO', 'Bunzl', '5/Case', '', 'Floor pads', 218),
  ('Wegmans', '17" Black strip pad', '', '66553665/413923CAO', 'Bunzl', '5/Case', '', 'Floor pads', 219),
  ('Wegmans', '20" Black strip pad', '', '66553662/413915CAO', 'Bunzl', '5/Case', '', 'Floor pads', 220),
  ('Wegmans', '16" EZ Care red daily cleaning heavy duty pad', '246526', '6850301/867855CAO', 'Bunzl', '5/Case', '', 'Floor pads', 221),
  ('Wegmans', '17" EZ Care red daily cleaning heavy duty pad', '246524', '68550303/867853CAO', 'Bunzl', '5/Case', '', 'Floor pads', 222),
  ('Wegmans', '20" EZ Care red daily cleaning heavy duty pad', '246523', '68550302/867852CAO', 'Bunzl', '5/Case', '', 'Floor pads', 223),
  ('Wegmans', '27" EZ Care grey heavy duty pad, VCT conditioner (after stripping, before wax)', '246525', '68550304/867854CAO', 'Bunzl', '5/Case', '', 'Floor pads', 224),
  ('Wegmans', 'Flat mop for waxing', '', '100883', 'Operating Supplies', 'Each', '', 'Mops and equipment', 26),
  ('Wegmans', 'Blue & white cotton loop finish mop', '', '208003621/413964CAO', 'Bunzl', 'Each', '', 'Mops and equipment', 4),
  ('Wegmans', 'Orange cotton loop wet mop, large', '', '208070701/413985CAO', 'Bunzl', 'Each', '', 'Mops and equipment', 3),
  ('Wegmans', 'Orange cotton loop wet mop, medium', '', '208001711/413963CAO', 'Bunzl', 'Each', '', 'Mops and equipment', 29),
  ('Wegmans', 'Green cotton loop wet mop', '', '208001701/413965CAO', 'Bunzl', 'Each', '', 'Mops and equipment', 2),
  ('Wegmans', 'Flat mop replacement, white, 48", 12/case', '109909', '84001511', 'Bunzl', 'Each', '', 'Mops and equipment', 31),
  ('Wegmans', '60" wood mop handle, quick change, with clip', '140199', '208095501/413974CAO', 'Bunzl', 'Each', '', 'Mops and equipment', 32),
  ('Wegmans', 'Wood handle 5 x 36 for dust mop frame', '113025', '1TZER', 'Grainger', 'Each', '', 'Mops and equipment', 33),
  ('Wegmans', 'Fiberglass mop handle', '', '413973', 'Bunzl', 'Each', '', 'Mops and equipment', 1),
  ('Wegmans', 'Mop bucket with wringer', '', '413959', 'Bunzl', 'Each', '', 'Mops and equipment', 35),
  ('Wegmans', 'Dust mop frame, 5 x 18"', '100938', '84000511', 'Bunzl', 'Each', '', 'Mops and equipment', 36),
  ('Wegmans', 'Dust mop frame, 5 x 36"', '113024', '84000541', 'Bunzl', 'Each', '', 'Mops and equipment', 37),
  ('Wegmans', 'Dust mop frame, 5 x 48"', '57782', '84000551', 'Bunzl', 'Each', '', 'Mops and equipment', 38),
  ('Wegmans', 'Dust mop frame, 5 x 60"', '56471', '84001871', 'Bunzl', 'Each', '', 'Mops and equipment', 39),
  ('Wegmans', '48" handle scraper', '52639', '52639', 'Bunzl', 'Each', '', 'Mops and equipment', 40),
  ('Wegmans', 'Scraper blade, replacement, 4 inch', '52640', '52640', 'Operating Supplies', 'Each', 'Yes', 'Mops and equipment', 41),
  ('Wegmans', 'Plastic wet floor sign (yellow)', '', '264187', 'Grainger', 'Each', '', 'Mops and equipment', 42),
  ('Wegmans', '30" caution wet floor pop-up safety cone', '', '100867', 'Bunzl', 'Each', '', 'Mops and equipment', 43),
  ('Wegmans', 'Yellow caution tape', '100970', '100970', 'Operating Supplies', 'Each', 'Yes', 'Mops and equipment', 44),
  ('Wegmans', 'Janitor cart', '49527', '5M880', 'Bunzl', 'Each', '', 'Mops and equipment', 45),
  ('Wegmans', 'Replacement bag, yellow, for Rubbermaid cart EAM # 49527, 4 per case', '163821', '49DR32', 'Bunzl', 'Each', '', 'Mops and equipment', 46),
  ('Wegmans', 'Urinal screen, deodorizing, cucumber melon, 10 per case', '219240', '219240', 'Operating Supplies', '12/Case', 'Yes', 'Restroom', 348),
  ('Wegmans', 'Deodorizer wall cabinet', '168612', '168612', 'Operating Supplies', '12/Case', 'Yes', 'Restroom', 349),
  ('Wegmans', 'Air freshener, deodorizing, cucumber melon', '219239', '219239', 'Operating Supplies', '6/Case', 'Yes', 'Restroom', 350),
  ('Wegmans', 'Bio Break digester, quarts', '', '35740168/612720CAO', 'Bunzl', '12/Case', '', 'Restroom', 351),
  ('Wegmans', 'Scensibles bags, scented, pink, 24 packs per box', '100236', '100236', 'Operating Supplies', 'Case', 'Yes', 'Restroom', 352),
  ('Wegmans', 'Scensibles liner, scented, clear, secure fit handle, 500/case', '262935', '100235', 'Operating Supplies', 'Case', 'No', 'Restroom', 353),
  ('Wegmans', 'Scensibles restroom all-in-one unit, stainless steel', '227607', '100234', 'Scensibles', 'Each', '', 'Restroom', 354),
  ('Wegmans', 'Trigger sprayer, Comet with bleach', '', '261154', 'Operating Supplies', 'Each', '', 'Restroom', 355),
  ('Wegmans', 'Bottle, Comet with bleach', '', '179291', 'Operating Supplies', 'Each', '', 'Restroom', 356),
  ('Wegmans', 'Trigger sprayer, blue Spic and Span', '', '261151', 'Operating Supplies', 'Each', '', 'Restroom', 357),
  ('Wegmans', 'Bottle, Spic and Span', '', '179290', 'Operating Supplies', 'Each', '', 'Restroom', 358),
  ('Wegmans', 'Toilet seat cleaner dispenser, white, 400 ml, 12/case', '100752', '499576', 'Bunzl', 'Each', 'Yes', 'Restroom', 359),
  ('Wegmans', 'Toilet seat cleaner refill, 300 ml', '100753', '14505000', 'Operating Supplies', 'Each', 'Yes', 'Restroom', 360),
  ('Wegmans', 'Comet disinfecting cleaner with bleach, gallon', '', '16901250/591249CAO', 'Bunzl', '3/Case', '', 'Restroom', 361),
  ('Wegmans', 'Spic & Span 3 in 1 cleaner (blue), gallon, A/P spray', '', '16902535/591340 CAO', 'Bunzl', '3/Case', '', 'Restroom', 362),
  ('Wegmans', 'Nilomist odor neutralizer, 32 oz, green apple', '', '14500757/687675CAO', 'Bunzl', 'Case', '', 'Restroom', 363)
on conflict (account, part) where part <> '' do update set name = excluded.name, eam = excluded.eam, supplier = excluded.supplier,
  uom = excluded.uom, op_supp = excluded.op_supp, category = excluded.category, sort = excluded.sort;

-- ── Who gets each store's order email ─────────────────────────────────
create table if not exists public.store_receivers (
  store_id   text primary key references public.stores(id) on delete cascade,
  name       text not null default '',
  emails     text[] not null check (cardinality(emails) between 1 and 5),
  updated_at timestamptz not null default now()
);

-- ── Orders ────────────────────────────────────────────────────────────
-- pending → approved (email opened in Outlook) → sent (the admin confirms it went out), or → rejected.
create table if not exists public.supply_orders (
  id                bigserial primary key,
  store_id          text not null references public.stores(id) on delete cascade,
  items             jsonb not null,
  note              text not null default '',
  status            text not null default 'pending',
  requested_by      uuid references public.profiles(id) on delete set null,
  requested_by_name text not null default '',
  created_at        timestamptz not null default now(),
  reviewed_by_name  text,
  reviewed_at       timestamptz,
  review_note       text,
  sent_to           text[],
  sent_at           timestamptz,
  is_test           boolean not null default false
);
alter table public.supply_orders add column if not exists pdf_path text;
alter table public.supply_orders drop constraint if exists supply_orders_status_check;
update public.supply_orders set status = 'pending' where status in ('sending', 'failed');
alter table public.supply_orders add constraint supply_orders_status_check check (status in ('pending', 'approved', 'sent', 'rejected'));

-- 'order_test_to': while this has an address, order emails are addressed there instead of to the stores.
create table if not exists public.supply_settings (key text primary key, value text not null default '');
alter table public.supply_settings enable row level security;
drop policy if exists supply_settings_admin on public.supply_settings;
create policy supply_settings_admin on public.supply_settings for all to authenticated
  using (public.my_role() = 'admin') with check (public.my_role() = 'admin');
revoke all on public.supply_settings from anon, authenticated;
grant select, insert, update, delete on public.supply_settings to authenticated;
grant all on public.supply_settings to service_role;

create index if not exists supply_orders_store_idx on public.supply_orders(store_id, created_at desc);

-- Admins and supervisors can look. Orders change only through the functions below; receivers only by an admin.
alter table public.supply_items    enable row level security;
alter table public.store_receivers enable row level security;
alter table public.supply_orders   enable row level security;
drop policy if exists supply_items_read on public.supply_items;
create policy supply_items_read on public.supply_items for select to authenticated using (public.my_role() in ('admin', 'supervisor'));
drop policy if exists supply_items_write on public.supply_items;
create policy supply_items_write on public.supply_items for all to authenticated
  using (public.my_role() = 'admin') with check (public.my_role() = 'admin');
drop policy if exists store_receivers_read on public.store_receivers;
create policy store_receivers_read on public.store_receivers for select to authenticated using (public.my_role() in ('admin', 'supervisor'));
drop policy if exists store_receivers_write on public.store_receivers;
create policy store_receivers_write on public.store_receivers for all to authenticated
  using (public.my_role() = 'admin') with check (public.my_role() = 'admin');
drop policy if exists supply_orders_read on public.supply_orders;
create policy supply_orders_read on public.supply_orders for select to authenticated using (public.my_role() in ('admin', 'supervisor'));

revoke all on public.supply_items, public.store_receivers, public.supply_orders from anon, authenticated;
grant select, insert, update, delete on public.supply_items, public.store_receivers to authenticated;
grant select on public.supply_orders to authenticated;
grant all on public.supply_items, public.store_receivers, public.supply_orders to service_role;
grant usage, select on sequence public.supply_items_id_seq to authenticated, service_role;
grant usage, select on sequence public.supply_orders_id_seq to service_role;

-- ── Submit a new order, or (admin) change one that is still waiting ───
-- p_items: [{"id": 3, "qty": 2}, {"name": "Something not on the list", "qty": 1}]
create or replace function public.submit_supply_order(p_store text, p_items jsonb, p_note text default '', p_order bigint default null) returns bigint
language plpgsql security definer set search_path = public as $$
declare
  line jsonb; it supply_items%rowtype; q int; nm text; clean jsonb := '[]'::jsonb; oid bigint;
begin
  if my_role() not in ('admin', 'supervisor') then raise exception 'Only an admin or supervisor can order supplies'; end if;
  if p_order is not null and my_role() <> 'admin' then raise exception 'Only an admin can change an order'; end if;
  if not exists (select 1 from stores where id = p_store and active) then raise exception 'Pick an active store'; end if;
  if p_items is null or jsonb_typeof(p_items) <> 'array' or jsonb_array_length(p_items) not between 1 and 60 then
    raise exception 'Add at least one item';
  end if;
  for line in select * from jsonb_array_elements(p_items) loop
    if coalesce(line->>'qty', '') !~ '^[0-9]{1,3}$' or (line->>'qty')::int < 1 then raise exception 'Every item needs a quantity from 1 to 999'; end if;
    q := (line->>'qty')::int;
    if line->>'id' is not null then
      select * into it from supply_items where id = (line->>'id')::bigint;
      if it.id is null then raise exception 'An item is no longer on the list'; end if;
      clean := clean || jsonb_build_array(jsonb_build_object('id', it.id, 'name', it.name, 'eam', it.eam, 'op_supp', it.op_supp, 'part', it.part, 'supplier', it.supplier, 'uom', it.uom, 'qty', q));
    else
      nm := left(trim(regexp_replace(coalesce(line->>'name', ''), '\s+', ' ', 'g')), 120);
      if length(nm) < 2 then raise exception 'Write the name of the other item'; end if;
      clean := clean || jsonb_build_array(jsonb_build_object('name', nm, 'part', '', 'supplier', '', 'uom', '', 'qty', q));
    end if;
  end loop;

  if p_order is null then
    insert into supply_orders (store_id, items, note, requested_by, requested_by_name)
      values (p_store, clean, left(trim(coalesce(p_note, '')), 500), auth.uid(), my_name())
      returning id into oid;
  else
    update supply_orders set items = clean, note = left(trim(coalesce(p_note, '')), 500)
      where id = p_order and store_id = p_store and status = 'pending' returning id into oid;
    if oid is null then raise exception 'This order is not waiting for approval'; end if;
  end if;
  return oid;
end
$$;

-- Admin turns an order down. Nothing is emailed to the store.
create or replace function public.reject_supply_order(p_order bigint, p_note text) returns void
language plpgsql security definer set search_path = public as $$
begin
  if my_role() <> 'admin' then raise exception 'Only an admin can do this'; end if;
  if length(trim(coalesce(p_note, ''))) < 3 then raise exception 'Say why it is being turned down'; end if;
  update supply_orders set status = 'rejected', review_note = left(trim(p_note), 500), reviewed_by_name = my_name(), reviewed_at = now()
    where id = p_order and status in ('pending', 'approved');
  if not found then raise exception 'This order is not waiting for approval'; end if;
end
$$;

-- Admin approves. Returns the order, with who the email is addressed to. Safe to call again to reopen the email.
drop function if exists public.approve_supply_order(bigint);
create or replace function public.approve_supply_order(p_order bigint, p_pdf text default null) returns public.supply_orders
language plpgsql security definer set search_path = public as $$
declare o supply_orders%rowtype; test text; dest text[];
begin
  if my_role() <> 'admin' then raise exception 'Only an admin can do this'; end if;
  select * into o from supply_orders where id = p_order for update;
  if o.id is null or o.status not in ('pending', 'approved') then raise exception 'This order is not waiting for approval'; end if;
  select nullif(trim(value), '') into test from supply_settings where key = 'order_test_to';
  if test is not null then dest := array[test];
  else select emails into dest from store_receivers where store_id = o.store_id; end if;
  if dest is null then raise exception 'Add the receiver email for this store first'; end if;
  update supply_orders set status = 'approved', sent_to = dest, is_test = test is not null, pdf_path = coalesce(p_pdf, pdf_path), reviewed_by_name = my_name(), reviewed_at = now()
    where id = p_order returning * into o;
  return o;
end
$$;

-- Admin confirms the email went out.
create or replace function public.confirm_supply_order_sent(p_order bigint) returns void
language plpgsql security definer set search_path = public as $$
begin
  if my_role() <> 'admin' then raise exception 'Only an admin can do this'; end if;
  update supply_orders set status = 'sent', sent_at = now() where id = p_order and status = 'approved';
  if not found then raise exception 'This order is not waiting for approval'; end if;
end
$$;
revoke all on function public.approve_supply_order(bigint, text), public.confirm_supply_order_sent(bigint) from public, anon;
grant execute on function public.approve_supply_order(bigint, text), public.confirm_supply_order_sent(bigint) to authenticated;

revoke all on function public.submit_supply_order(text, jsonb, text, bigint), public.reject_supply_order(bigint, text) from public, anon;
grant execute on function public.submit_supply_order(text, jsonb, text, bigint), public.reject_supply_order(bigint, text) to authenticated;

-- ── Alerts: new order → admins. Sent or turned down → the person who asked. ──
create or replace function private.on_supply_order() returns trigger
language plpgsql security definer set search_path = public, private as $$
declare r record; what text;
begin
  select string_agg((i->>'qty') || ' x ' || (i->>'name'), ', ') into what from jsonb_array_elements(new.items) i;
  if tg_op = 'INSERT' then
    for r in select id from profiles where role = 'admin' loop
      perform private.notify(r.id, 'Supply order to approve · ' || private.store_label(new.store_id),
        new.requested_by_name || ': ' || what, '/?order=' || new.id);
    end loop;
  elsif new.status is distinct from old.status and new.status = 'sent' and not new.is_test then
    perform private.notify(new.requested_by, 'Supply order sent · ' || private.store_label(new.store_id), what, '/?order=' || new.id);
  elsif new.status is distinct from old.status and new.status = 'rejected' then
    perform private.notify(new.requested_by, 'Supply order turned down · ' || private.store_label(new.store_id), new.review_note, '/?order=' || new.id);
  end if;
  return new;
end
$$;
drop trigger if exists supply_orders_notify on public.supply_orders;
create trigger supply_orders_notify after insert or update of status on public.supply_orders
  for each row execute function private.on_supply_order();

-- ── Order PDFs ────────────────────────────────────────────────────────
-- Anyone with a PDF's link can open it (the store receiver has no CSMD account). Each link has a long random
-- part, the files can't be listed, and only an admin can add one.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
  values ('supply-orders', 'supply-orders', true, 2097152, array['application/pdf'])
  on conflict (id) do update set public = true, file_size_limit = 2097152, allowed_mime_types = array['application/pdf'];
drop policy if exists supply_order_pdf_add on storage.objects;
create policy supply_order_pdf_add on storage.objects for insert to authenticated
  with check (bucket_id = 'supply-orders' and public.my_role() = 'admin');
drop policy if exists supply_order_pdf_admin_read on storage.objects;
create policy supply_order_pdf_admin_read on storage.objects for select to authenticated
  using (bucket_id = 'supply-orders' and public.my_role() = 'admin');
