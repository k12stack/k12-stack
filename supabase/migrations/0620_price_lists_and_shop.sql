-- 0620: shopping (docs/work-orders/2026-12-24-vendors.md). An employee searches the prices the district already agreed with its vendors, adds
-- things to a cart and sends it once: one request for each vendor, with its lines, prices and account filled in, through the same
-- submit_requisition_lines every request goes through (0123, 0355). Nothing here approves, orders or pays.
--   * Price lists: Purchasing loads a vendor's list from a file (Import) or types an item, with the contract it came from and its last day.
--   * Order again: what a person bought before, one press away.
--   * A vendor's own website (cXML "punchout"): ready, and off. A person leaves for the vendor's site, fills a cart there, and it comes back
--     as lines in this one. The vendor is told which district is shopping and never who. It needs an address and a shared word from each
--     vendor, a server function that is not published yet (supabase/functions/vendor-shop), and the setting vendor_sites.
insert into settings (org_id, key, value, basis, category, label, value_type, owner)
select o.id, 'vendor_sites', 'false', 'Off until you turn it on. Your staff can then leave for a vendor''s own website and bring a cart back. Each vendor gives you an address and a shared word first.', 'Finance', 'Shop on vendors'' own websites', 'boolean', 'cfo' from organizations o on conflict do nothing;
insert into authority_rules (org_id, action, role_min, note) select o.id, x.a, x.r, x.n from organizations o cross join (values
  ('procurement.prices.set', 'Specialist', 'Purchasing: load or change a vendor''s price list'), ('procurement.shop_site.set', 'Manager', 'Purchasing: set up shopping on a vendor''s own website')) x(a, r, n)
 where not exists (select 1 from authority_rules y where y.org_id = o.id and y.action = x.a);

create table vendor_prices (
  id uuid primary key default gen_random_uuid(), vendor uuid not null references records(id) deferrable, item_no text not null, description text not null check (length(description) between 2 and 300), unit text not null default 'each', price numeric(12,4) not null check (price > 0), category text, contract text, good_through date,
  set_by uuid references people(id) deferrable, set_at timestamptz not null default now(), ended_at timestamptz);
comment on table vendor_prices is 'A vendor''s agreed price for one item (0620).';
select _org_table('vendor_prices');
create unique index vendor_prices_once on vendor_prices (org_id, vendor, lower(item_no));
create index vendor_prices_words on vendor_prices using gin (to_tsvector('simple', regexp_replace(lower(description || ' ' || item_no), '[^[:alnum:]]+', ' ', 'g')));
create table vendor_sites (
  id uuid primary key default gen_random_uuid(), vendor uuid not null references records(id) deferrable, address text not null check (address ~ '^https://[a-z0-9.-]+\.[a-z]{2,}(/[^[:space:]<>"]*)?$'), from_id text not null, to_id text not null, id_kind text not null default 'DUNS' check (id_kind in ('DUNS', 'NetworkID', 'DistrictID')),
  secret_enc text, open boolean not null default false, set_by uuid references people(id) deferrable, set_at timestamptz not null default now());
comment on table vendor_sites is 'A vendor''s own shopping site (0620). The shared word is encrypted by the server function and never read back to a person.';
select _org_table('vendor_sites');
create unique index vendor_sites_once on vendor_sites (org_id, vendor);
create table vendor_visits (id uuid primary key default gen_random_uuid(), site uuid not null references vendor_sites(id) on delete cascade deferrable, person uuid not null references people(id) deferrable, started_at timestamptz not null default now(), back_at timestamptz, items int);
comment on table vendor_visits is 'One trip to a vendor''s site. Its id is the only thing the vendor is given, and it works once, for eight hours (0620).';
select _org_table('vendor_visits');
create table cart_lines (
  id uuid primary key default gen_random_uuid(), person uuid not null references people(id) on delete cascade deferrable, vendor uuid not null references records(id) deferrable, price uuid references vendor_prices(id) on delete set null deferrable, item_no text, description text not null, unit text not null default 'each', qty numeric not null check (qty > 0 and qty <= 9999999), unit_cost numeric(12,4) not null check (unit_cost >= 0), category text,
  how text not null check (how in ('Price list', 'Bought before', 'Vendor''s site')), added_at timestamptz not null default clock_timestamp());
comment on table cart_lines is 'What a person has put in their cart and not sent yet (0620).';
select _org_table('cart_lines');
create index cart_lines_person on cart_lines (person);
select _legal_hold_guard_on('vendor_prices'::regclass);
create policy finance_reads on vendor_prices for select to authenticated using ((select finance_staff()));   -- everyone else reads prices through Shop
create policy superintendent_reads on vendor_prices for select to authenticated using ((select reads_all()));
create policy superintendent_reads on vendor_sites for select to authenticated using ((select reads_all()));
create policy superintendent_reads on vendor_visits for select to authenticated using ((select reads_all()));
create policy own_cart on cart_lines for select to authenticated using (person = (select current_person_id()));
create policy superintendent_reads on cart_lines for select to authenticated using ((select reads_all()));
revoke select on vendor_sites from authenticated;
grant select (id, org_id, vendor, address, from_id, to_id, id_kind, open, set_by, set_at) on vendor_sites to authenticated;   -- never the shared word, even encrypted

