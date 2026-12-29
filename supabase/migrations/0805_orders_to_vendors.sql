-- 0805: a purchase order goes to the vendor. On the website, Purchasing presses "Send to the vendor": the vendor's order contact gets
-- an email with a private link to the order as it stands, to read and print. The page shows what the paper order shows and nothing
-- else: no account code, no bank or tax number. Every send is on record (who, when, to which address, whether it was opened), it can
-- be sent again, and a new link ends the last one. A district can have each order go by itself when it is issued: po_send_on_issue,
-- off until it is turned on. The phone shows when an order went, and sends nothing.
-- A vendor's own sign-in (0619) stays as it is: most vendors never have one, so the link stands by itself.
-- Checks: stacks/procurement/tests/orders_to_vendors.test.sql.
create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception '0805: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

insert into settings (org_id, key, value, basis, category, label, description, value_type, owner, min_value, max_value)
select o.id, s.k, s.v, 'District choice.', 'Finance', s.l, s.d, s.t, 'cfo', s.lo, s.hi from organizations o, (values
  ('po_send_on_issue', 'false'::jsonb, 'Send each order to the vendor when it is issued', 'Yes emails the vendor''s order contact as soon as an order is approved. No waits for someone in Purchasing to press Send to the vendor. A vendor with no order contact gets nothing either way, and Purchase orders says so.', 'boolean', null::numeric, null::numeric),
  ('po_link_days', '90', 'How long an order''s link works (days)', 'The vendor opens the order from a private link in the email. After this many days it stops, and Purchasing can send a new one.', 'number', 7, 365)) s(k, v, l, d, t, lo, hi)
on conflict do nothing;
-- A new district starts with sending by hand, whatever the demo shows (0352)
select pg_temp.swap('_settings_start_unanswered()', $x$('public_bond_dashboard', 'false'),$x$, $x$('public_bond_dashboard', 'false'), ('po_send_on_issue', 'false'),$x$);
insert into authority_rules (org_id, action, role_min, note) select o.id, 'procurement.po.send', 'Clerk', 'Purchasing: send an issued order to the vendor, and keep the vendor''s order contact' from organizations o
 where not exists (select 1 from authority_rules r where r.org_id = o.id and r.action = 'procurement.po.send');

alter table vendor_profiles add column order_contact text, add column order_email text check (order_email = lower(order_email));
comment on column vendor_profiles.order_email is 'Where this vendor takes orders (0805). Payment notices go to remittance_email.';

create table po_sends (
  id uuid primary key default gen_random_uuid(), po text not null references purchase_orders(id) on delete cascade deferrable, to_email text, to_name text,
  automatic boolean not null default false, sent_by uuid references people(id) deferrable, sent_at timestamptz not null default clock_timestamp(), email uuid references email_outbox(id) on delete set null,
  token_hash text, expires_at timestamptz, opened_at timestamptz, ended_at timestamptz);
comment on table po_sends is 'Each time an order was sent to its vendor, or could not be (0805). The link itself is never kept, only its hash.';
select _org_table('po_sends');
create index po_sends_po on po_sends (org_id, po, sent_at desc);
create unique index po_sends_token on po_sends (org_id, token_hash) where token_hash is not null;
create index po_sends_email on po_sends (email);
select _legal_hold_guard_on('po_sends');
-- Read only through the functions below; no policy lets a screen read it

