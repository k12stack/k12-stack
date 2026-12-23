-- 0543: lists that leave the app, and work waiting for a stack that is off (docs/design/start-your-district.md).
--
-- A list goes out only to someone who may already see every record in it: a list marked `own` is read as that person, under
-- the same row rules as the screens, and one marked `office` only by the staff of the office that keeps it. Columns that name
-- or describe a person are marked, the screen says so before the file is made, a reason is asked, and who took what and when
-- is written down. Work an event would have handed to a stack that is off waits here to be sent, answered or taken in later.

create table feeds (                  -- the same for every district; written only by migrations
  feed text primary key, app_id text not null, department text not null, title text not null,
  gate text not null check (gate in ('own', 'office')),
  api text not null default 'never' check (api in ('yes', 'allowed', 'never')),   -- may a key read it (0545): yes without its private columns, only when an architect allowed it, or never
  private jsonb not null default '{}',              -- column: who (names a person), contact, record (about a person), words (typed by people, may name one)
  sql_ text not null, sort int not null
);
alter table feeds enable row level security;
create policy app_reads on feeds for select to k12_app using (true);
revoke all on feeds from anon, authenticated;
grant select on feeds to k12_app;
alter table setup_edges add column feed text references feeds(feed) deferrable;

create table export_log (             -- who took which list out, when, how many rows and why. Never what was in it
  id bigserial primary key, feed text not null, title text not null, by_ uuid references people(id) on delete set null deferrable, at timestamptz not null default now(),
  rows_ int not null, private_columns text[] not null default '{}', reason text check (length(reason) <= 300),
  org_id uuid not null default current_org() references organizations(id) on delete cascade
);
select _org_table('export_log');
revoke all on export_log from anon, authenticated;

-- May this person take this list. Staff, campus and class lists: any staff member, who gets only what they can already read
create function _feed_open(p_feed text) returns feeds language plpgsql stable security definer set search_path = public as $$
declare f feeds; me uuid := current_person_id();
begin
  select * into f from feeds where feed = p_feed;
  if f.feed is null or me is null or coalesce(current_level(), -1) not between 1 and 6 then return null; end if;
  if f.app_id <> 'core' and not _app_on(f.app_id) then return null; end if;
  if f.gate = 'office' and not (person_rank(me, f.department) >= role_rank('Specialist') or chief_over(me, f.department)) then return null; end if;
  if f.gate = 'own' and f.app_id not in ('core', 'campus', 'learning') and not (coalesce(person_rank(me, f.department), 0) > 0 or chief_over(me, f.department) or reads_all()
     or exists (select 1 from catalog_departments c where c.app_id = f.app_id and coalesce(person_rank(me, c.department_id), 0) > 0)) then return null; end if;
  return f;
end $$;
create function feed_office(p_feed text, p_from int, p_limit int) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare f feeds := _feed_open(p_feed); res jsonb; begin
  if f.feed is null or f.gate <> 'office' then raise exception 'That list is not yours to take.'; end if;
  execute format('select coalesce(jsonb_agg(to_jsonb(x)), ''[]'') from (select * from (%s) q offset %s limit %s) x', f.sql_, greatest(p_from, 0), least(greatest(p_limit, 0), 5000)) into res; return res; end $$;
create function feed_plan(p_feed text) returns jsonb language sql stable security definer set search_path = public as $$ select to_jsonb(f) from _feed_open(p_feed) f where f.feed is not null $$;

create function note_export(p_feed text, p_rows int, p_private text[], p_reason text) returns void language plpgsql security definer set search_path = public as $$
declare f feeds := _feed_open(p_feed); begin
  if f.feed is null then raise exception 'That list is not yours to take.'; end if;
  insert into export_log (feed, title, by_, rows_, private_columns, reason) values (f.feed, f.title, current_person_id(), p_rows, coalesce(p_private, '{}'), left(p_reason, 300));
  perform write_audit('core.export', 'Allowed', format('%s: %s rows%s', f.title, p_rows, case when cardinality(p_private) > 0 then ', with private columns' else '' end)); end $$;

revoke all on function _feed_open(text) from public, anon;

create function my_exports(p_app text default null) returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('feed', f.feed, 'app', f.app_id, 'title', f.title, 'private', f.private) order by f.sort), '[]')
    from feeds x, lateral _feed_open(x.feed) f where f.feed is not null and (p_app is null or f.app_id = p_app) $$;

-- p_private false leaves out every column that names or describes a person. True asks why, and is written down
create function export_list(p_feed text, p_private boolean default false, p_reason text default null, p_from int default 0) returns jsonb language plpgsql security invoker set search_path = public as $$
declare f jsonb := feed_plan(p_feed); r jsonb; hide text[]; n int;
begin
  if f is null then return jsonb_build_object('allowed', false, 'reason', 'That list is kept by an office you don''t work in, or its stack is off.'); end if;
  hide := array(select jsonb_object_keys(f -> 'private'));
  if p_private and cardinality(hide) > 0 and length(trim(coalesce(p_reason, ''))) < 5 then
    return jsonb_build_object('allowed', false, 'ask', 'reason', 'reason', 'This file names or describes people. Say who it is for and why.'); end if;
  if f ->> 'gate' = 'own' then   -- read as the person themselves, so the row rules hold. The text is ours, from the table above
    execute format('select coalesce(jsonb_agg(to_jsonb(x)), ''[]'') from (select * from (%s) q offset %s limit 5000) x', f ->> 'sql_', greatest(coalesce(p_from, 0), 0)) into r;
  else r := feed_office(p_feed, coalesce(p_from, 0), 5000); end if;
  n := jsonb_array_length(r);
  if not p_private and cardinality(hide) > 0 then select coalesce(jsonb_agg(x - hide order by o), '[]') into r from jsonb_array_elements(r) with ordinality y(x, o); end if;
  if n > 0 then perform note_export(p_feed, n, case when p_private then hide else '{}' end, p_reason); end if;
  return jsonb_build_object('allowed', true, 'feed', p_feed, 'title', f ->> 'title', 'rows', r, 'more', n = 5000, 'left_out', case when p_private then '[]' else to_jsonb(hide) end);
