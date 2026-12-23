-- 0522: the Information Technology Stack, used by itself (work order 2026-12-23, start a district; findings in
-- alone/technology.json).
--
-- What was wrong, each seen in a district with only this stack on: every restock stopped at a budget of $0.00 that nobody can
-- load, or waited for a Purchasing office that is not there; supplies on the shelf could not be entered at all; tickets from
-- the old help desk could only be typed; and the Network screen failed when no network gear was on file.
--
-- What is built: with Business and Finance off, the department's approval is the last step K12 Stack takes. The purchase then
-- goes to the district's own purchasing office, which checks the money and the law; its order number is written on the request,
-- and receiving it puts the stock on the shelf. Nothing here changes while Business and Finance is on.

create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception 'technology alone: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

-- ---------- 1. a purchase the district's own purchasing office orders ----------
alter table requisitions add column outside boolean not null default false;
alter table purchase_orders add column outside boolean not null default false;
comment on column requisitions.outside is 'Asked for while Business and Finance was off: the district''s own purchasing office checks the money and the law, and places the order (0522).';
do $do$ declare c text; begin   -- an account is still required for every purchase Business and Finance handles
  select conname into strict c from pg_constraint where conrelid = 'requisitions'::regclass and contype = 'c' and pg_get_constraintdef(oid) = $x$CHECK (((account IS NOT NULL) OR (status = 'Needs coding'::text)))$x$;
  execute format('alter table requisitions drop constraint %I', c);
end $do$;
alter table requisitions add constraint requisitions_account_check check (account is not null or status = 'Needs coding' or outside);
alter table purchase_orders alter column account drop not null;
alter table purchase_orders add constraint purchase_orders_account_check check (account is not null or outside);

do $do$ begin
  -- asking
  perform pg_temp.swap('request_restock(text,numeric)', $x$ven uuid; acct uuid; ev bigint; qty numeric;
begin$x$, $x$ven uuid; acct uuid; ev bigint; qty numeric; out_ boolean := not _stack_on('procurement'); dep text;
begin$x$);
  perform pg_temp.swap('request_restock(text,numeric)', $x$  ven := record_id('vendor', it.data ->> 'vendor'); acct := record_id('account_code', it.data ->> 'account');$x$,
$x$  if coalesce(inv.unit_cost, 0) <= 0 then return jsonb_build_object('allowed', false, 'reason', 'This supply has no unit cost. Add one first.'); end if;
  if it.data ->> 'vendor' is null then return jsonb_build_object('allowed', false, 'reason', 'This supply has no vendor. Add who you buy it from first.'); end if;
  if it.data ->> 'account' is null and not out_ then return jsonb_build_object('allowed', false, 'reason', 'This supply has no account to charge. Add one first.'); end if;
  dep := coalesce(it.data ->> 'department', 'technology');
  ven := record_id('vendor', it.data ->> 'vendor'); acct := record_id('account_code', it.data ->> 'account');$x$);
  perform pg_temp.swap('request_restock(text,numeric)', $x$status, note, requested_by, source)$x$, $x$status, note, requested_by, source, outside)$x$);
  perform pg_temp.swap('request_restock(text,numeric)', $x$trim_scale(qty)), it.data ->> 'department', acct,$x$, $x$trim_scale(qty)), dep, acct,$x$);
  perform pg_temp.swap('request_restock(text,numeric)', $x$trim_scale(inv.reorder_point)), me, 'Recommendation')$x$, $x$trim_scale(inv.reorder_point)), me, 'Recommendation', out_)$x$);
  perform pg_temp.swap('request_restock(text,numeric)', $x$'qty', qty, 'department', it.data ->> 'department')$x$, $x$'qty', qty, 'department', dep)$x$);
  -- approving: the department's own authority check is unchanged (its limit, and never one's own request)
  perform pg_temp.swap('approve_department_requisition(text,text)', $x$  select * into c from requisition_checks(q.vendor, q.account, q.amount);
  update requisitions set$x$, $x$  if q.outside then return _approve_outside(q, p_note); end if;   -- 0522: Business and Finance was off when it was asked for
  select * into c from requisition_checks(q.vendor, q.account, q.amount);
  update requisitions set$x$);
  -- the recommendation says what was not checked
  perform pg_temp.swap('recommend_requisition(text)', $x$  if stage = 'department' then
    if q.amount > avail then$x$, $x$  if stage = 'department' then
    if q.outside then
      reasons := reasons || jsonb_build_object('ok', null, 'text', 'Budget: not checked here, because Business and Finance is off. Your finance office checks it before it orders.');
    elsif q.amount > avail then$x$);
  perform pg_temp.swap('recommend_requisition(text)', $x$      ' After you approve, Finance checks it against contracts and procurement law before a purchase order is issued.');$x$,