-- Sends one order. Says whether an email will really go: a demo keeps it, and past the district's daily limit it is kept too.
create function _send_order(p_po text, p_name text, p_email text, p_auto boolean) returns jsonb language plpgsql security definer set search_path = public as $$
declare o purchase_orders; s po_sends; tok text := _sig_new_token(); mail uuid; st text; demo boolean; url text; till timestamptz := now() + make_interval(days => coalesce(setting_num('po_link_days'), 90)::int);
begin
  select * into o from purchase_orders where id = p_po;
  if nullif(trim(p_email), '') is null then
    insert into po_sends (po, automatic, sent_by) values (p_po, p_auto, case when not p_auto then current_person_id() end);
    return jsonb_build_object('sent', false);
  end if;
  url := _portal_link('vendor', 'order/' || tok);
  mail := _queue_email('purchasing:order', null, p_email, p_name, format('Purchase order %s from %s', o.id, _district_display()),
    format(E'Hello%s,\n\n%s has sent you purchase order %s, for %s.\n\nOpen the link to read it and print it. The link works until %s.\n\nPut %s on the packing slip and the invoice. The district is exempt from sales tax. If something on the order is wrong, call the district before you ship.\n\nThe district will never ask for a bank account by email.',
      coalesce(' ' || nullif(split_part(trim(p_name), ' ', 1), ''), ''), _district_display(), o.id, money_text(o.amount), to_char(till at time zone _tz(), 'FMMonth FMDD, YYYY'), o.id), url, 'Open the order');
  select status into st from email_outbox where id = mail;
  demo := (select kind <> 'district' from organizations where id = current_org());
  update po_sends set ended_at = now() where po = p_po and ended_at is null and token_hash is not null and (demo or st is distinct from 'Skipped');   -- one live link to an order
  insert into po_sends (po, to_email, to_name, automatic, sent_by, email, token_hash, expires_at, ended_at)
    values (p_po, lower(trim(p_email)), nullif(trim(p_name), ''), p_auto, case when not p_auto then current_person_id() end, mail, _sig_hash(tok), till, case when not demo and st is not distinct from 'Skipped' then now() end) returning * into s;
  return jsonb_build_object('sent', demo or st is distinct from 'Skipped', 'id', s.id) || case when demo then jsonb_build_object('demo_link', url) else '{}' end;
end $$;

