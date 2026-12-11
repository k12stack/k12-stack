-- 0210 The App, phase 4: the card behind a to-do (docs/work-orders/2026-12-10-app.md; docs/design/app.md, Check cards).
--
-- Opening a to-do shows a card that walks the person through the checks, says what needs review and offers a
-- recommendation. The checks are the stack's, not the App's and not Core's: a stack that lists an ask (a `todo`
-- provider, 0208) may also register a `review` provider under the same key.
--
--   review   f(p_args jsonb) returns jsonb     -- p_args: {"key": "<the to-do's key>"}
--            {"facts": [[label, value], ...],
--             "rec": {"verdict", "tone": ok|warn|bad, "summary",
--                     "reasons": [{"name", "ok": true|false|null, "text", "fix"}]}}
--
-- A reason is one check: `ok` true passed, null needs a person's review, false stops. `text` says why; `fix` says
-- what has to happen to correct it. This is the shape `rec()` in app/ui.js already draws. A review provider reads
-- only; it decides nothing and writes nothing. The official action still runs the stack's own function and check.

alter table core_providers drop constraint core_providers_kind_check;
alter table core_providers add constraint core_providers_kind_check
  check (kind in ('report_feed', 'audience', 'sync_import', 'records_search', 'todo', 'measure', 'review'));

create or replace function _provider_shape(p_kind text) returns text language sql immutable set search_path = public as $$
  select case p_kind
    when 'report_feed' then 'TABLE(record_type text, record_key text, source_ref text, data jsonb)'
    when 'audience'    then 'TABLE(person uuid, channel_hints jsonb)'
    when 'sync_import' then 'jsonb'
    when 'records_search' then 'TABLE(ref text, title text, kind text, at timestamp with time zone, held_by text, dup_key text, meta jsonb)'
    when 'todo'        then 'TABLE(key text, title text, detail text, due date, link text)'
    when 'measure'     then 'TABLE(key text, label text, value text, tone text, link text, starter boolean)'
    when 'review'      then 'jsonb' end
$$;

-- A provider that answers with one jsonb value (sync_import, review) is called as a value; the rest as rows.
create or replace function call_provider(p_kind text, p_key text, p_args jsonb default '{}') returns jsonb
language plpgsql security definer set search_path = public as $$
declare f regprocedure; out jsonb;
begin
  select fn into f from core_providers where kind = p_kind and key = p_key;
  if f is null then
    raise exception 'No % provider is registered as %', replace(p_kind, '_', ' '), p_key using errcode = 'P0002';
  end if;
  if _provider_shape(p_kind) = 'jsonb' then
    execute format('select %s($1)', f::regproc) into out using coalesce(p_args, '{}');
  else
    execute format('select coalesce(jsonb_agg(to_jsonb(x)), ''[]'') from %s($1) x', f::regproc) into out using coalesce(p_args, '{}');
  end if;
  return out;
end $$;
revoke all on function call_provider(text, text, jsonb) from public, anon, authenticated;

-- The verdict follows the checks: any stop, then any review, then ready.
create or replace function _review_rec(p_reasons jsonb, p_ready text, p_review text, p_stop text) returns jsonb
language sql immutable set search_path = public as $$
  select jsonb_build_object('reasons', p_reasons,
    'tone', case when s.stops > 0 then 'bad' when s.reviews > 0 then 'warn' else 'ok' end,
    'verdict', case when s.stops > 0 then p_stop when s.reviews > 0 then p_review else p_ready end,
    'summary', case when s.stops > 0 then format('%s of %s checks stopped.', s.stops, s.n)
                    when s.reviews > 0 then format('%s of %s checks need your review.', s.reviews, s.n)
                    else format('All %s checks passed.', s.n) end)
    from (select count(*) as n, count(*) filter (where (x ->> 'ok') = 'false') as stops,
                 count(*) filter (where x -> 'ok' = 'null'::jsonb or not x ? 'ok') as reviews
            from jsonb_array_elements(p_reasons) x) s
$$;

-- ---------------------------------------------------------------- Work Order: assigning an open work order
create or replace function facilities_assign_review(p_args jsonb) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare w work_orders; s text; place text; due text; reasons jsonb;
begin
  select * into w from work_orders where id = p_args ->> 'key';
  if not found then return null; end if;
  select sla into s from work_order_sla where work_order = w.id;
  select r.name into place from records r where r.id = w.location;
  due := to_char(w.due_at at time zone _tz(), 'FMMon FMDD, FMHH12:MI AM');
  reasons := jsonb_build_array(
    case when place is not null then jsonb_build_object('name', 'Location', 'ok', true, 'text', 'At ' || place || '.')
         else jsonb_build_object('name', 'Location', 'ok', null, 'text', 'The request has no campus or room on it.',
                'fix', 'Ask the requester where it is, or add the location when you assign it.') end,
    case s when 'Breached' then jsonb_build_object('name', 'Response deadline', 'ok', false, 'text', 'Past its deadline of ' || due || '.',
                'fix', 'Assign it now so work can start.')
           when 'At risk' then jsonb_build_object('name', 'Response deadline', 'ok', null, 'text', 'Due ' || due || '. Less than a quarter of its response time is left.',
                'fix', 'Assign it today.')
           when 'On track' then jsonb_build_object('name', 'Response deadline', 'ok', true, 'text', 'Due ' || due || '.')
           else jsonb_build_object('name', 'Response deadline', 'ok', true, 'text', 'No response deadline applies to this kind of work order.') end,
    case when w.assigned_to is null then jsonb_build_object('name', 'Assignment', 'ok', null, 'text', 'Nobody has this work order yet.',
                'fix', 'Choose who takes it on the Work orders screen.')
         else jsonb_build_object('name', 'Assignment', 'ok', true, 'text', 'Already assigned.') end);
  return jsonb_build_object(
    'facts', jsonb_build_array(jsonb_build_array('Work order', w.id), jsonb_build_array('Priority', w.priority), jsonb_build_array('Kind', w.kind)),
    'rec', _review_rec(reasons, 'Ready', 'Review, then assign', 'Assign now'));