$x$      case when q.outside then ' After you approve, send it to your purchasing office. Write their order number here when they place it.'
           else ' After you approve, Finance checks it against contracts and procurement law before a purchase order is issued.' end);$x$);
  perform pg_temp.swap('recommend_requisition(text)', $x$else format('Approve. %s fits the budget and matches recent use.', money_text(q.amount)) end;$x$,
$x$when q.outside then format('Approve if you agree. It comes to %s. The budget is not checked here.', money_text(q.amount))
                    else format('Approve. %s fits the budget and matches recent use.', money_text(q.amount)) end;$x$);
  perform pg_temp.swap('recommend_requisition(text)', $x$when warn > 0 then 'Approve if you agree with the note below. The budget is there.'$x$, $x$when warn > 0 and q.outside then 'Approve if you agree with the note below.'
                    when warn > 0 then 'Approve if you agree with the note below. The budget is there.'$x$);
  perform pg_temp.swap('recommend_requisition(text)', $x$  else
    reasons := reasons || jsonb_build_object('ok', true, 'text', format('%s for %s is approved and the money is set aside$x$, $x$  elsif q.outside then
    reasons := reasons || jsonb_build_object('ok', true, 'text', format('%s is approved by the department for %s. Send it to your purchasing office.', q.id, money_text(p.amount)))
      || jsonb_build_object('ok', null, 'text', 'Money and procurement law: checked by your purchasing office, not here.')
      || case when l_item is null then '[]'::jsonb else jsonb_build_array(jsonb_build_object('ok', true, 'text', format('Order %s of %s at %s each, from %s.', trim_scale(l_qty), l_name, money_text(l_cost), ven))) end
      || jsonb_build_object('ok', true, 'text', 'When it arrives, receive it here. The stock goes up by itself.');
    verdict := 'Place the order'; summary := 'Send this to your purchasing office, then write their order number here.';
  else
    reasons := reasons || jsonb_build_object('ok', true, 'text', format('%s for %s is approved and the money is set aside$x$);
  -- Writing down another office's order number is not placing an order, so whoever may ask may write it, and so may the person
  -- who approved it. This permission is given only because Business and Finance is off.
  perform pg_temp.swap('place_purchase_order(text,text,text)', $x$  if not has_capability(me, coalesce(app, '-') || '.purchase.place') then$x$,
$x$  if not has_capability(me, coalesce(app, '-') || '.purchase.place') and not (p.outside and (has_capability(me, coalesce(app, '-') || '.requisition.submit') or has_capability(me, coalesce(app, '-') || '.requisition.approve'))) then$x$);
  perform pg_temp.swap('place_purchase_order(text,text,text)', $x$  if me = p.issued_by then$x$, $x$  if me = p.issued_by and not p.outside then$x$);
  perform pg_temp.swap('place_purchase_order(text,text,text)', $x$'Enter the vendor''s order confirmation number.'$x$, $x$case when p.outside then 'Enter the order number your purchasing office gave it.' else 'Enter the vendor''s order confirmation number.' end$x$);
  -- Purchasing puts received goods in stock. With Purchasing off, receiving does it here, once
  perform pg_temp.swap('receive_po(text,text)', $x$  update purchase_orders set status = 'Received', received_by = me, received_at = now() where id = p.id;$x$,
$x$  update purchase_orders set status = 'Received', received_by = me, received_at = now() where id = p.id;
  if not _stack_on('procurement') then
    update inventory i set on_hand = i.on_hand + (l.qty - l.received_qty), unit_cost = l.unit_cost from requisition_lines l
     where l.requisition = p.requisition and l.received_qty < l.qty and i.item = l.item and i.location = l.location;
    update requisition_lines set received_qty = qty where requisition = p.requisition and received_qty < qty;
  end if;$x$);
  -- the phone's list
  perform pg_temp.swap('technology_app_purchasing()', $x$    'can_place', caps ? 'technology.purchase.place',$x$, $x$    'outside', not _stack_on('procurement'),   -- Business and Finance is off: the district's own purchasing office orders (0522)
    'can_place', caps ? 'technology.purchase.place' or (not _stack_on('procurement') and (caps ? 'technology.requisition.submit' or caps ? 'technology.requisition.approve')),$x$);
  perform pg_temp.swap('technology_app_purchasing()', $x$      select q.id, q.title, q.amount, q.status, q.note, q.created_at,$x$, $x$      select q.id, q.title, q.amount, q.status, q.note, q.created_at, q.outside,$x$);
  perform pg_temp.swap('technology_app_purchasing()', $x$(_te_app_stage(q, p) = 'order' and caps ? 'technology.purchase.place')$x$, $x$(_te_app_stage(q, p) = 'order' and (caps ? 'technology.purchase.place' or q.outside))$x$);
end $do$;

create function _approve_outside(q requisitions, p_note text) returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); po_ text; ev bigint; note_ text; thr numeric := board_threshold();
begin
  note_ := 'Approved by the department. Send it to your purchasing office. The budget and procurement law are not checked here.'
        || case when thr is not null and q.amount >= thr then format(' At %s or more your Board approves it before it is ordered.', money_text(thr)) else '' end;
  insert into purchase_orders (requisition, department, account, vendor, amount, issued_by, outside)
    values (q.id, q.department, q.account, q.vendor, q.amount, me, true) returning id into po_;
  update requisitions set dept_approved_by = me, dept_approved_at = now(), dept_note = nullif(trim(p_note), ''), status = 'PO issued', note = note_ where id = q.id;
  perform _record_decision('requisition', q.id, 'department', 'Approved', p_note);
  ev := _publish('technology.requisition.approved', jsonb_build_object('requisition', q.id, 'status', 'PO issued', 'amount', q.amount, 'outside', true), q.trace);
  update purchase_orders set trace = ev where id = po_;
  perform recommend_requisition(q.id);
  return jsonb_build_object('allowed', true, 'status', 'PO issued', 'outside', true, 'note', note_, 'event', ev);
end $$;

-- ---------- 2. supplies on the shelf ----------
-- Adds a supply or changes one. Who: whoever may already count and adjust Technology's stock
create function save_supply(p_key text, p_name text, p_location_key text, p_on_hand numeric default 0, p_reorder_point numeric default 0, p_reorder_qty numeric default 0,
                            p_unit_cost numeric default 0, p_vendor text default null, p_account_key text default null, p_unit text default null, p_lead_days int default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); it records; k text := upper(trim(coalesce(p_key, ''))); ven records; acct text; loc uuid; d jsonb; fin boolean := _stack_on('procurement'); vk text;
begin
  if not has_capability(me, 'technology.inventory.adjust') then return refuse('technology.inventory.adjust', 'Changing stock needs "Adjust stock and reorder points".', k); end if;
  if k !~ '^[A-Z0-9][A-Z0-9._-]{0,39}$' then return refuse('technology.inventory.adjust', 'A supply number uses letters, digits, dots and dashes, like T-BULB.', k); end if;
  if coalesce(trim(p_name), '') = '' then return refuse('technology.inventory.adjust', 'Give the supply a name.', k); end if;
  if least(coalesce(p_on_hand, 0), coalesce(p_reorder_point, 0), coalesce(p_reorder_qty, 0), coalesce(p_unit_cost, 0)) < 0 then return refuse('technology.inventory.adjust', 'Counts and costs can''t be less than zero.', k); end if;
  if p_lead_days is not null and p_lead_days not between 0 and 365 then return refuse('technology.inventory.adjust', 'Days for delivery are between 0 and 365.', k); end if;
  select * into it from records where kind = 'item' and upper(key) = k;
  if it.id is not null and it.data ->> 'department' is distinct from 'technology' then return refuse('technology.inventory.adjust', format('%s is already another department''s item. Use a different number.', k), k); end if;
  select id into loc from records where kind = 'location' and key = p_location_key;
  if loc is null then return refuse('technology.inventory.adjust', format('There is no place %s. Load your schools and buildings first.', coalesce(p_location_key, '(blank)')), k); end if;
  if nullif(trim(p_vendor), '') is not null then
    select * into ven from records where kind = 'vendor' and (lower(key) = lower(trim(p_vendor)) or lower(name) = lower(trim(p_vendor))) order by (lower(key) = lower(trim(p_vendor))) desc limit 1;
    if ven.id is null and fin then return refuse('technology.inventory.adjust', format('There is no vendor %s. Purchasing adds vendors.', trim(p_vendor)), k); end if;
    if ven.id is null then   -- no Purchasing here to add vendors: keep the name. It carries no payment details, and whoever added it can never pay it
      vk := 'V-' || left(trim(both '-' from regexp_replace(upper(trim(p_vendor)), '[^A-Z0-9]+', '-', 'g')), 30);
      if vk = 'V-' then return refuse('technology.inventory.adjust', 'Give the vendor''s name.', k); end if;
      if exists (select 1 from records where kind = 'vendor' and key = vk) then vk := vk || '-' || substr(md5(lower(trim(p_vendor))), 1, 4); end if;
      perform _ok(save_record('vendor', vk, trim(p_vendor), jsonb_build_object('added_by', 'technology')));
      select * into ven from records where kind = 'vendor' and key = vk;
    end if;
  end if;
  if nullif(trim(p_account_key), '') is not null then
    select key into acct from records where kind = 'account_code' and key = trim(p_account_key);
    if acct is null and fin then return refuse('technology.inventory.adjust', format('There is no account code %s.', trim(p_account_key)), k); end if;
  end if;
  d := coalesce(it.data, '{}') || jsonb_strip_nulls(jsonb_build_object('department', 'technology', 'vendor', ven.key, 'account', acct,
         'account_not_checked', case when acct is null then nullif(trim(p_account_key), '') end, 'unit', nullif(trim(p_unit), ''), 'lead_days', p_lead_days));
  perform _ok(save_record('item', coalesce(it.key, k), trim(p_name), d));
  select * into it from records where kind = 'item' and key = coalesce(it.key, k);
  insert into inventory (item, location, on_hand, reorder_point, reorder_qty, unit_cost) values (it.id, loc, coalesce(p_on_hand, 0), coalesce(p_reorder_point, 0), coalesce(p_reorder_qty, 0), coalesce(p_unit_cost, 0))
    on conflict (item, location) do update set on_hand = excluded.on_hand, reorder_point = excluded.reorder_point, reorder_qty = excluded.reorder_qty, unit_cost = excluded.unit_cost;
  perform write_audit('technology.inventory.adjust', 'Allowed', format('%s saved: on hand %s', k, p_on_hand));
  return jsonb_build_object('allowed', true, 'key', it.key);
end $$;

-- ---------- 3. tickets still open in the old help desk ----------
alter table it_tickets add column old_number text;
create unique index it_tickets_old_number on it_tickets (org_id, old_number) where old_number is not null;
create function _load_ticket(r jsonb) returns text language plpgsql security definer set search_path = public as $$
declare req people; asg uuid; res jsonb; old text := _cell(r, 'old_ticket_number'); o date := _cell(r, 'opened_on')::date; have text;
begin
  if not has_capability(current_person_id(), 'technology.ticket.create') then raise exception 'Loading tickets needs "Open tickets for others".'; end if;
  select id into have from it_tickets where old_number = old;
  if have is not null then return 'Already here as ' || have; end if;
  if o > current_date then raise exception 'The day it was opened is in the future.'; end if;
  if lower(coalesce(_cell(r, 'status'), 'open')) in ('closed', 'resolved', 'done') then raise exception 'This sheet is for tickets still open. Leave out the ones that are finished.'; end if;
  select * into req from people where lower(email) = lower(_cell(r, 'requested_by_email')) and active limit 1;
  if _cell(r, 'assigned_to_email') is not null then
    select id into asg from people where lower(email) = lower(_cell(r, 'assigned_to_email')) and active limit 1;
    if asg is null then raise exception 'There is no active person with the email %.', _cell(r, 'assigned_to_email'); end if;
  end if;
  res := _ok(create_it_ticket(_cell(r, 'title'), _cell(r, 'detail'), coalesce(_cell(r, 'category'), 'Device'), coalesce(_cell(r, 'priority'), 'Medium'), _cell(r, 'location_key'), _cell(r, 'room'),
                              null, coalesce(req.full_name, _cell(r, 'requested_by_email'), 'Old help desk'), 'Import', asg));
  update it_tickets set old_number = old, requester_person = req.id, created_at = coalesce(o::timestamp at time zone _tz(), created_at) where id = res ->> 'id';
  return format('%s is now %s', old, res ->> 'id');
end $$;

do $do$ begin
  perform pg_temp.swap('_import_row(text,jsonb)', $x$  case p_kind
  when 'onboarding_steps' then$x$, $x$  case p_kind
  when 'technology_supplies' then
    perform _ok(save_supply(_cell(r, 'item_key'), _cell(r, 'name'), _cell(r, 'location_key'), _cell(r, 'on_hand')::numeric, _cell(r, 'reorder_point')::numeric, _cell(r, 'reorder_qty')::numeric,
                            _cell(r, 'unit_cost')::numeric, _cell(r, 'vendor'), _cell(r, 'account_key'), _cell(r, 'unit'), _cell(r, 'lead_days')::int));
    return 'Supply ' || _cell(r, 'item_key');
  when 'technology_tickets' then return _load_ticket(r);
  when 'onboarding_steps' then$x$);
end $do$;
-- sheets: technology_supplies technology_tickets
insert into import_kinds (kind, title, description, who, columns, sort, in_pieces) values
  ('technology_supplies', 'Technology supplies', 'What is on the shelf: bulbs, chargers, cables, toner. A supply already on file is replaced by its row, count and all. Load your schools and buildings first.', 'Technology staff who may adjust stock', '[{"name": "item_key", "required": true, "type": "text", "help": "A short number for the supply.", "example": "T-BULB"}, {"name": "name", "required": true, "type": "text", "help": "", "example": "Projector bulb"}, {"name": "location_key", "required": true, "type": "location key", "help": "Where it is kept.", "example": "RBE"}, {"name": "on_hand", "required": true, "type": "number", "help": "How many you count today.", "example": "4"}, {"name": "reorder_point", "required": false, "type": "number", "help": "Ask for more at this many.", "example": "5"}, {"name": "reorder_qty", "required": false, "type": "number", "help": "How many to ask for.", "example": "10"}, {"name": "unit_cost", "required": false, "type": "money", "help": "Needed before you can ask for more.", "example": "42.50"}, {"name": "vendor", "required": false, "type": "vendor number or name", "help": "Who you buy it from. Needed before you can ask for more.", "example": "Demo Tech Supply"}, {"name": "account_key", "required": false, "type": "account code", "help": "Needed when Business and Finance is on.", "example": ""}, {"name": "unit", "required": false, "type": "text", "help": "", "example": "each"}, {"name": "lead_days", "required": false, "type": "number", "help": "Days for delivery. Blank means 10.", "example": "7"}]'::jsonb, 100, true),
  ('technology_tickets', 'Open tech tickets', 'Tickets still open in your old help desk. Each gets a new number here and keeps the old one. Leave out the finished ones. Never put a password or a student''s name in a ticket.', 'Technology staff who may open tickets for others', '[{"name": "old_ticket_number", "required": true, "type": "text", "help": "Their number. A number already here is left alone.", "example": "HD-20418"}, {"name": "title", "required": true, "type": "text", "help": "", "example": "Projector will not turn on"}, {"name": "detail", "required": false, "type": "text", "help": "", "example": "Power light blinks twice"}, {"name": "category", "required": false, "type": "ticket category", "help": "As in Technology settings. Blank means Device.", "example": "Classroom AV"}, {"name": "priority", "required": false, "type": "Low | Medium | High | Critical", "help": "Blank means Medium.", "example": "Medium"}, {"name": "location_key", "required": false, "type": "location key", "help": "", "example": "RBE"}, {"name": "room", "required": false, "type": "text", "help": "", "example": "104"}, {"name": "requested_by_email", "required": false, "type": "email", "help": "", "example": "teacher@example.org"}, {"name": "assigned_to_email", "required": false, "type": "email", "help": "Someone who works tickets here.", "example": ""}, {"name": "opened_on", "required": false, "type": "date YYYY-MM-DD", "help": "", "example": "2026-12-02"}, {"name": "status", "required": false, "type": "text", "help": "Open is the only one that loads.", "example": "Open"}]'::jsonb, 101, true)
on conflict (kind) do update set title = excluded.title, description = excluded.description, who = excluded.who, columns = excluded.columns, sort = excluded.sort, in_pieces = excluded.in_pieces;
-- end sheets
insert into app_stack_imports (stack, kind) values
  ('technology', 'technology_supplies'), ('technology', 'technology_tickets')
on conflict do nothing;

-- ---------- 4. the Network screen before any gear is on file ----------
do $do$ declare def text; begin
  perform pg_temp.swap('net_overview()', $x$'kinds', (select jsonb_object_agg(kind, jsonb_build_object('n', n, 'bad', bad))$x$, $x$'kinds', (select coalesce(jsonb_object_agg(kind, jsonb_build_object('n', n, 'bad', bad)), '{}')$x$);
  perform pg_temp.swap('net_topology()', $x$'sites', (select jsonb_agg(jsonb_build_object('i', i, 'id', id, 'key', key, 'name', name, 'kind', kind, 'level', level, 'lat', lat, 'lng', lng) order by i) from s)$x$,
    $x$'sites', (select coalesce(jsonb_agg(jsonb_build_object('i', i, 'id', id, 'key', key, 'name', name, 'kind', kind, 'level', level, 'lat', lat, 'lng', lng) order by i), '[]') from s)$x$);
  -- two places in one statement, so both change at once
  def := pg_get_functiondef('net_topology()'::regprocedure);
  if strpos(def, $x$'nodes', (select jsonb_agg($x$) = 0 or strpos(def, $x$n.hostname, u.i) order by n.i)$x$) = 0 then raise exception 'technology alone: net_topology changed; update this migration'; end if;
  execute replace(replace(def, $x$'nodes', (select jsonb_agg($x$, $x$'nodes', (select coalesce(jsonb_agg($x$), $x$n.hostname, u.i) order by n.i)$x$, $x$n.hostname, u.i) order by n.i), '[]')$x$);
end $do$;

-- ---------- 5. nothing listed is not the same as met ----------
-- Three legal requirements about apps and devices read as met in a district that had listed none. They read Not met, and say
-- what to list, until the first app or device is on file.
do $do$ begin
  perform pg_temp.swap('_cy_audit(boolean)', $x$      if n > 0 then st := 'Not met'; det := 'Found and not yet removed: ' || names || '.';$x$, $x$      if n > 0 then st := 'Not met'; det := 'Found and not yet removed: ' || names || '.';
      elsif not exists (select 1 from cyber_prohibited) and not exists (select 1 from records where kind = 'device') then st := 'Not met'; det := 'No devices are on file yet, so there is nothing to check. Load the Devices sheet.';$x$);
  perform pg_temp.swap('_cy_audit(boolean)', $x$      if n + m > 0 then st := 'Not met'; det := (n + m) || ' of ' || x$x$, $x$      if not exists (select 1 from cyber_apps) then st := 'Not met'; det := 'No apps are listed yet. List the apps in use, and which ones receive student data.';
      elsif n + m > 0 then st := 'Not met'; det := (n + m) || ' of ' || x$x$);
  perform pg_temp.swap('_cy_audit(boolean)', $x$      if n > 0 then st := 'Not met'; det := n || ' student app' ||$x$, $x$      if not exists (select 1 from cyber_apps) then st := 'Not met'; det := 'No apps are listed yet. List the apps students use.';
      elsif n > 0 then st := 'Not met'; det := n || ' student app' ||$x$);
end $do$;

revoke all on function _approve_outside(requisitions, text), _load_ticket(jsonb) from public, anon, authenticated;
revoke all on function save_supply(text, text, text, numeric, numeric, numeric, numeric, text, text, text, int) from public, anon;
grant execute on function save_supply(text, text, text, numeric, numeric, numeric, numeric, text, text, text, int) to authenticated;
select _hand_functions_to_app();
