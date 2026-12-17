-- CSMD: supply orders. A supervisor enters what a store needs, an admin approves it,
-- and the "supply-order" Edge Function emails the list and a PDF to the store's receiver.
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
  active     boolean not null default true,
  unique (account, name)
);
-- From the 2026 Wegmans Floor Care Order Guide. Running this again never undoes your own changes.
insert into public.supply_items (account, name, part, supplier, uom, sort) values
  ('Wegmans', 'Fiberglass mop handle', '413973', 'Bunzl', 'Each', 10),
  ('Wegmans', 'Green cotton loop wet mop', '208001701/413965CAO', 'Bunzl', 'Each', 20),
  ('Wegmans', 'Orange cotton loop wet mop - large', '208070701/413985CAO', 'Bunzl', 'Each', 30),
  ('Wegmans', 'Blue & white cotton loop finish mop', '208003621/413964CAO', 'Bunzl', 'Each', 40),
  ('Wegmans', 'Orange cotton loop wet mop - medium', '208001711/413963CAO', 'Bunzl', 'Each', 50),
  ('Wegmans', '60" wood quick-change mop handle', '413974', 'Bunzl', 'Each', 60),
  ('Wegmans', 'Trufill neutral floor cleaner', '31600241/867849 CAO', 'Bunzl', '2/Case', 70)
on conflict (account, name) do nothing;

-- ── Who gets each store's order email ─────────────────────────────────
create table if not exists public.store_receivers (
  store_id   text primary key references public.stores(id) on delete cascade,
  name       text not null default '',
  emails     text[] not null check (cardinality(emails) between 1 and 5),
  updated_at timestamptz not null default now()
);

-- ── Orders ────────────────────────────────────────────────────────────
-- pending → sending → sent, or pending → rejected. "failed" = the email didn't go out; an admin can retry.
create table if not exists public.supply_orders (
  id                bigserial primary key,
  store_id          text not null references public.stores(id) on delete cascade,
  items             jsonb not null,
  note              text not null default '',
  status            text not null default 'pending' check (status in ('pending', 'sending', 'sent', 'failed', 'rejected')),
  requested_by      uuid references public.profiles(id) on delete set null,
  requested_by_name text not null default '',
  created_at        timestamptz not null default now(),
  reviewed_by_name  text,
  reviewed_at       timestamptz,
  review_note       text,
  sent_to           text[],
  sent_at           timestamptz,
  is_test           boolean not null default false,
  error             text
);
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
      clean := clean || jsonb_build_array(jsonb_build_object('id', it.id, 'name', it.name, 'part', it.part, 'supplier', it.supplier, 'uom', it.uom, 'qty', q));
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
    where id = p_order and status in ('pending', 'failed');
  if not found then raise exception 'This order is not waiting for approval'; end if;
end
$$;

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