create function send_order_to_vendor(p_po text, p_email text, p_name text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('procurement.po.send', dept_for('purchasing')); o purchase_orders; em text := lower(trim(coalesce(p_email, ''))); r jsonb; was text;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into o from purchase_orders where id = p_po for update;
  if o.id is null or o.status <> 'Issued' then return refuse('procurement.po.send', case when o.id is null then 'That order is not on the list. Open the list again.' else format('%s is %s, so it isn''t sent. Only an open order is.', p_po, lower(o.status)) end, p_po); end if;
  if em !~ '^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$' then return refuse('procurement.po.send', 'That is not a whole email address. Enter the one where the vendor takes orders, like orders@vendor.example.', p_po); end if;
  if exists (select 1 from people where lower(email) = em and active) then return refuse('procurement.po.send', 'That is a district employee''s address. Enter the vendor''s own.', p_po); end if;
  if exists (select 1 from po_sends s where s.po = p_po and s.to_email = em and s.ended_at is null and s.sent_at > now() - interval '10 minutes') then return jsonb_build_object('allowed', false, 'reason', 'One just went there. Wait ten minutes before you send another.'); end if;
  r := _send_order(p_po, p_name, em, false);
  if not (r ->> 'sent')::boolean then return refuse('procurement.po.send', 'The email could not go: the district has reached its daily email limit. Send it again tomorrow, or raise the limit in Settings.', p_po); end if;
  select order_email into was from vendor_profiles where vendor = o.vendor;
  insert into vendor_profiles (vendor, order_email, order_contact) values (o.vendor, em, nullif(trim(p_name), ''))
    on conflict (vendor) do update set order_email = excluded.order_email, order_contact = coalesce(excluded.order_contact, case when vendor_profiles.order_email = excluded.order_email then vendor_profiles.order_contact end);
  perform write_audit('procurement.po.send', 'Allowed', format('%s sent to %s%s', p_po, em, case when was is distinct from em then ', kept as the vendor''s order contact' else '' end));
  return a || r || jsonb_build_object('id', p_po);
end $$;

-- By itself when an order is issued, only where the district turned that on
create function procurement_on_po_released(p_event bigint) returns void language plpgsql security definer set search_path = public as $$
declare o purchase_orders; f vendor_profiles;
begin
  if not coalesce((_setting('po_send_on_issue') #>> '{}')::boolean, false) then return; end if;
  select * into o from purchase_orders where id = (select payload ->> 'po' from events where id = p_event);
  if o.id is null or o.status <> 'Issued' or exists (select 1 from po_sends where po = o.id) then return; end if;
  select * into f from vendor_profiles where vendor = o.vendor;
  perform _send_order(o.id, f.order_contact, f.order_email, true);
end $$;
insert into subscriptions (stack, pattern, purpose, handler) values ('procurement', 'procurement.po.released', 'Email the order to the vendor, where the district turned that on', 'procurement_on_po_released');

-- What became of one send, in words. "part" is what the phone and the list show: the newest.
create function _po_send_words(s po_sends) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('on', (s.sent_at at time zone _tz())::date, 'ok', coalesce(e.status in ('Queued', 'Sending', 'Sent'), false), 'opened', s.opened_at is not null,
    'words', case when s.to_email is null then 'Not sent: no order contact on file for this vendor.'
      when e.status = 'Failed' then format('The email to %s didn''t go through. Check the address.', s.to_email)
      when e.status = 'Skipped' then format('Not sent to %s: %s', s.to_email, coalesce(e.error, 'the email was skipped.'))
      else format('Sent to %s on %s%s%s', s.to_email, _gc_day((s.sent_at at time zone _tz())::date), case when s.automatic then ' when it was issued' else coalesce(' by ' || (select full_name from people where id = s.sent_by), '') end,
        case when s.opened_at is not null then '. Opened ' || _gc_day((s.opened_at at time zone _tz())::date) else '. Not opened yet' end) end
      || case when s.to_email is not null and exists (select 1 from po_change_orders c where c.po = s.po and c.approved_at > s.sent_at) then ' The order changed after that.' else '' end)
    from (select 1) one left join email_outbox e on e.id = s.email $$;
create function _po_sent(p_po text) returns jsonb language sql stable security definer set search_path = public as $$
  select _po_send_words(s) from po_sends s where s.po = p_po order by s.sent_at desc limit 1 $$;
-- For the website: the newest send of every open order, or one order's whole history with who takes the vendor's orders
create function order_sends(p_po text default null) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare o purchase_orders; may boolean := current_person_id() is not null and check_authority(current_person_id(), 'procurement.po.send', dept_for('purchasing')) is null;
begin
  if coalesce(current_level(), -1) not between 1 and 5 then return jsonb_build_object('allowed', false, 'reason', 'Sign in with your own staff account.'); end if;
  if p_po is null then
    return jsonb_build_object('allowed', true, 'may', may, 'sent', (select coalesce(jsonb_object_agg(p.id, _po_sent(p.id)), '{}') from purchase_orders p where p.status = 'Issued' and exists (select 1 from po_sends s where s.po = p.id) and (_po_visible(p) or reads_all())));
  end if;
  select * into o from purchase_orders where id = p_po;
  if o.id is null or not (_po_visible(o) or reads_all()) then return jsonb_build_object('allowed', false, 'reason', format('No order %s that you can see.', p_po)); end if;
  return jsonb_build_object('allowed', true, 'may', may and o.status = 'Issued', 'contact', (select jsonb_build_object('name', f.order_contact, 'email', f.order_email) from vendor_profiles f where f.vendor = o.vendor),
    'history', (select coalesce(jsonb_agg(_po_send_words(s) order by s.sent_at desc), '[]') from po_sends s where s.po = p_po));
end $$;

-- ---------------------------------------------------------------- the vendor's page. The link names the district and the order, and nothing else opens it.
create function public_order_open(p_token text) returns jsonb language plpgsql security definer set search_path = public as $$
declare oid uuid; s po_sends; o purchase_orders; why text := 'This link isn''t valid. It may be from an older email, or it was copied only in part.';
begin
  begin oid := split_part(coalesce(p_token, ''), '.', 1)::uuid; exception when others then return jsonb_build_object('allowed', false, 'reason', why); end;
  if length(split_part(p_token, '.', 2)) < 40 then return jsonb_build_object('allowed', false, 'reason', why); end if;
  perform set_config('k12.org', oid::text, true);
  select * into s from po_sends where token_hash = _sig_hash(p_token);
  if s.id is null then return jsonb_build_object('allowed', false, 'reason', why); end if;
  if s.ended_at is not null then return jsonb_build_object('allowed', false, 'reason', 'The district sent this order again. Open the link in the newest email.'); end if;
  if s.expires_at < now() then return jsonb_build_object('allowed', false, 'reason', 'This link has expired. Ask the district to send the order again.'); end if;
  select * into o from purchase_orders where id = s.po;
  update po_sends set opened_at = now() where id = s.id and opened_at is null;
  return jsonb_strip_nulls(jsonb_build_object('allowed', true, 'district', _district_display(), 'id', o.id, 'issued', (o.issued_at at time zone _tz())::date, 'issued_by', (select full_name from people where id = o.issued_by),
    'vendor', (select name from records where id = o.vendor), 'vendor_key', (select key from records where id = o.vendor), 'department', coalesce((select u.name from org_units u where u.id = o.department), o.department),
    'title', (select q.title from requisitions q where q.id = o.requisition), 'contract', (select format('%s, %s', c.key, c.name) from records c where c.id = o.contract), 'amount', o.amount,
    'state', case o.status when 'Cancelled' then 'cancelled' when 'Closed' then 'closed' when 'Received' then 'received' else 'open' end, 'changed', (select max((c.approved_at at time zone _tz())::date) from po_change_orders c where c.po = o.id),
    'until', case when o.blanket then o.blanket_ends end, 'works_until', (s.expires_at at time zone _tz())::date,
    'lines', case when o.lined then (select jsonb_agg(jsonb_build_object('line_no', coalesce(l.line_no, l.n), 'name', coalesce(l.description, i.name), 'qty', l.qty, 'unit', coalesce(l.unit, 'each'), 'unit_price', l.unit_cost,
        'amount', coalesce(l.amount, round(l.qty * l.unit_cost, 2)), 'deliver_to', w.name) order by coalesce(l.line_no, l.n)) from (select z.*, row_number() over (order by z.id) n from _po_lines(o.id) z) l left join records i on i.id = l.item left join records w on w.id = l.location) end));
end $$;

-- The phone shows when it went; sending stays on the website. That screen reads as the person, so it asks this
create function app_order_sent(p_po text) returns text language sql stable security definer set search_path = public as $$
  select _po_sent(p.id) ->> 'words' from purchase_orders p where p.id = p_po and coalesce(current_level(), -1) between 1 and 5 and (_po_visible(p) or reads_all()) $$;
do $$ begin
  perform pg_temp.swap('business_app_screen(text,text)', $x$jsonb_build_array('Blanket order ends', business_app_day(o.blanket_ends))),$x$, $x$jsonb_build_array('Blanket order ends', business_app_day(o.blanket_ends)),
                                     jsonb_build_array('Sent to the vendor', app_order_sent(o.id))),$x$);
  perform pg_temp.swap('business_app_screen(text,text)', 'Changing it and releasing against a blanket order happen on the website.', 'Sending it to the vendor, changing it and releasing against a blanket order happen on the website.');
end $$;

do $$ declare f text; begin
  foreach f in array array['_send_order(text, text, text, boolean)', 'send_order_to_vendor(text, text, text)', 'procurement_on_po_released(bigint)', '_po_send_words(po_sends)', '_po_sent(text)', 'order_sends(text)', 'app_order_sent(text)', 'public_order_open(text)'] loop
    execute format('revoke all on function %s from public, anon, authenticated', f);
  end loop;
end $$;
grant execute on function send_order_to_vendor(text, text, text), order_sends(text), app_order_sent(text) to authenticated;
grant execute on function public_order_open(text) to anon, authenticated;
select _hand_functions_to_app();
