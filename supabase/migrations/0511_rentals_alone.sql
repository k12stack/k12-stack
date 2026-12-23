-- 0511: Facility Rental by itself.
--
-- What stopped a district from starting with Facility Rental alone:
--   - a group could be on file only if it signed itself up online, so nobody could book for one that phoned, and bookings
--     already promised could not be loaded;
--   - no screen closed an event, so damage was never recorded and a deposit never went back (true of a full district too);
--   - a new district had no equipment to rent and no way to add any;
--   - a payment taken by the finance program could not be brought back.

create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception 'rentals alone: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

-- ---------- groups staff add ----------
alter table rental_orgs add column contact_name text, add column contact_email text, add column contact_phone text;
grant select (contact_name, contact_email, contact_phone) on rental_orgs to authenticated;

-- Adds a group, or changes how to reach it. A new one waits as Pending, whatever the sheet says: a person still looks at its
-- insurance certificate and presses Verify. For one already verified, rate class and insurance change only on that screen
create function save_rental_org(p_name text, p_contact_name text default null, p_email text default null, p_phone text default null, p_rate_class text default null, p_insurance_expires date default null, p_note text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; o rental_orgs; nm text := left(trim(coalesce(p_name, '')), 120); em text := nullif(lower(trim(p_email)), ''); cls text;
begin
  a := authorize('rentals.org.verify', dept_for('rentals'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  if nm = '' then return refuse('rentals.org.save', 'Give the group''s name.', null); end if;
  if em is not null and em !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$' then return refuse('rentals.org.save', 'That email address is not complete.', nm); end if;
  select c into cls from unnest(array['Nonprofit', 'Commercial', 'District partner']) c where lower(c) = lower(trim(coalesce(nullif(trim(p_rate_class), ''), 'Nonprofit')));
  if cls is null then return refuse('rentals.org.save', 'Rate class is Nonprofit, Commercial or District partner.', nm); end if;
  select * into o from rental_orgs where lower(name) = lower(nm) order by created_at limit 1 for update;
  if not found then
    insert into rental_orgs (name, rate_class, insurance_expires, contact_name, contact_email, contact_phone, note)
      values (nm, cls, p_insurance_expires, left(nullif(trim(p_contact_name), ''), 120), em, left(nullif(trim(p_phone), ''), 30), nullif(trim(p_note), '')) returning * into o;
    perform _publish('rentals.org.registered', jsonb_build_object('org', o.id), null);
    return a || jsonb_build_object('org', o.id, 'status', o.status, 'new', true);
  end if;
  update rental_orgs set contact_name = coalesce(left(nullif(trim(p_contact_name), ''), 120), contact_name), contact_email = coalesce(em, contact_email), contact_phone = coalesce(left(nullif(trim(p_phone), ''), 30), contact_phone),
      note = coalesce(nullif(trim(p_note), ''), note),
      rate_class = case when status = 'Pending' and nullif(trim(p_rate_class), '') is not null then cls else rate_class end,
      insurance_expires = case when status = 'Pending' then coalesce(p_insurance_expires, insurance_expires) else insurance_expires end
    where id = o.id;
  return a || jsonb_build_object('org', o.id, 'status', o.status, 'new', false);
end $$;

do $do$
begin
  -- A group staff put on file, whose contact later signs in with that same address, joins its own record instead of a second one
  perform pg_temp.swap('_register_renter(text,text,text,text)', $x$  insert into rental_orgs (name) values (left(trim(p_org_name), 120)) returning id into oid;$x$,
    $x$  select id into oid from rental_orgs o where contact_email = lower(auth.jwt() ->> 'email') and not coalesce((auth.jwt() ->> 'is_anonymous')::boolean, false)
    and not exists (select 1 from renter_accounts x where x.org = o.id) order by created_at limit 1;
  if oid is null then insert into rental_orgs (name) values (left(trim(p_org_name), 120)) returning id into oid; end if;$x$);
  perform pg_temp.swap('_register_renter(text,text,text,text)', $x$'org', oid, 'status', 'Pending')$x$, $x$'org', oid, 'status', (select status from rental_orgs where id = oid))$x$);
  -- Damage below zero would have raised the refund
  perform pg_temp.swap('complete_reservation(text,numeric,text)', $x$  if coalesce(p_damage, 0) > 0 and$x$, $x$  if coalesce(p_damage, 0) < 0 then return jsonb_build_object('allowed', false, 'reason', 'Damage is zero or more.'); end if;
  if coalesce(p_damage, 0) > 0 and$x$);
end $do$;

-- ---------- equipment to rent ----------
create function save_rental_equipment(p_name text, p_rate numeric, p_unit text default 'flat') returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; k text := trim(both '-' from left(regexp_replace(lower(trim(coalesce(p_name, ''))), '[^a-z0-9]+', '-', 'g'), 60)); u text := lower(trim(coalesce(p_unit, 'flat')));
begin
  a := authorize('rentals.venue.save', dept_for('rentals'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  u := case when u in ('flat', 'event', 'each', 'per event', '') then 'flat' when u in ('hour', 'hourly', 'per hour') then 'hour' end;
  if k = '' then return refuse('rentals.equipment.save', 'Name the equipment.', null); end if;
  if u is null then return refuse('rentals.equipment.save', 'Charge it by the event (flat) or by the hour (hour).', p_name); end if;
  if coalesce(p_rate, -1) < 0 then return refuse('rentals.equipment.save', 'The price is zero or more.', p_name); end if;
  k := coalesce((select id from rental_equipment where lower(name) = lower(trim(p_name)) limit 1), k);
  insert into rental_equipment (id, name, rate, unit) values (k, trim(p_name), p_rate, u) on conflict (org_id, id) do update set name = excluded.name, rate = excluded.rate, unit = excluded.unit;
  return a || jsonb_build_object('id', k);
end $$;

-- ---------- payments another program took ----------
create function _load_rental_payment(r jsonb) returns text language plpgsql security definer set search_path = public as $$
declare rid text := upper(_cell(r, 'reservation')); m text := _cell(r, 'method'); d date := coalesce(_cell(r, 'received_on')::date, _access_today()); amt numeric := _cell(r, 'amount')::numeric; res jsonb;
begin
  if not exists (select 1 from reservations where id = rid) then raise exception 'There is no booking numbered %.', rid; end if;
  if d > _access_today() then raise exception 'received_on is in the future.'; end if;
  select x into m from unnest(array['Check', 'ACH', 'Card (processor)', 'Cash', 'Purchase order']) x where lower(x) = lower(coalesce(m, 'Check')) or (lower(m) in ('card', 'credit card') and x = 'Card (processor)');
  if m is null then raise exception 'Method is Check, ACH, Card, Cash or Purchase order.'; end if;
  if exists (select 1 from rental_payments where reservation = rid and amount = amt and reference = _cell(r, 'reference')) then return format('%s: payment %s is already on file', rid, _cell(r, 'reference')); end if;
  res := _ok(record_rental_payment(rid, amt, m, _cell(r, 'reference')));
  update rental_payments set received_at = d::timestamp at time zone _tz() where id = (select max(id) from rental_payments where reservation = rid) and d < _access_today();
  return format('%s paid $%s, balance $%s', rid, to_char(amt, 'FM999,999,990.00'), to_char((res ->> 'balance')::numeric, 'FM999,999,990.00'));
end $$;

do $do$
begin
  perform pg_temp.swap('_import_row(text,jsonb)', $x$  when 'mfa_rules' then$x$, $x$  when 'rental_groups' then
    res := _ok(save_rental_org(_cell(r,'organization'), _cell(r,'contact_name'), _cell(r,'email'), _cell(r,'phone'), _cell(r,'rate_class'), _cell(r,'insurance_expires')::date, _cell(r,'note')));
    return _cell(r,'organization') || case when not (res ->> 'new')::boolean then ' updated' else ' added. Check its insurance, then press Verify on Organizations' end;
  when 'rental_equipment' then
    perform _ok(save_rental_equipment(_cell(r,'name'), _cell(r,'rate')::numeric, _cell(r,'unit')));
    return 'Saved ' || _cell(r,'name');
  when 'rental_payments' then return _load_rental_payment(r);
  when 'mfa_rules' then$x$);
  -- A booking on a sheet may name its school either way, and a missing group says which sheet adds it
  perform pg_temp.swap('_import_row(text,jsonb)', $x$raise exception 'No registered organization named %', _cell(r,'organization'); end if;$x$,
    $x$raise exception 'No registered organization named %. Load it on Rental groups first.', _cell(r,'organization'); end if;$x$);
end $do$;

-- The sheets, as scripts/import_spec.py has them: rental_groups rental_equipment rental_payments
insert into import_kinds (kind, title, description, who, columns, sort) values
  ('rental_groups', 'Rental groups', 'Outside groups that rent from you. Each new one waits as Pending until a person looks at its insurance certificate and presses Verify. Load this before Reservations.', 'Facility Rentals (Specialist and above)', '[{"name": "organization", "required": true, "type": "text", "help": "", "example": "Northside Youth Soccer"}, {"name": "contact_name", "required": false, "type": "text", "help": "", "example": "Cody Lane"}, {"name": "email", "required": false, "type": "email", "help": "When this person signs in to book online with the same address, they find the group.", "example": "cody@league.example"}, {"name": "phone", "required": false, "type": "text", "help": "", "example": "555-0100"}, {"name": "rate_class", "required": false, "type": "Nonprofit | Commercial | District partner", "help": "Blank means Nonprofit.", "example": "Nonprofit"}, {"name": "insurance_expires", "required": false, "type": "date YYYY-MM-DD", "help": "The day the certificate runs out.", "example": "2027-06-30"}, {"name": "note", "required": false, "type": "text", "help": "", "example": ""}]'::jsonb, 97),
  ('rental_equipment', 'Equipment to rent', 'What a group can add to a booking, and the price. A name already on the list gets its new price.', 'Facility Rentals (Manager and above)', '[{"name": "name", "required": true, "type": "text", "help": "", "example": "Projector and screen"}, {"name": "rate", "required": true, "type": "money", "help": "", "example": "45.00"}, {"name": "unit", "required": false, "type": "flat | hour", "help": "flat is once for the event. Blank means flat.", "example": "flat"}]'::jsonb, 98),
  ('rental_payments', 'Rental payments received', 'Payments your finance office or card processor took for bookings here. Each lowers the balance on its booking. The same booking, amount and reference counts once.', 'Facility Rentals staff', '[{"name": "reservation", "required": true, "type": "booking number", "help": "", "example": "RES-1001"}, {"name": "amount", "required": true, "type": "money", "help": "", "example": "250.00"}, {"name": "method", "required": false, "type": "Check | ACH | Card | Cash | Purchase order", "help": "Blank means Check.", "example": "Check"}, {"name": "reference", "required": true, "type": "text", "help": "The check, receipt or journal number. Never a card number.", "example": "CK-4410"}, {"name": "received_on", "required": false, "type": "date YYYY-MM-DD", "help": "Blank means today.", "example": "2026-11-04"}]'::jsonb, 99)
on conflict (kind) do update set title = excluded.title, description = excluded.description, who = excluded.who, columns = excluded.columns, sort = excluded.sort;
insert into app_stack_imports (stack, kind) values ('facility_rentals', 'rental_groups'), ('facility_rentals', 'rental_equipment'), ('facility_rentals', 'rental_payments') on conflict do nothing;
update import_kinds set in_pieces = true where kind in ('rental_groups', 'rental_equipment', 'rental_payments');

select _hand_functions_to_app();