create function _shopper() returns uuid language sql stable security definer set search_path = public as $$
  select p.id from people p where p.id = current_person_id() and coalesce(current_level(), -1) between 1 and 5 and person_rank(p.id) >= 1
     and exists (select 1 from org_stacks where org_id = current_org() and stack_id = 'procurement') $$;
create function _no_shop() returns jsonb language sql stable security definer set search_path = public as $$ select refuse('procurement.requisition.submit', 'You need a department role to request a purchase. Ask whoever staffs your department to add you.') $$;

-- ---------------------------------------------------------------- price lists
create function save_vendor_price(p_vendor_key text, p_item_no text, p_description text, p_price numeric, p_unit text default 'each', p_category text default null, p_contract text default null, p_good_through date default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('procurement.prices.set', dept_for('purchasing')); v uuid; id_ uuid; was numeric;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select id into v from records where org_id = current_org() and kind = 'vendor' and key = p_vendor_key;
  if v is null then return refuse('procurement.prices.set', 'That vendor is not on file. Purchasing adds it first.', p_vendor_key); end if;
  if nullif(trim(p_item_no), '') is null or length(trim(coalesce(p_description, ''))) not between 2 and 300 then return refuse('procurement.prices.set', 'Each item needs the vendor''s item number and a description. People find it by those words.', p_vendor_key); end if;
  if coalesce(p_price, 0) <= 0 or p_price > 9999999 then return refuse('procurement.prices.set', format('Item %s has no price. Enter the price of one, in dollars.', trim(p_item_no)), p_vendor_key); end if;
  if p_good_through < _gov_today() then return refuse('procurement.prices.set', format('The price of item %s has already ended. Ask the vendor for its new list.', trim(p_item_no)), p_vendor_key); end if;
  select price into was from vendor_prices where org_id = current_org() and vendor = v and lower(item_no) = lower(trim(p_item_no)) and ended_at is null;
  insert into vendor_prices (vendor, item_no, description, unit, price, category, contract, good_through, set_by) values (v, trim(p_item_no), trim(p_description), coalesce(nullif(left(trim(p_unit), 20), ''), 'each'), round(p_price, 4), nullif(trim(p_category), ''), nullif(trim(p_contract), ''), p_good_through, current_person_id())
    on conflict (org_id, vendor, lower(item_no)) do update set description = excluded.description, unit = excluded.unit, price = excluded.price, category = excluded.category, contract = excluded.contract, good_through = excluded.good_through, set_by = excluded.set_by, set_at = now(), ended_at = null returning id into id_;
  return a || jsonb_build_object('id', id_, 'was', was, 'said', concat_ws(', ', p_vendor_key, trim(p_item_no), _cents(p_price)));
end $$;
create function end_vendor_prices(p_vendor_key text) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('procurement.prices.set', dept_for('purchasing')); n int;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  update vendor_prices p set ended_at = now() from records v where v.id = p.vendor and p.org_id = current_org() and v.key = p_vendor_key and p.ended_at is null;
  get diagnostics n = row_count;
  if n = 0 then return refuse('procurement.prices.set', 'That vendor has no prices on file to end. Open the list again.', p_vendor_key); end if;
  perform write_audit('procurement.prices.set', 'Allowed', format('%s: %s prices ended', p_vendor_key, n));
  return a || jsonb_build_object('ended', n);
end $$;
create function procurement_vendor_price_row(p_args jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
begin
  if coalesce(_cell(p_args, 'price'), '') !~ '^[0-9]{1,7}(\.[0-9]{1,4})?$' then return jsonb_build_object('allowed', false, 'reason', format('Item %s: the price is missing or is not a number.', coalesce(_cell(p_args, 'item_number'), '(empty)'))); end if;
  return save_vendor_price(_cell(p_args, 'vendor'), _cell(p_args, 'item_number'), _cell(p_args, 'description'), _cell(p_args, 'price')::numeric, _cell(p_args, 'unit'), _cell(p_args, 'category'), _cell(p_args, 'contract'), _cell(p_args, 'good_through')::date);
end $$;

-- ---------------------------------------------------------------- the cart
create function add_to_cart(p_price uuid, p_qty numeric default 1) returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := _shopper(); x vendor_prices; c cart_lines;
begin
  if me is null then return _no_shop(); end if;
  select * into x from vendor_prices where org_id = current_org() and id = p_price and ended_at is null and coalesce(good_through, 'infinity') >= _gov_today();
  if x.id is null then return jsonb_build_object('allowed', false, 'reason', 'That price has ended. Search again for the new one.'); end if;
  if coalesce(p_qty, 0) <= 0 or p_qty > 99999 or p_qty <> round(p_qty, 2) then return jsonb_build_object('allowed', false, 'reason', 'Enter how many, more than zero.'); end if;
  if (select count(*) from cart_lines where person = me) >= 150 then return jsonb_build_object('allowed', false, 'reason', 'Your cart is full at 150 lines. Send it, then start another.'); end if;
  update cart_lines set qty = qty + p_qty where person = me and price = x.id returning * into c;
  if c.id is null then insert into cart_lines (person, vendor, price, item_no, description, unit, qty, unit_cost, category, how) values (me, x.vendor, x.id, x.item_no, x.description, x.unit, p_qty, x.price, x.category, 'Price list') returning * into c; end if;
  return jsonb_build_object('allowed', true, 'id', c.id, 'say', format('%s in your cart: %s', trim_scale(c.qty), left(c.description, 60)));
end $$;
create function buy_again(p_line bigint, p_qty numeric default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := _shopper(); l requisition_lines; r requisitions; x uuid; c uuid;
begin
  if me is null then return _no_shop(); end if;
  select z.* into l from requisition_lines z where z.org_id = current_org() and z.id = p_line;
  select * into r from requisitions where org_id = current_org() and id = l.requisition and requested_by = me;
  if r.id is null then return jsonb_build_object('allowed', false, 'reason', 'That is not something you bought. Open the page again.'); end if;
  if coalesce(p_qty, l.qty) <= 0 or coalesce(p_qty, l.qty) > 99999 then return jsonb_build_object('allowed', false, 'reason', 'Enter how many, more than zero.'); end if;
  -- Today's agreed price, when there is one
  select id into x from vendor_prices where org_id = current_org() and vendor = r.vendor and lower(l.description) in (lower(description), lower(left(description || ', item ' || item_no, 300))) and ended_at is null and coalesce(good_through, 'infinity') >= _gov_today() limit 1;
  if x is not null then return add_to_cart(x, coalesce(p_qty, l.qty)); end if;
  insert into cart_lines (person, vendor, description, unit, qty, unit_cost, category, how) values (me, r.vendor, l.description, coalesce(l.unit, 'each'), coalesce(p_qty, l.qty), l.unit_cost, r.buy_category, 'Bought before') returning id into c;
  return jsonb_build_object('allowed', true, 'id', c, 'say', 'In your cart, at the price you paid last time. Check that it still holds.');
end $$;
create function change_cart_line(p_id uuid, p_qty numeric) returns jsonb language plpgsql security definer set search_path = public as $$
begin
  if p_qty is null or p_qty < 0 or p_qty > 99999 then return jsonb_build_object('allowed', false, 'reason', 'Enter how many. Zero takes it out.'); end if;
  if p_qty = 0 then delete from cart_lines where org_id = current_org() and id = p_id and person = current_person_id();
  else update cart_lines set qty = p_qty where org_id = current_org() and id = p_id and person = current_person_id(); end if;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'That line is no longer in your cart.'); end if;
  return jsonb_build_object('allowed', true);
end $$;
create function send_cart(p_title text, p_department text) returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := _shopper(); g record; r jsonb; sent text[] := '{}'; stopped text[] := '{}'; gone text; n int := 0;
begin
  if me is null then return _no_shop(); end if;
  perform 1 from cart_lines where person = me for update;
  select string_agg(c.description, ', ') into gone from cart_lines c join vendor_prices p on p.id = c.price where c.person = me and (p.ended_at is not null or p.good_through < _gov_today());
  if gone is not null then return jsonb_build_object('allowed', false, 'reason', format('The price has ended for %s. Take it out, or search for the new one.', left(gone, 200))); end if;
-- An agreed price, unit or item that changed since it was added is shown once before anything is sent
  with z as (update cart_lines c set unit_cost = p.price, unit = p.unit, description = p.description, category = p.category, how = 'Price list' from vendor_prices p where p.id = c.price and c.person = me and (c.unit_cost, c.unit, c.description) is distinct from (p.price, p.unit, p.description) returning c.description, c.unit_cost, c.unit)
    select string_agg(format('%s is now %s %s', description, _cents(unit_cost), unit), '; ') into gone from z;
  if gone is not null then return jsonb_build_object('allowed', false, 'changed', true, 'reason', format('Purchasing changed something since you added it: %s. Read your cart, then send it again.', left(gone, 300))); end if;
  for g in select v.key, v.name, v.id, jsonb_agg(jsonb_build_object('description', left(concat_ws(', item ', c.description, c.item_no), 300), 'qty', trim_scale(c.qty)::text, 'unit', c.unit, 'unit_price', trim_scale(c.unit_cost)::text) order by c.added_at) as lines, case when count(distinct c.category) = 1 and count(c.category) = count(*) then min(c.category) end as category, array_agg(c.id) as ids
             from cart_lines c join records v on v.id = c.vendor where c.person = me group by v.id, v.key, v.name order by v.name loop
    n := n + 1;
    r := submit_requisition_lines(p_title, p_department, g.key, g.lines, g.category);
    if r ->> 'id' is null then stopped := stopped || format('%s: %s', g.name, r ->> 'reason'); continue; end if;
    sent := sent || format('%s to %s, %s', r ->> 'id', g.name, lower(r ->> 'status'));
    delete from cart_lines where id = any (g.ids);
  end loop;
  if n = 0 then return jsonb_build_object('allowed', false, 'reason', 'Your cart is empty.'); end if;
  if cardinality(sent) = 0 then return jsonb_build_object('allowed', false, 'reason', array_to_string(stopped, ' ')); end if;
  return jsonb_build_object('allowed', true, 'sent', to_jsonb(sent), 'stopped', to_jsonb(stopped), 'say', concat_ws(' ', 'Sent: ' || array_to_string(sent, '; ') || '.', case when cardinality(stopped) > 0 then 'Still in your cart: ' || array_to_string(stopped, ' ') end));
end $$;

-- ---------------------------------------------------------------- a vendor's own site. Ready, and off.
create function _vendor_sites_on() returns boolean language sql stable security definer set search_path = public as $$ select coalesce((_setting('vendor_sites') #>> '{}')::boolean, false) $$;
create function save_vendor_site(p_vendor_key text, p_address text, p_from_id text, p_to_id text, p_id_kind text default 'DUNS') returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('procurement.shop_site.set', dept_for('purchasing')); v uuid; w text := trim(coalesce(p_address, '')); id_ uuid;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select id into v from records where org_id = current_org() and kind = 'vendor' and key = p_vendor_key;
  if v is null then return refuse('procurement.shop_site.set', 'That vendor is not on file. Purchasing adds it first.', p_vendor_key); end if;
  if w !~ '^https://[a-z0-9.-]+\.[a-z]{2,}(/[^[:space:]<>"]*)?$' or w ~* '^https://[^/]*(\.local|\.internal|\.lan|\.home\.arpa)(/|$)' then return refuse('procurement.shop_site.set', 'Enter the address the vendor gave you for connected shopping, starting with https. It is not the address of its home page.', p_vendor_key); end if;
  if nullif(trim(p_from_id), '') is null or nullif(trim(p_to_id), '') is null then return refuse('procurement.shop_site.set', 'Enter both numbers: yours and the vendor''s. The vendor gives them to you with the address.', p_vendor_key); end if;
  if p_id_kind not in ('DUNS', 'NetworkID', 'DistrictID') then return refuse('procurement.shop_site.set', 'Choose what kind of numbers they are. The vendor''s letter says which.', p_vendor_key); end if;
  insert into vendor_sites (vendor, address, from_id, to_id, id_kind, set_by) values (v, w, trim(p_from_id), trim(p_to_id), p_id_kind, current_person_id())
    on conflict (org_id, vendor) do update set secret_enc = case when vendor_sites.address = excluded.address then vendor_sites.secret_enc end, open = vendor_sites.open and vendor_sites.address = excluded.address, address = excluded.address, from_id = excluded.from_id, to_id = excluded.to_id, id_kind = excluded.id_kind, set_by = excluded.set_by, set_at = now() returning id into id_;
  return a || jsonb_build_object('id', id_);
end $$;
create function open_vendor_site(p_id uuid, p_open boolean) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('procurement.shop_site.set', dept_for('purchasing')); s vendor_sites;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into s from vendor_sites where org_id = current_org() and id = p_id;
  if s.id is null then return refuse('procurement.shop_site.set', 'That site is not set up. Open the list again.'); end if;
  if p_open and not _vendor_sites_on() then return refuse('procurement.shop_site.set', 'Shopping on vendors'' sites is off for the district. The chief over Finance turns it on in Settings.'); end if;
  if p_open and s.secret_enc is null then return refuse('procurement.shop_site.set', 'The shared word has not been entered. The vendor gives it to you with the address.'); end if;
  update vendor_sites set open = p_open where id = p_id;
  return a;
end $$;
-- Asked by the server function before it stores the word the vendor shared, as the person who is entering it
create function may_set_vendor_site(p_id uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('procurement.shop_site.set', dept_for('purchasing')); o uuid;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select org_id into o from vendor_sites where org_id = current_org() and id = p_id;
  if o is null then return refuse('procurement.shop_site.set', 'That site is not set up. Open the list again.'); end if;
  return jsonb_build_object('allowed', true, 'org', o);
end $$;
create function start_vendor_visit(p_site uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := _shopper(); s vendor_sites; id_ uuid;
begin
  if me is null then return _no_shop(); end if;
  select * into s from vendor_sites where org_id = current_org() and id = p_site and open and secret_enc is not null;
  if s.id is null or not _vendor_sites_on() then return jsonb_build_object('allowed', false, 'reason', 'Shopping on that vendor''s site is not open.'); end if;
  if (select count(*) from vendor_visits where person = me and started_at > now() - interval '1 hour') >= 30 then return jsonb_build_object('allowed', false, 'reason', 'That is thirty trips this hour. Wait a little.'); end if;
  insert into vendor_visits (site, person) values (s.id, me) returning id into id_;
  return jsonb_build_object('allowed', true, 'visit', id_, 'org', current_org());
end $$;
-- The next three answer only the server function (service key). It has no district of its own, so each is told which
create function vendor_site_secret_put(p_org uuid, p_site uuid, p_secret_enc text) returns void language plpgsql security definer set search_path = public as $$
begin
  perform set_config('k12.org', p_org::text, true);
  update vendor_sites set secret_enc = p_secret_enc where org_id = p_org and id = p_site;
end $$;
create function vendor_visit_details(p_org uuid, p_visit uuid) returns jsonb language plpgsql security definer set search_path = public as $$
begin
  perform set_config('k12.org', p_org::text, true);
  return (select jsonb_build_object('address', s.address, 'from_id', s.from_id, 'to_id', s.to_id, 'id_kind', s.id_kind, 'secret_enc', s.secret_enc) from vendor_visits v join vendor_sites s on s.id = v.site
   where v.org_id = p_org and v.id = p_visit and v.back_at is null and v.started_at > now() - interval '10 minutes' and s.open);
end $$;
create function vendor_visit_back(p_org uuid, p_visit uuid, p_items jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare v vendor_visits; s vendor_sites; x jsonb; n int := 0;
begin
  perform set_config('k12.org', p_org::text, true);
  select * into v from vendor_visits where org_id = p_org and id = p_visit and back_at is null and started_at > now() - interval '8 hours' for update;
  if v.id is null then return jsonb_build_object('allowed', false, 'reason', 'That trip is over, or its cart came back already.'); end if;
  select * into s from vendor_sites where id = v.site;
  if not s.open or not _vendor_sites_on() then return jsonb_build_object('allowed', false, 'reason', 'Shopping on that vendor''s site was turned off.'); end if;
  if jsonb_typeof(coalesce(p_items, 'null')) <> 'array' or jsonb_array_length(p_items) > 200 then return jsonb_build_object('allowed', false, 'reason', 'The vendor sent a cart this page cannot read.'); end if;
  for x in select * from jsonb_array_elements(p_items) loop
    -- What a vendor's page sent is only ever text and figures on a line the person reads before they send it
    continue when coalesce(x ->> 'qty', '') !~ '^[0-9]{1,5}(\.[0-9]{1,2})?$' or (x ->> 'qty')::numeric <= 0 or coalesce(x ->> 'price', '') !~ '^[0-9]{1,7}(\.[0-9]{1,4})?$' or nullif(trim(x ->> 'description'), '') is null;
    insert into cart_lines (person, vendor, item_no, description, unit, qty, unit_cost, how) values (v.person, s.vendor, left(nullif(trim(x ->> 'item_no'), ''), 60), left(trim(x ->> 'description'), 230), coalesce(left(nullif(trim(x ->> 'unit'), ''), 20), 'each'), (x ->> 'qty')::numeric, (x ->> 'price')::numeric, 'Vendor''s site');
    n := n + 1;
  end loop;
  update vendor_visits set back_at = now(), items = n where id = v.id;
  return jsonb_build_object('allowed', true, 'items', n, 'left_out', jsonb_array_length(p_items) - n);
end $$;

-- ---------------------------------------------------------------- the screens
create function procurement_shop_screen(p_args jsonb) returns jsonb language plpgsql stable security definer set search_path = public set jit = off as $$
declare me uuid := current_person_id(); q text := trim(coalesce(p_args ->> 'q', '')); depts jsonb; mine text; total numeric; n int; words tsquery; found_ jsonb; hits int;
begin
  if me is null or coalesce(current_level(), -1) not between 1 and 5 then return null; end if;
  select coalesce(jsonb_agg(jsonb_build_object('value', u.id, 'label', u.name) order by (person_rank(me, u.id) >= 1) desc, u.name), '[]') into depts from org_units u where u.org_id = current_org() and u.kind = 'department';
  select u.id into mine from org_units u where u.org_id = current_org() and u.kind = 'department' and person_rank(me, u.id) >= 1 order by person_rank(me, u.id) desc, u.name limit 1;
  select coalesce(sum(round(c.qty * coalesce(p.price, c.unit_cost), 2)), 0), count(*) into total, n from cart_lines c left join vendor_prices p on p.id = c.price where c.person = me;
  if q <> '' then
    select string_agg(quote_literal(w) || ':*', ' & ')::tsquery into words from regexp_split_to_table(lower(regexp_replace(q, '[^[:alnum:]]+', ' ', 'g')), ' ') w where w <> '';
  end if;
  select jsonb_agg(_gc_row(jsonb_build_object('id', z.id, 'title', z.description, 'detail', concat_ws(' · ', z.vendor_name, 'item ' || z.item_no, z.contract), 'value', _cents(z.price) || ' ' || z.unit,
      'actions', jsonb_build_array(_gc_a('add', 'Add', 'add_to_cart', jsonb_build_object('p_price', z.id), jsonb_build_array(_gc_f('p_qty', 'How many', 'number', true, '1', '{"as":"number"}')), '{"done":"{say}"}')))) order by z.price, z.description), max(z.hits) into found_, hits
    from (select p.*, v.name as vendor_name, count(*) over () as hits from vendor_prices p join records v on v.id = p.vendor
           where p.org_id = current_org() and p.ended_at is null and coalesce(p.good_through, 'infinity') >= _gov_today() and words is not null and to_tsvector('simple', regexp_replace(lower(p.description || ' ' || p.item_no), '[^[:alnum:]]+', ' ', 'g')) @@ words order by p.price, p.description limit 40) z;
  return jsonb_build_object('intro', 'Find it, add it, send it once. Each vendor gets its own request, with the prices filled in.', 'search', jsonb_build_object('prompt', 'What do you need', 'q', p_args ->> 'q'),
    'tiles', jsonb_build_array(_gc_tile('In your cart', _cents(total), null, _n_words(n, 'line', 'lines')), _gc_tile('Vendors with prices on file', _sc_int((select count(distinct vendor) from vendor_prices where org_id = current_org() and ended_at is null and coalesce(good_through, 'infinity') >= _gov_today())))),
    'actions', case when n > 0 and _shopper() is not null then jsonb_build_array(_gc_a('send', 'Send the cart', 'send_cart', '{}', jsonb_build_array(_gc_f('p_title', 'What is it for', 'text', true, null, '{"help":"Your approver reads this first."}'), _gc_f('p_department', 'Department', 'choice', true, mine, jsonb_build_object('options', depts))), '{"done":"{say}","style":"primary"}')) else '[]'::jsonb end,
    -- Read by the website alone: leaving for a vendor's site needs a browser
    'sites', (select coalesce(jsonb_agg(jsonb_build_object('id', s.id, 'name', v.name) order by v.name), '[]') from vendor_sites s join records v on v.id = s.vendor where s.org_id = current_org() and s.open and s.secret_enc is not null and _vendor_sites_on()),
    'sections', case when q = '' then '[]'::jsonb else jsonb_build_array(_gc_sec(case when hits > 40 then 'The 40 lowest prices of ' || hits else 'What we have a price for' end, found_, 'No price on file for that. Try fewer words, or send a request with your own lines from Requisitions.')) end
      || case when n > 0 then jsonb_build_array(_gc_sec('Your cart', (select jsonb_agg(_gc_row(jsonb_build_object('id', c.id, 'title', c.description, 'detail', concat_ws(' · ', v.name, 'item ' || c.item_no, format('%s %s at %s', trim_scale(c.qty), coalesce(p.unit, c.unit), _cents(coalesce(p.price, c.unit_cost))), case when c.how = 'Bought before' then 'price from last time' when c.how <> 'Price list' then 'from the vendor''s site' end),
              'value', _cents(round(c.qty * coalesce(p.price, c.unit_cost), 2)), 'status', case when p.ended_at is not null or p.good_through < _gov_today() then 'Price has ended' when p.description <> c.description or p.unit <> c.unit then 'Now ' || left(p.description, 40) || ', by the ' || p.unit when p.price <> c.unit_cost then 'Was ' || _cents(c.unit_cost) end, 'tone', 'warn',
              'actions', jsonb_build_array(_gc_a('qty', 'Change', 'change_cart_line', jsonb_build_object('p_id', c.id), jsonb_build_array(_gc_f('p_qty', 'How many. Zero takes it out', 'number', true, trim_scale(c.qty)::text, '{"as":"number"}')), '{"done":"Changed."}'), _gc_a('out', 'Take out', 'change_cart_line', jsonb_build_object('p_id', c.id, 'p_qty', 0), '[]', '{"done":"Taken out."}')))) order by v.name, c.added_at)
              from cart_lines c join records v on v.id = c.vendor left join vendor_prices p on p.id = c.price where c.person = me), null)) else '[]'::jsonb end
      || jsonb_build_array(_gc_sec('Buy again', (select jsonb_agg(_gc_row(jsonb_build_object('id', b.id, 'title', b.description, 'detail', concat_ws(' · ', b.name, format('last time %s %s, %s', trim_scale(b.qty), coalesce(b.unit, 'each'), _gc_day((b.created_at at time zone _tz())::date))), 'value', _cents(b.unit_cost),
              'actions', jsonb_build_array(_gc_a('again', 'Add', 'buy_again', jsonb_build_object('p_line', b.id), jsonb_build_array(_gc_f('p_qty', 'How many', 'number', true, trim_scale(b.qty)::text, '{"as":"number"}')), '{"done":"{say}"}')))) order by b.created_at desc)
          from (select * from (select distinct on (r.vendor, lower(l.description)) l.id, l.description, l.qty, l.unit, l.unit_cost, r.created_at, v.name from requisitions r join requisition_lines l on l.requisition = r.id join records v on v.id = r.vendor where r.org_id = current_org() and r.requested_by = me and l.unit_cost > 0 and l.description is not null order by r.vendor, lower(l.description), r.created_at desc) d order by created_at desc limit 12) b), 'What you buy shows here, ready to buy again.')));
end $$;
create function procurement_prices_screen(p_args jsonb) returns jsonb language plpgsql stable security definer set search_path = public set jit = off as $$
declare may boolean := check_authority(current_person_id(), 'procurement.prices.set', dept_for('purchasing')) is null; sitemay boolean := check_authority(current_person_id(), 'procurement.shop_site.set', dept_for('purchasing')) is null; vens jsonb; today date := _gov_today(); v records;
begin
  if not coalesce(finance_staff() or reads_all(), false) then return null; end if;
  if p_args ->> 'ref' is not null then
    select * into v from records where org_id = current_org() and kind = 'vendor' and key = p_args ->> 'ref';
    if v.id is null then return null; end if;
    return jsonb_build_object('title', v.name, 'back', jsonb_build_object('screen', 'Price lists', 'label', 'Price lists'), 'intro', 'Every item and its agreed price.',
      'actions', case when may then jsonb_build_array(_gc_a('end', 'End this list', 'end_vendor_prices', jsonb_build_object('p_vendor_key', v.key), '[]', '{"style":"destructive","confirm":"End every price on this list? People stop finding them at once.","done":"Ended."}')) else '[]'::jsonb end,
      'sections', jsonb_build_array(_gc_sec('Items', (select jsonb_agg(_gc_row(jsonb_build_object('id', p.id, 'title', p.description, 'detail', concat_ws(' · ', 'item ' || p.item_no, p.category, p.contract), 'value', _cents(p.price) || ' ' || p.unit, 'status', case when p.good_through < today then 'Ended ' || _gc_day(p.good_through) when p.good_through is not null then 'Through ' || _gc_day(p.good_through) end, 'tone', case when p.good_through < today then 'bad' when p.good_through < today + 45 then 'warn' end)) order by p.description)
        from (select * from vendor_prices where org_id = current_org() and vendor = v.id and ended_at is null order by description limit 300) p), 'No price on file.')));
  end if;
  select coalesce(jsonb_agg(jsonb_build_object('value', key, 'label', name) order by name), '[]') into vens from (select key, name from records where org_id = current_org() and kind = 'vendor' order by name limit 2000) z;
  return jsonb_build_object('intro', 'The prices your vendors agreed to. Staff find them in Shop.',
    -- Read by the website alone: the shared word goes to the server function, which seals it
    'sites', (select coalesce(jsonb_agg(jsonb_build_object('id', s.id, 'name', r.name, 'needs', s.secret_enc is null) order by r.name), '[]') from vendor_sites s join records r on r.id = s.vendor where s.org_id = current_org() and sitemay and _vendor_sites_on()), 'note', 'Load a whole list from a file in Import, under Vendor prices.',
    'actions', case when may then jsonb_build_array(_gc_a('add', 'Add one item', 'save_vendor_price', '{}', jsonb_build_array(_gc_f('p_vendor_key', 'Vendor', 'choice', true, null, jsonb_build_object('options', vens)), _gc_f('p_item_no', 'The vendor''s item number', 'text', true), _gc_f('p_description', 'What it is', 'text', true), _gc_f('p_price', 'Price of one', 'number', true, null, '{"as":"number"}'), _gc_f('p_unit', 'Sold by', 'text', false, 'each'),
        _gc_f('p_category', 'Category', 'choice', false, null, jsonb_build_object('options', (select coalesce(jsonb_agg(distinct category), '[]') from coding_rules where org_id = current_org() and active), 'help', 'Picks the account by itself.')), _gc_f('p_contract', 'Contract or bid it comes from', 'text', false), _gc_f('p_good_through', 'Price good through', 'date', false)), '{"done":"Saved.","style":"primary"}')) else '[]'::jsonb end
      || case when sitemay then jsonb_build_array(_gc_a('site', 'Set up a vendor''s own site', 'save_vendor_site', '{}', jsonb_build_array(_gc_f('p_vendor_key', 'Vendor', 'choice', true, null, jsonb_build_object('options', vens)), _gc_f('p_address', 'Address the vendor gave you', 'url', true), _gc_f('p_from_id', 'Your number with them', 'text', true), _gc_f('p_to_id', 'Their number', 'text', true), _gc_f('p_id_kind', 'What kind of numbers', 'choice', true, 'DUNS', '{"options":["DUNS","NetworkID","DistrictID"]}')), '{"intro":"For vendors that offer connected shopping, also called cXML punchout. It stays off until you open it.","done":"Saved. Enter the shared word next."}')) else '[]'::jsonb end,
    'sections', jsonb_build_array(_gc_sec('Vendors with a price list', (select jsonb_agg(_gc_row(jsonb_build_object('id', z.key, 'title', z.name, 'detail', concat_ws(' · ', _n_words(z.n, 'item', 'items'), 'changed ' || _gc_day(z.at)), 'status', case when z.over > 0 then _n_words(z.over, 'price', 'prices') || ' ended' when z.soon is not null then 'First ends ' || _gc_day(z.soon) end, 'tone', case when z.over > 0 then 'bad' when z.soon < today + 45 then 'warn' end, 'open', jsonb_build_object('screen', 'Price lists', 'ref', z.key))) order by z.name)
        from (select r.key, r.name, count(*)::int as n, max((p.set_at at time zone _tz())::date) as at, count(*) filter (where p.good_through < today)::int as over, min(p.good_through) filter (where p.good_through >= today) as soon from vendor_prices p join records r on r.id = p.vendor where p.org_id = current_org() and p.ended_at is null group by r.key, r.name) z), 'No price list yet. Load one in Import.'),
      _gc_sec('Vendors'' own sites', (select jsonb_agg(_gc_row(jsonb_build_object('id', s.id, 'title', r.name, 'detail', split_part(s.address, '/', 3), 'status', case when s.open and _vendor_sites_on() then 'Open' when s.secret_enc is null then 'Needs the shared word' else 'Off' end, 'tone', case when s.open and _vendor_sites_on() then 'ok' else 'warn' end,
          'actions', case when not sitemay then '[]'::jsonb when s.open then jsonb_build_array(_gc_a('close', 'Turn off', 'open_vendor_site', jsonb_build_object('p_id', s.id, 'p_open', false), '[]', '{"done":"Off."}')) when _vendor_sites_on() and s.secret_enc is not null then jsonb_build_array(_gc_a('open', 'Open it', 'open_vendor_site', jsonb_build_object('p_id', s.id, 'p_open', true), '[]', '{"confirm":"Staff can leave for this site and bring a cart back. The vendor sees the district''s number and no names.","done":"Open."}')) else '[]'::jsonb end)) order by r.name)
        from vendor_sites s join records r on r.id = s.vendor where s.org_id = current_org()), 'None set up.')));
end $$;
-- Anyone with a department role may ask for a purchase, on the website and on the phone, so Shop is with the employee's own screens
create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception '0620: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;
select pg_temp.swap(f, $x$    union select 'supervisor' from me where p_stack = 'campus'$x$, $x$    union select 'shopper' from me where p_stack = 'campus' and person_rank(me.id) >= 1 and exists (select 1 from org_stacks where org_id = current_org() and stack_id = 'procurement')
    union select 'supervisor' from me where p_stack = 'campus'$x$) from unnest(array['_stack_parts_now(text)', '_stack_parts_stack_now(text)']::regprocedure[]) f;
select pg_temp.swap('_campus_app_may(text,text)', $x$if p_screen in ('Subs',$x$, $x$if p_screen in ('Shop', 'Subs',$x$);
select _register_provider('screen', 'procurement.shop', 'procurement', 'procurement_shop_screen(jsonb)', 'campus/Shop');
select _register_provider('screen', 'procurement.prices', 'procurement', 'procurement_prices_screen(jsonb)', 'business_office/Price lists');
select _register_provider('import_row', 'procurement.vendor_prices', 'procurement', 'procurement_vendor_price_row(jsonb)', 'vendor_prices');
insert into app_menu_screens (stack, screen, needs) values
  ('campus', 'Shop', array['part:shopper']::text[]),
  ('business_office', 'Price lists', array['part:work:accounts_payable', 'part:work:purchasing']::text[]);
select _register_app_screen('campus', 'Shop', 'Employee', 'Shop', 'cart', '_campus_app_may(text,text)', 24);
select _register_app_screen('business_office', 'Price lists', 'Business and Finance', 'Price lists', 'tag', '_app_menu_may(text,text)', 58);
insert into app_stack_imports (stack, kind) values
  ('business_office', 'vendor_prices');
insert into import_kinds (kind, title, description, who, columns, sort) values
  ('vendor_prices', 'Vendor prices', 'A vendor''s price list, one row for each item. Load Vendors first. A row for an item already on file replaces its price.', 'Purchasing (Specialist and above)', '[]', 182);
update import_kinds set in_pieces = true where kind = 'vendor_prices';
revoke all on function procurement_shop_screen(jsonb), procurement_prices_screen(jsonb), procurement_vendor_price_row(jsonb), vendor_site_secret_put(uuid, uuid, text), vendor_visit_details(uuid, uuid), vendor_visit_back(uuid, uuid, jsonb) from public, anon, authenticated;
grant execute on function vendor_site_secret_put(uuid, uuid, text), vendor_visit_details(uuid, uuid), vendor_visit_back(uuid, uuid, jsonb) to service_role;
select _hand_functions_to_app();