end $$;
revoke all on function facilities_assign_review(jsonb) from public, anon, authenticated;
select _register_provider('review', 'facilities.assign', 'facilities', 'facilities_assign_review(jsonb)', 'Assigning a work order');

-- ---------------------------------------------------------------- Human Resource: deciding a leave request
-- The checks are the leave plan HR already computes (_hr_absence_plan, 0019: limits, balances, unpaid days) and who
-- else under the same supervisor is already approved out on those days.
create or replace function people_absence_review(p_args jsonb) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare a absences; t leave_types; plan jsonb; problems jsonb; covered text; others text; n int; reasons jsonb; when_ text;
begin
  select * into a from absences where id::text = p_args ->> 'key';
  if not found then return null; end if;
  select * into t from leave_types where id = a.leave_type;
  plan := _hr_absence_plan(a.person, a.leave_type, a.starts, a.ends, a.partial_days, a.use_order, a.id);
  problems := coalesce(plan -> 'problems', case when plan ? 'problem' then jsonb_build_array(plan ->> 'problem') else '[]' end);
  select string_agg(format('%s %s', trim_scale((c.value)::numeric), lt.name), ', ') into covered
    from jsonb_each_text(coalesce(plan -> 'charged', '{}')) c join leave_types lt on lt.id = c.key;
  select count(*), string_agg(p.full_name, ', ' order by p.full_name) into n, others
    from absences o join people p on p.id = o.person
   where o.status = 'Approved' and o.person <> a.person and o.starts <= a.ends and o.ends >= a.starts
     and hr_supervisor(o.person) = hr_supervisor(a.person);
  when_ := to_char(a.starts, 'FMMon FMDD') || case when a.ends > a.starts then ' to ' || to_char(a.ends, 'FMMon FMDD') else '' end;
  reasons := jsonb_build_array(
    case when jsonb_array_length(problems) = 0 then jsonb_build_object('name', 'Leave rules', 'ok', true, 'text', 'Within the limits for ' || t.name || '.')
         else jsonb_build_object('name', 'Leave rules', 'ok', false, 'text', (select string_agg(x, ' ') from jsonb_array_elements_text(problems) x),
                'fix', 'Ask for a shorter request or a different leave type, or send it to Human Resource.') end,
    case when coalesce((plan ->> 'unpaid_days')::numeric, 0) = 0
         then jsonb_build_object('name', 'Leave available', 'ok', true, 'text', case when covered is null then t.name || ' is paid on its own. No balance is used.' else 'Covered by ' || covered || '.' end)
         else jsonb_build_object('name', 'Leave available', 'ok', null,
                'text', format('%s day(s) would be unpaid%s.', trim_scale((plan ->> 'unpaid_days')::numeric), case when covered is null then '' else '; the rest is covered by ' || covered end),
                'fix', 'Confirm with the employee that unpaid days are expected before you approve.') end,
    case when n = 0 then jsonb_build_object('name', 'Coverage', 'ok', true, 'text', 'No one else who reports to the same supervisor is approved out on these days.')
         else jsonb_build_object('name', 'Coverage', 'ok', null, 'text', format('%s other(s) are already approved out on these days: %s.', n, others),
                'fix', 'Arrange coverage before you approve.') end);
  return jsonb_build_object(
    'facts', jsonb_build_array(jsonb_build_array('Leave', t.name), jsonb_build_array('Days', when_),
                               jsonb_build_array('Workdays', trim_scale(a.workdays)::text)),
    'rec', _review_rec(reasons, 'Ready to approve', 'Review before approving', 'Do not approve yet'));
end $$;
revoke all on function people_absence_review(jsonb) from public, anon, authenticated;
select _register_provider('review', 'people.absences', 'people', 'people_absence_review(jsonb)', 'Deciding a leave request');

-- ---------------------------------------------------------------- Core: the card for one of my to-dos
-- Only for an ask that is on the person's own list right now. A to-do whose stack registered no review has no checks;
-- the card then shows the ask and the way into its stack.
create or replace function my_work_review(p_source text, p_key text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare w jsonb; item jsonb; got jsonb;
begin
  w := my_work();
  if not (w ->> 'allowed')::boolean then return w; end if;
  select x into item from jsonb_array_elements(w -> 'items') x where x ->> 'source' = p_source and x ->> 'key' = p_key;
  if item is null then
    return jsonb_build_object('allowed', false, 'reason', 'That is not on your list. It may already be done.');
  end if;
  if exists (select 1 from core_providers where kind = 'review' and key = p_source) then
    begin got := call_provider('review', p_source, jsonb_build_object('key', p_key));
    exception when others then got := null; end;
  end if;
  return jsonb_build_object('allowed', true, 'item', item, 'review', got);
end $$;
grant execute on function my_work_review(text, text) to authenticated;
revoke execute on function my_work_review(text, text) from public, anon;

select _hand_functions_to_app();