end $$;
-- A list on a screen, saved from that screen: the rows are what the person already sees. Written down the same way
create function note_screen_export(p_app text, p_screen text, p_rows int) returns void language plpgsql security definer set search_path = public as $$
begin
  if coalesce(current_level(), -1) not between 1 and 6 then return; end if;
  insert into export_log (feed, title, by_, rows_, private_columns) values ('screen', left(p_app || ': ' || p_screen, 200), current_person_id(), greatest(0, least(p_rows, 1000000)), '{may name people}');
  perform write_audit('core.export', 'Allowed', left(format('%s, %s: %s rows from the screen', p_app, p_screen, p_rows), 300)); end $$;
-- The record of what went out: an architect and the Superintendent see all of it, anyone else their own
create function export_history() returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('title', e.title, 'by', p.full_name, 'at', e.at, 'rows', e.rows_, 'private', to_jsonb(e.private_columns), 'reason', e.reason) order by e.at desc), '[]')
    from (select * from export_log where current_person_id() is not null and (current_level() = 6 or reads_all() or by_ = current_person_id()) order by at desc limit 200) e left join people p on p.id = e.by_ $$;

-- ---------- work waiting for a stack that is off ----------
-- An event carries references. This says them in words, for the office the work came from. A student is a number, never a name
create function _say_ref(p_key text, p_v jsonb) returns text language plpgsql stable security definer set search_path = public as $$
declare t text := p_v #>> '{}'; u uuid; s text;
begin
  if jsonb_typeof(p_v) in ('object', 'array') then return null; end if;
  if t !~ '^[0-9a-f]{8}-[0-9a-f]{4}-' then return t; end if;
  u := t::uuid;
  select name into s from records where id = u; if s is not null then return s; end if;
  select full_name into s from people where id = u; if s is not null then return s; end if;
  select 'Bus ' || number into s from tr_vehicles where id = u; if s is not null then return s; end if;
  select 'Student ' || student_id into s from students where id = u; if s is not null then return s; end if;
  return null;
end $$;
create function _hand_row(p_event bigint) returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce((select jsonb_object_agg(replace(k, '_', ' '), s) from (select key k, _say_ref(key, value) s from jsonb_each(e.payload) where key not in ('trace', 'event', 'attempt')) x where s is not null), '{}') from events e where e.id = p_event $$;
create function _may_hand(p_app text) returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from catalog_departments c where c.app_id = p_app and (person_rank(current_person_id(), c.department_id) >= role_rank('Specialist') or chief_over(current_person_id(), c.department_id))) $$;

create function hand_over_list(p_app text, p_all boolean default false) returns jsonb language plpgsql stable security definer set search_path = public as $$
begin
  if not _may_hand(p_app) then return jsonb_build_object('allowed', false, 'reason', 'This list is for the office that does this work.'); end if;
  return jsonb_build_object('allowed', true, 'items', (select coalesce(jsonb_agg(jsonb_build_object('id', h.id, 'number', 'K12-' || h.id, 'what', initcap(replace(split_part(h.name, '.', 2), '_', ' ')) || ' ' || replace(split_part(h.name, '.', 3), '_', ' '),
      'to', (select name from stack_catalog where app_id = h.to_app), 'to_app', h.to_app, 'details', _hand_row(h.event), 'at', h.created_at, 'status', h.status, 'sent_at', h.sent_at, 'their_reference', h.their_reference, 'their_status', h.their_status, 'answered_on', h.answered_on, 'note', h.note, 'back_on', _app_on(h.to_app)) order by h.id desc), '[]')
    from (select * from hand_overs where from_app = p_app and (p_all or status in ('To send', 'Sent')) order by id desc limit 1000) h));
end $$;
create function mark_handed(p_ids bigint[], p_status text) returns jsonb language plpgsql security definer set search_path = public as $$
declare n int;
begin
  if p_status not in ('To send', 'Sent', 'Not needed') then return jsonb_build_object('allowed', false, 'reason', 'A line is To send, Sent or Not needed.'); end if;
  if exists (select 1 from hand_overs where id = any (p_ids) and not _may_hand(from_app)) then return refuse('core.hand_over', 'This list is for the office that does this work.', p_status); end if;
  update hand_overs set status = p_status, sent_at = case when p_status = 'Sent' then now() else sent_at end, sent_by = case when p_status = 'Sent' then current_person_id() else sent_by end where id = any (p_ids) and status in ('To send', 'Sent', 'Not needed');
  get diagnostics n = row_count;
  if p_status = 'Sent' and n > 0 then insert into export_log (feed, title, by_, rows_, private_columns) values ('hand_over', 'Work for another program', current_person_id(), n, '{may name people}'); end if;
  perform write_audit('core.hand_over', 'Allowed', format('%s marked %s', n, p_status));
  return jsonb_build_object('allowed', true, 'changed', n);
end $$;
-- The answer, typed on one line or loaded from a sheet: our number, their number, how it stands
create function answer_hand_over(p_number text, p_reference text default null, p_status text default null, p_on date default null, p_note text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare h hand_overs;
begin
  select * into h from hand_overs where id = nullif(regexp_replace(regexp_replace(upper(coalesce(p_number, '')), '^\s*K12-', ''), '\D', '', 'g'), '')::bigint;
  if h.id is null then return jsonb_build_object('allowed', false, 'reason', format('There is no line numbered "%s" on the list.', p_number)); end if;
  if not _may_hand(h.from_app) then return refuse('core.hand_over', 'This list is for the office that does this work.', p_number); end if;
  update hand_overs set status = 'Answered', their_reference = coalesce(left(p_reference, 120), their_reference), their_status = coalesce(left(p_status, 120), their_status), answered_on = coalesce(p_on, current_date), note = coalesce(left(p_note, 500), note) where id = h.id;
  return jsonb_build_object('allowed', true);
end $$;
-- The stack is on now: the lines still open go to it, as if they had just happened. Once, and only by whoever leads that stack
create function take_in_hand_overs(p_app text) returns jsonb language plpgsql security definer set search_path = public as $$
declare n int := 0; bad int := 0; h record; s record;
begin
  if not _app_on(p_app) then return jsonb_build_object('allowed', false, 'reason', 'Turn the stack on first.'); end if;
  if not _may_set_up_app(p_app) then return refuse('core.hand_over', 'Only whoever leads this stack''s setup takes in the work that waited.', p_app); end if;
  for h in select * from hand_overs where to_app = p_app and status in ('To send', 'Sent') order by id limit 2000 loop
    for s in select x.handler from subscriptions x join events e on e.id = h.event where x.stack = h.to_stack and e.name like replace(x.pattern, '*', '%') loop
      insert into event_inbox (event_id, stack) values (h.event, h.to_stack) on conflict do nothing;
      if s.handler is not null then
        begin execute format('select %s($1)', s.handler::regproc) using h.event;
          update event_inbox set status = 'Handled', handled_at = now(), note = s.handler where event_id = h.event and stack = h.to_stack;
        exception when others then bad := bad + 1;
          update event_inbox set status = 'Failed', handled_at = now(), note = left(s.handler || ': ' || sqlerrm, 500) where event_id = h.event and stack = h.to_stack; end;
      end if;
    end loop;
    update hand_overs set status = 'Taken in here' where id = h.id; n := n + 1;
  end loop;
  perform write_audit('core.hand_over', 'Allowed', format('%s took in %s', p_app, n));
  return jsonb_build_object('allowed', true, 'taken', n, 'problems', bad);
end $$;
insert into import_kinds (kind, title, description, who, columns, sort, in_pieces) values
  ('hand_over_answers', 'Answers from another program', 'What came of the work you sent to another program: our number, their number and how it stands.', 'The office that sent the work (Specialist and above)',
   '[{"name": "number", "required": true, "type": "text", "help": "The number on the list you downloaded.", "example": "K12-104"}, {"name": "their_reference", "required": false, "type": "text", "help": "Their work order, invoice or purchase order number.", "example": "WO-55121"}, {"name": "status", "required": false, "type": "text", "help": "", "example": "Finished"}, {"name": "date", "required": false, "type": "date", "help": "", "example": "2027-01-12"}, {"name": "note", "required": false, "type": "text", "help": "", "example": "Paid on check 20114"}]', 900, false)
  on conflict (kind) do update set title = excluded.title, description = excluded.description, who = excluded.who, columns = excluded.columns, sort = excluded.sort;
insert into app_stack_imports (stack, kind) values
  ('business_office', 'hand_over_answers'),
  ('campus', 'hand_over_answers'),
  ('communications', 'hand_over_answers'),
  ('elevate', 'hand_over_answers'),
  ('energy', 'hand_over_answers'),
  ('facility_rentals', 'hand_over_answers'),
  ('governance', 'hand_over_answers'),
  ('hr', 'hand_over_answers'),
  ('learning', 'hand_over_answers'),
  ('planning_funding', 'hand_over_answers'),
  ('projects', 'hand_over_answers'),
  ('public_information', 'hand_over_answers'),
  ('safety', 'hand_over_answers'),
  ('student_records', 'hand_over_answers'),
  ('technology', 'hand_over_answers'),
  ('transportation', 'hand_over_answers'),
  ('work_orders', 'hand_over_answers')
on conflict do nothing;
do $do$ declare def text := replace(pg_get_functiondef('_import_row(text,jsonb)'::regprocedure), E'\r', ''); a text := E'  case p_kind\n'; begin
  if length(def) - length(replace(def, a, '')) <> length(a) then raise exception 'exports: _import_row changed; update this migration'; end if;
  execute replace(def, a, a || $x$  when 'hand_over_answers' then
    perform _ok(answer_hand_over(_cell(r,'number'), _cell(r,'their_reference'), _cell(r,'status'), _cell(r,'date')::date, _cell(r,'note')));
    return _cell(r,'number') || ' is answered.';
$x$);
end $do$;

-- ---------- the lists ----------
insert into feeds (feed, app_id, department, title, gate, api, private, sql_, sort) values
  ('work_orders', 'work_orders', 'maintenance', 'Work orders', 'own', 'yes', '{"title": "words", "detail": "words", "requested_by": "who", "assigned_to": "who"}', 'select w.id number, w.title, w.status, w.priority, w.kind, w.category, (select name from records l where l.id = w.location) place, w.room, w.created_at::date opened, w.due_at::date due, w.completed_at::date completed, w.estimated_cost, w.old_number, w.requested_by, (select full_name from people p where p.id = w.assigned_to) assigned_to, w.detail from work_orders w order by w.created_at desc, w.id', 1),
  ('work_to_buy', 'work_orders', 'maintenance', 'Repairs to buy', 'own', 'yes', '{"title": "words", "note": "words"}', 'select w.id number, w.title, (select name from records l where l.id = w.location) place, w.category, w.priority, w.estimated_cost, w.note, w.due_at::date due from work_orders w where w.status in (''Open'',''Dispatched'',''In progress'',''On hold'') and (w.status = ''On hold'' or w.estimated_cost > 0) order by w.created_at, w.id', 2),
  ('parts_to_buy', 'work_orders', 'maintenance', 'Parts to buy', 'own', 'yes', '{}', 'select r.key part, r.name, (select name from records l where l.id = i.location) kept_at, i.on_hand, i.reorder_point, i.reorder_qty order_quantity, i.unit_cost from inventory i join records r on r.id = i.item where i.on_hand <= i.reorder_point order by r.key, 3', 3),
  ('repair_costs', 'work_orders', 'maintenance', 'Repair costs by school and month', 'own', 'yes', '{}', 'select to_char(p.issued_at, ''YYYY-MM'') as month, l.key place_code, l.name place, count(distinct p.work_order) work_orders, sum(p.qty * p.unit_cost)::numeric(12,2) parts_cost from work_order_parts p join work_orders w on w.id = p.work_order left join records l on l.id = w.location group by 1, 2, 3 order by 1 desc, 2', 4),
  ('assets', 'work_orders', 'maintenance', 'Buildings and equipment', 'own', 'yes', '{}', 'select r.key asset, r.name, l.key place_code, l.name place, d.category, d.make, d.model, d.serial, d.cost, d.acquired, d.life_years, d.last_pm, d.next_pm from asset_details d join records r on r.id = d.asset left join records l on l.id = d.location order by r.key', 5),
  ('rental_setup', 'facility_rentals', 'facility_rentals', 'Event setup list', 'own', 'yes', '{"event": "words", "why": "words"}', 'select r.id number, r.event_name event, v.name space, (select name from records l where l.id = v.location) place, lower(r.during) starts, upper(r.during) ends, r.attendance, r.layout, r.tables_needed as tables, r.chairs_needed chairs, v.hvac_zone, r.status, r.status_reason why from reservations r join venues v on v.id = r.venue where r.status in (''Approved'',''Cancelled'') and upper(r.during) >= now() - interval ''7 days'' order by 5, 1', 6),
  ('rental_invoices', 'facility_rentals', 'facility_rentals', 'Rental invoices to send', 'own', 'yes', '{"event": "words", "customer": "who", "email": "contact"}', 'select r.id number, r.event_name event, o.name customer, o.contact_email email, lower(r.during)::date event_date, (r.quote ->> ''total'')::numeric total, coalesce((select sum(amount) from rental_payments p where p.reservation = r.id), 0) paid, (r.quote ->> ''total'')::numeric - coalesce(r.waived, 0) - coalesce((select sum(amount) from rental_payments p where p.reservation = r.id), 0) balance, (r.quote ->> ''deposit'')::numeric deposit from reservations r left join rental_orgs o on o.id = r.org where r.status = ''Approved'' and (r.quote ->> ''total'')::numeric - coalesce(r.waived, 0) > coalesce((select sum(amount) from rental_payments p where p.reservation = r.id), 0) order by 5, 1', 7),
  ('rental_payments', 'facility_rentals', 'facility_rentals', 'Rental payments to post', 'own', 'yes', '{}', 'select p.id number, p.reservation, p.received_at::date received, p.amount, p.method, p.reference from rental_payments p order by p.received_at desc, p.id', 8),
  ('projects', 'projects', 'construction', 'Projects and what is left', 'own', 'yes', '{"manager": "who"}', 'select c.id number, c.name, c.program, (select name from records l where l.id = c.location) place, c.phase, c.delivery_method, c.starts, c.substantial_completion, coalesce((select sum(amount) from project_budget b where b.project = c.id), 0) budget, coalesce((select sum(amount) from project_actuals a where a.project = c.id), 0) spent, (select full_name from people p where p.id = c.manager) manager from capital_projects c order by c.id', 9),
  ('change_orders', 'projects', 'construction', 'Change orders', 'own', 'yes', '{"description": "words"}', 'select c.id number, c.project, c.cc contract, c.number change_number, c.title, c.reason, c.amount, c.days, c.status, c.board_action, c.submitted_at::date submitted, c.decided_at::date decided, c.description from change_orders c order by c.submitted_at desc, c.id', 10),
  ('pay_apps_to_pay', 'projects', 'construction', 'Pay applications to pay', 'own', 'yes', '{}', 'select a.id number, a.cc contract, v.name contractor, a.number application, a.period_to, a.work_to_date, a.retainage_to_date, a.amount_due, a.due_on, a.status from pay_apps a left join construction_contracts c on c.id = a.cc left join records v on v.id = c.vendor where a.status = ''Approved'' order by a.due_on, a.id', 11),
  ('utility_bills_to_pay', 'energy', 'energy', 'Utility bills to pay', 'office', 'yes', '{}', 'select b.id::text number, p.name provider, a.account_no account_number, a.commodity, a.service_address, b.invoice_number, b.period_start, b.period_end, b.usage, b.amount, b.due_on, a.ledger_account, b.status from utility_bills b join utility_accounts a on a.id = b.account join utility_providers p on p.id = a.provider where b.status <> ''Flagged'' and b.paid_on is null order by b.due_on nulls last, b.period_end desc, 1', 12),
  ('energy_problems', 'energy', 'energy', 'Energy problems to fix', 'office', 'yes', '{}', 'select e.id::text number, e.title, (select name from records l where l.id = s.location) place, e.description, e.recommended_action, e.est_monthly_cost, e.severity, e.first_seen::date first_seen, e.status from energy_exceptions e left join energy_sites s on s.id = e.site where e.status = ''Open'' order by e.est_monthly_cost desc nulls last, 1', 13),
  ('utility_costs', 'energy', 'energy', 'Utility cost by month', 'office', 'yes', '{}', 'select to_char(b.period_end, ''YYYY-MM'') as month, a.commodity, p.name provider, count(*) bills, sum(b.usage) usage, sum(b.amount) amount from utility_bills b join utility_accounts a on a.id = b.account join utility_providers p on p.id = a.provider group by 1, 2, 3 order by 1 desc, 2, 3', 14),
  ('buses', 'transportation', 'transportation', 'Buses', 'office', 'yes', '{}', 'select v.number, v.kind, v.capacity, v.wheelchair_positions, v.three_point_belts, v.model_year, v.make, v.plate, d.name depot, v.status from tr_vehicles v left join tr_depots d on d.id = v.depot order by v.number', 15),
  ('bus_repairs', 'transportation', 'transportation', 'Bus repairs needed', 'office', 'yes', '{"problem": "words"}', 'select i.id::text number, v.number bus, i.day, i.odometer, (select string_agg(a.label || case when a.critical then '' (stops the bus)'' else '''' end, ''; '' order by a.label) from tr_inspection_answers a where a.inspection = i.id and a.ok is false) failed, i.note problem, v.status bus_status from tr_inspections i join tr_vehicles v on v.id = i.vehicle where i.result = ''Failed'' order by i.day desc, 1', 16),
  ('runs', 'transportation', 'transportation', 'Runs and stops', 'office', 'yes', '{}', 'select t.name route, r.name run, r.direction, (select name from records l where l.id = r.campus) campus, s.seq stop_order, p.name stop, s.at stop_time, v.number bus from tr_runs r join tr_routes t on t.id = r.route left join tr_vehicles v on v.id = t.vehicle join tr_run_stops s on s.run = r.id join tr_stops p on p.id = s.stop where r.active order by 1, 2, 5', 17),
  ('trips_to_charge', 'transportation', 'transportation', 'Trips to charge', 'office', 'yes', '{"purpose": "words"}', 'select t.id number, (select name from records l where l.id = t.campus) campus, t.kind, t.purpose, t.destination, t.leaves_at::date as day, t.actual_miles miles, t.actual_hours hours, t.actual_cost cost, t.account_text account from tr_trips t where t.status = ''Completed'' order by t.leaves_at desc, t.id', 18),
  ('drivers_to_check', 'transportation', 'transportation', 'Drivers to check', 'office', 'allowed', '{"driver": "who", "email": "contact"}', 'select p.full_name driver, p.email, d.name depot, t.status from tr_drivers t join people p on p.id = t.person left join tr_depots d on d.id = t.depot order by 1', 19),
  ('door_repairs', 'safety', 'safety', 'Door and equipment repairs needed', 'office', 'yes', '{"problem": "words", "detail": "words"}', 'select d.id::text number, (select name from records l where l.id = d.campus) campus, o.number door, d.item, d.problem, d.detail, d.where_text place, d.priority, d.status, d.reported_at::date reported from ss_deficiencies d left join ss_doors o on o.id = d.door where d.status <> ''Closed'' and d.needs_repair order by d.reported_at, 1', 20),
  ('safety_equipment', 'safety', 'safety', 'Safety equipment', 'office', 'yes', '{}', 'select e.id::text number, (select name from records l where l.id = e.campus) campus, e.kind, e.label, e.location, e.tag, e.installed_on, e.expires_on, e.test_days, e.status from ss_equipment e order by 2, 3, 4, 1', 21),
  ('safety_drills', 'safety', 'safety', 'Drills held and planned', 'office', 'yes', '{}', 'select (select name from records l where l.id = d.campus) campus, d.kind, d.status, d.planned_on, d.day held_on, d.minutes, d.announced, d.participants from ss_drills d order by coalesce(d.day, d.planned_on) desc, 1, 2', 22),
  ('safety_findings', 'safety', 'safety', 'Safety findings for the board agenda', 'office', 'never', '{"summary": "words"}', 'select f.id::text number, (select name from records l where l.id = f.campus) campus, f.area, f.summary, f.found_on, f.due_on, f.state_finding, f.board_item_on, f.status from ss_findings f order by f.found_on desc, 1', 23),
  ('purchase_orders', 'business_office', 'purchasing', 'Purchase orders to send', 'own', 'yes', '{}', 'select p.id number, v.key vendor_code, v.name vendor, p.department, a.key account, p.amount, p.status, p.issued_at::date issued, p.received_at::date received, p.blanket, p.blanket_ends from purchase_orders p left join records v on v.id = p.vendor left join records a on a.id = p.account order by p.issued_at desc, p.id', 24),
  ('invoices', 'business_office', 'accounts_payable', 'Invoices', 'own', 'yes', '{}', 'select i.id number, v.key vendor_code, v.name vendor, i.invoice_no vendor_invoice, i.invoice_date, i.received, i.amount, i.tax, i.po, i.category, a.key account, i.status, i.pay_amount from invoices i left join records v on v.id = i.vendor left join records a on a.id = i.account order by i.received desc, i.id', 25),
  ('checks_issued', 'business_office', 'accounts_payable', 'Checks issued, for the bank', 'own', 'never', '{"payee": "who"}', 'select p.number check_number, p.paid_on issued, p.amount, v.name payee, p.method, p.status, p.run payment_run from payments p left join records v on v.id = p.vendor order by p.paid_on desc, p.id', 26),
  ('journal_entries', 'business_office', 'accounts_payable', 'Journal entries to post', 'own', 'yes', '{"description": "words", "memo": "words"}', 'select e.id entry, e.entry_date, e.period, e.source, e.description, l.fund, a.key account, fasrg_code(a.data -> ''fasrg'') account_code, l.debit, l.credit, l.memo, e.status from journal_entries e join journal_lines l on l.entry = e.id left join records a on a.id = l.account order by e.entry_date desc, e.id, l.id', 27),
  ('budgets', 'business_office', 'accounts_payable', 'Budgets', 'own', 'yes', '{}', 'select a.key account, a.name, fasrg_code(a.data -> ''fasrg'') account_code, b.fiscal_year, b.amount, b.is_grant from budget_lines b join records a on a.id = b.account order by b.fiscal_year desc, a.key', 28),
  ('for_the_board', 'business_office', 'purchasing', 'Items for the Board', 'own', 'yes', '{"title": "words"}', 'select r.id number, r.title, r.department, v.name vendor, r.amount, r.board_amount, r.status, r.board_action, r.board_at::date board_date from requisitions r left join records v on v.id = r.vendor where r.board_amount is not null or r.board_action is not null or r.status like ''Stopped%'' order by r.created_at desc, r.id', 29),
  ('plan_money', 'planning_funding', 'improvement_planning', 'Money planned in approved plans', 'office', 'yes', '{"strategy": "words", "note": "words"}', 'select p.unit, p.kind plan, p.school_year, s.description strategy, f.source, f.grant_ref grant_number, a.key account, f.fiscal_year, f.planned, f.note from pf_funding f join pf_strategies s on s.id = f.strategy join pf_objectives o on o.id = s.objective join pf_goals g on g.id = o.goal join pf_plans p on p.id = g.plan left join records a on a.id = f.account where p.status = ''Approved'' and not coalesce(f.withdrawn, false) order by 1, 3, 4, f.id', 30),
  ('plan_results_needed', 'planning_funding', 'improvement_planning', 'Results we need', 'office', 'yes', '{}', 'select p.unit, p.school_year, o.statement objective, o.measure, o.population, o.unit measured_in, o.baseline, o.target, o.due_on from pf_objectives o join pf_goals g on g.id = o.goal join pf_plans p on p.id = g.plan where p.status = ''Approved'' order by 1, 2, o.due_on, 3', 31),
  ('new_hires', 'hr', 'human_resources', 'New hires', 'own', 'allowed', '{"employee_id": "record", "name": "who", "email": "contact", "hired": "record", "position": "record", "pay_type": "record"}', 'select p.full_name as name, p.email, p.title as position, h.hire_date hired, h.employment_type, h.pay_type, h.flsa overtime, h.status from hr_employees h join people p on p.id = h.person where h.hire_date >= current_date - 90 order by h.hire_date desc, 1', 32),
  ('leaving', 'hr', 'human_resources', 'People leaving', 'office', 'allowed', '{"name": "who", "email": "contact", "last_day": "record"}', 'select p.full_name as name, p.email, p.title as position, d.notice_date, d.last_day, d.status from staff_departures d join people p on p.id = d.person where d.status = ''Planned'' or d.last_day >= current_date - 60 order by d.last_day, 1', 33),
  ('pay_rates', 'hr', 'human_resources', 'Pay rates for payroll', 'own', 'never', '{"name": "who", "annual_rate": "record", "hourly_rate": "record", "daily_rate": "record", "contract_amount": "record", "check_amount": "record"}', 'select p.full_name as name, p.email, r.pay_type, r.annual_rate, r.hourly_rate, r.daily_rate, r.contract_days, r.contract_amount, r.checks, r.check_amount, r.first_check, r.last_check, r.effective, r.status from pay_rates r join people p on p.id = r.person where r.status = ''Approved'' order by r.effective desc, 1', 34),
  ('positions', 'hr', 'human_resources', 'Positions', 'own', 'yes', '{}', 'select x.code, x.title, (select name from records l where l.id = x.campus) campus, x.department_id department, x.calendar_code calendar, x.fte, a.key account, x.credential_type, x.pay_grade, x.status from positions x left join records a on a.id = x.account order by x.code', 35),
  ('credentials', 'hr', 'human_resources', 'Certificates and licenses', 'own', 'never', '{"name": "who", "credential": "record", "number": "record", "expires": "record"}', 'select p.full_name as name, t.name credential, c.number, c.issued, c.expires, c.cpe_hours from employee_credentials c join people p on p.id = c.person join credential_types t on t.id = c.credential_type order by c.expires, 1', 36),
  ('approved_hours', 'campus', 'campus_services', 'Approved hours for payroll', 'own', 'allowed', '{"name": "who", "regular_hours": "record", "overtime_hours": "record", "comp_hours": "record", "leave_days": "record"}', 'select p.full_name as name, p.email, t.week_start, t.regular_hours, t.overtime_hours, t.comp_hours, t.leave_days, t.decided_at::date approved from timesheets t join people p on p.id = t.person where t.status = ''Approved'' order by t.week_start desc, 1', 37),
  ('days_off', 'campus', 'campus_services', 'Approved days off', 'own', 'allowed', '{"name": "who", "starts": "record", "ends": "record", "unpaid_days": "record"}', 'select p.full_name as name, p.email, a.starts, a.ends, a.workdays, a.unpaid_days, a.status from absences a join people p on p.id = a.person where a.status = ''Approved'' order by a.starts desc, 1', 38),
  ('substitute_days', 'campus', 'campus_services', 'Substitute days to pay', 'own', 'allowed', '{"substitute": "who", "amount": "record", "note": "words"}', 'select j.job_no, p.full_name substitute, (select name from records l where l.id = j.campus) campus, d.day, d.portion, d.worked, d.rate, d.amount, d.account, d.note from sub_days d join sub_jobs j on j.id = d.job join people p on p.id = d.sub where d.undone_at is null order by d.day desc, 1', 39),
  ('courses', 'learning', 'curriculum_instruction', 'Courses', 'own', 'yes', '{}', 'select c.code course, c.title, c.subject, array_to_string(c.grade_levels, '', '') grade_levels, c.credit, c.foundation, c.active from courses c order by c.code', 40),
  ('classes', 'learning', 'curriculum_instruction', 'Classes and how full they are', 'own', 'yes', '{"name": "words"}', 'select c.code course, c.title, (select name from records l where l.id = k.campus) campus, k.section, k.period, k.name, k.status, (select count(*) from class_enrollments e where e.class = k.id and e.ends_on is null) students from classes k join courses c on c.id = k.course order by 3, 1, 4', 41),
  ('student_counts', 'student_records', 'student_services', 'Students by campus and grade', 'office', 'yes', '{}', 'select l.name campus, e.grade, y.name school_year, case when count(*) < 10 then ''fewer than 10'' else count(*)::text end students from enrollments e join records l on l.id = e.campus join school_years y on y.id = e.year where e.exited_on is null group by 1, 2, 3 order by 3 desc, 1, 2', 42),
  ('appraisals', 'elevate', 'educator_effectiveness', 'Where each appraisal stands', 'office', 'never', '{"educator": "who", "appraiser": "who", "status": "record"}', 'select c.name as cycle, (select full_name from people p where p.id = e.employee) educator, (select full_name from people p where p.id = e.appraiser) appraiser, f.short framework, e.status, e.summative_shared_at::date summary_shared, e.closed_at::date closed from elv_evaluations e join elv_cycles c on c.id = e.cycle join elv_frameworks f on f.id = e.framework order by 1 desc, 2', 43),
  ('devices', 'technology', 'technology', 'Devices', 'own', 'yes', '{"assigned_to": "who"}', 'select r.key tag, r.name, r.data ->> ''category'' category, r.data ->> ''model'' model, r.data ->> ''serial'' serial, r.data ->> ''location'' place_code, r.data ->> ''status'' status, r.data ->> ''purchased'' purchased, r.data ->> ''cost'' cost, r.data ->> ''warranty_ends'' warranty_ends, r.data ->> ''assigned'' assigned_to from records r where r.kind = ''device'' order by r.key', 44),
  ('it_tickets', 'technology', 'technology', 'Technology tickets', 'own', 'yes', '{"title": "words", "detail": "words", "requester": "who", "assigned_to": "who"}', 'select t.id number, t.title, t.category, t.priority, t.status, (select name from records l where l.id = t.location) place, t.room, t.created_at::date opened, t.due_at::date due, t.resolved_at::date resolved, t.old_number, t.requester, (select full_name from people p where p.id = t.assigned_to) assigned_to, t.detail from it_tickets t order by t.created_at desc, t.id', 45),
  ('board_meetings', 'governance', 'board_services', 'Board meetings', 'office', 'yes', '{}', 'select m.meeting_date, m.kind, m.starts_at, m.place, m.status, m.published_at::date posted from board_meetings m order by m.meeting_date desc, m.kind', 46),
  ('board_actions', 'governance', 'board_services', 'What the Board decided', 'office', 'yes', '{"item": "words", "motion": "words"}', 'select m.meeting_date, i.title item, i.department, i.amount, o.motion, o.outcome from board_motions o join board_meetings m on m.id = o.meeting left join agenda_items i on i.id = o.item where o.struck_at is null order by m.meeting_date desc, o.recorded_at, o.id', 47),
  ('board_directives', 'governance', 'board_services', 'What the Board asked for', 'office', 'yes', '{"request": "words", "responsible": "who"}', 'select d.id::text number, d.description request, d.department, (select full_name from people p where p.id = d.responsible) responsible, d.due_on, d.status from board_directives d order by d.due_on, 1', 48),
  ('records_requests', 'public_information', 'public_information_office', 'Records requests', 'office', 'never', '{"request": "words", "requestor": "who", "requestor_email": "contact", "organization": "who"}', 'select q.tracking_no, q.received_at::date received, q.channel, q.category, q.status, q.closed_at::date closed, q.close_reason, q.summary request, q.requestor_name requestor, q.requestor_email, q.requestor_organization organization from pir_requests q order by q.received_at desc, q.tracking_no', 49),
  ('messages_sent', 'communications', 'communications', 'Messages sent', 'own', 'yes', '{"title": "words"}', 'select m.id::text number, m.kind, m.title, m.audience, m.ref, array_to_string(m.channels, '', '') channels, m.status, m.recipients, m.sent_at from comm_messages m where not coalesce(m.practice, false) order by coalesce(m.sent_at, m.drafted_at) desc, m.id', 50),
  ('agenda', 'governance', 'board_services', 'Agenda items by meeting', 'office', 'yes', '{"item": "words", "background": "words", "recommendation": "words"}', 'select m.meeting_date, m.kind meeting, i.position number, i.title item, i.department, i.action_type, i.amount, i.funding_source, i.status, i.outcome, i.background, i.recommendation from agenda_items i left join board_meetings m on m.id = i.meeting order by m.meeting_date desc nulls first, i.position, i.id', 51),
  ('stock', 'business_office', 'purchasing', 'Stock on hand', 'own', 'yes', '{}', 'select r.key part, r.name, (select name from records l where l.id = i.location) kept_at, i.on_hand, i.reorder_point, i.unit_cost, (i.on_hand * i.unit_cost)::numeric(12,2) as value from inventory i join records r on r.id = i.item order by r.key, 3', 52),
  ('staff', 'core', 'core', 'Staff list', 'own', 'allowed', '{"name": "who", "email": "contact"}', 'select p.full_name as name, p.email, p.title from people p where p.active and p.level between 1 and 5 and p.email is not null order by 1', 53);
update setup_edges e set feed = x.feed from (values
  ('work_orders', 'Repairs to buy', 'work_to_buy'),
  ('work_orders', 'Parts to buy or pull from the warehouse', 'parts_to_buy'),
  ('work_orders', 'Repair costs by school for the month', 'repair_costs'),
  ('work_orders', 'Equipment due for replacement', 'assets'),
  ('work_orders', 'Work order status', 'work_orders'),
  ('facility_rentals', 'Event setup list', 'rental_setup'),
  ('facility_rentals', 'Setup to cancel', 'rental_setup'),
  ('facility_rentals', 'Heating and cooling times for events', 'rental_setup'),
  ('facility_rentals', 'Rental invoices to send', 'rental_invoices'),
  ('facility_rentals', 'Rental payments to post', 'rental_payments'),
  ('facility_rentals', 'Deposits to return', 'rental_invoices'),
  ('projects', 'Project budgets and spending', 'projects'),
  ('projects', 'Change orders for the board agenda', 'change_orders'),
  ('projects', 'Pay applications to pay', 'pay_apps_to_pay'),
  ('projects', 'Finished projects', 'projects'),
  ('projects', 'Contracts to set up', 'projects'),
  ('energy', 'Utility bills to pay', 'utility_bills_to_pay'),
  ('energy', 'Energy problems to fix', 'energy_problems'),
  ('energy', 'Utility cost and forecast by building', 'utility_costs'),
  ('transportation', 'Bus repairs needed', 'bus_repairs'),
  ('transportation', 'Runs, stops and seats', 'runs'),
  ('transportation', 'Routes and drivers for the day', 'runs'),
  ('transportation', 'Trips to charge', 'trips_to_charge'),
  ('transportation', 'Drivers to check', 'drivers_to_check'),
  ('safety', 'Door and lock repairs needed', 'door_repairs'),
  ('safety', 'Safety equipment to repair', 'safety_equipment'),
  ('safety', 'Safety findings for the board agenda', 'safety_findings'),
  ('business_office', 'Purchase orders to send', 'purchase_orders'),
  ('business_office', 'Checks issued, for the bank', 'checks_issued'),
  ('business_office', 'Journal entries to post', 'journal_entries'),
  ('business_office', 'Items for the Board', 'for_the_board'),
  ('business_office', 'Contracts that need a higher limit', 'for_the_board'),
  ('business_office', 'Audit working papers', 'journal_entries'),
  ('planning_funding', 'Money planned in approved plans', 'plan_money'),
  ('planning_funding', 'Results we need', 'plan_results_needed'),
  ('planning_funding', 'Strategies that need a spending update', 'plan_money'),
  ('planning_funding', 'Grant facts for the application', 'plan_money'),
  ('campus', 'Approved absences', 'days_off'),
  ('campus', 'Unpaid days to dock', 'days_off'),
  ('campus', 'Substitute days to pay', 'substitute_days'),
  ('campus', 'Staff who need a calendar and leave days', 'staff'),
  ('campus', 'Staff who need a pay stub', 'staff'),
  ('energy', 'Energy equipment', 'energy_problems'),
  ('governance', 'Agenda to post', 'agenda'),
  ('governance', 'Board packet contents', 'agenda'),
  ('governance', 'Items for legal review', 'agenda'),
  ('governance', 'Board action on change orders', 'board_actions'),
  ('governance', 'Board actions from the meeting', 'board_actions'),
  ('hr', 'Positions for the budget', 'positions'),
  ('business_office', 'Positions to price', 'budgets'),
  ('business_office', 'People to pay, blank to fill in', 'staff'),
  ('business_office', 'Hours needed for this pay run', 'staff'),
  ('business_office', 'Stock on hand', 'stock'),
  ('hr', 'People who need a pay stub', 'staff'),
  ('hr', 'People who need a fingerprint check', 'new_hires'),
  ('hr', 'Training still due', 'staff'),
  ('elevate', 'Completed appraisals for the personnel file', 'appraisals'),
  ('elevate', 'Teachers who need growth results', 'appraisals'),
  ('elevate', 'Campus appraisal summary, draft', 'appraisals'),
  ('elevate', 'Professional learning from growth plans', 'appraisals'),
  ('learning', 'Blank student and class list for your student system', 'classes'),
  ('technology', 'Device replacement request', 'devices'),
  ('technology', 'Deliveries received, ready to pay', 'devices'),
  ('technology', 'Accounts set up', 'staff'),
  ('planning_funding', 'Approved plan to post', 'plan_money'),
  ('planning_funding', 'Plan for the Board packet', 'plan_money'),
  ('planning_funding', 'Jobs our plans ask for', 'plan_money'),
  ('public_information', 'Records charge to bill', 'records_requests'),
  ('public_information', 'Records search request for a department', 'records_requests'),
  ('public_information', 'Ruling request packet list', 'records_requests'),
  ('public_information', 'Search terms for IT', 'records_requests'),
  ('communications', 'Family message to send from your notification program', 'messages_sent'),
  ('communications', 'Message to translate', 'messages_sent'),
  ('communications', 'Message to text from your notification program', 'messages_sent'),
  ('communications', 'Class message to send from your classroom program', 'messages_sent'),
  ('student_records', 'Classes and rosters for your classroom program', 'student_counts'),
  ('student_records', 'Enrollment and attendance for state reporting, to check', 'student_counts'),
  ('hr', 'Pay rates for payroll', 'pay_rates'),
  ('hr', 'Approved hours for payroll', 'approved_hours'),
  ('hr', 'New hires', 'new_hires'),
  ('hr', 'People starting and leaving', 'new_hires'),
  ('hr', 'People leaving, with last pay', 'leaving'),
  ('hr', 'Unpaid days to dock', 'days_off')
) x(app_id, goes_out, feed) where e.app_id = x.app_id and e.goes_out = x.goes_out;

select _hand_functions_to_app();
