-- 0211 The App, phase 5: the assistant's walk-throughs (docs/work-orders/2026-12-10-app.md; docs/design/app.md, Assistant).
--
-- A person says what they need ("it's cold in here", "I need to order a computer") and the assistant walks them
-- through it: it asks only for what is missing, runs the stack's own checks as a check card, and submits through the
-- stack's own function when the person says yes. The steps belong to the stack that owns the work, so a stack
-- registers a `process` provider (0144): one function that answers four questions.
--
--   process   f(p_args jsonb) returns jsonb
--     {"op": "describe"}                 {"title", "app", "can": boolean, "say": [phrases a person might use],
--                                         "facts": [{"key", "label", "ask", "kind": text|number|date|choice, "optional"}]}
--     {"op": "choices", "fact": k}       [{"value", "label"}]            the district's own list for a choice fact
--     {"op": "preview", "facts": {...}}  {"facts": {...}, "missing": [k], "review": {"facts", "rec"}}   reads only
--     {"op": "submit",  "facts": {...}}  the answer of the stack's own function ({"allowed", "id", "reason", ...})
--
-- describe, choices and preview read; only submit writes, and it writes by calling the stack's existing function, so
-- every authority check, limit and audit line is the one that function already has. Core adds none and skips none.
-- The model (Gemma, on the device or on the district's server) only helps understand what the person said: which
-- process, and which facts are in their words. It never calls submit; a person's yes does.

alter table core_providers drop constraint core_providers_kind_check;
alter table core_providers add constraint core_providers_kind_check
  check (kind in ('report_feed', 'audience', 'sync_import', 'records_search', 'todo', 'measure', 'review', 'process'));

create or replace function _provider_shape(p_kind text) returns text language sql immutable set search_path = public as $$
  select case p_kind
    when 'report_feed' then 'TABLE(record_type text, record_key text, source_ref text, data jsonb)'
    when 'audience'    then 'TABLE(person uuid, channel_hints jsonb)'
    when 'sync_import' then 'jsonb'
    when 'records_search' then 'TABLE(ref text, title text, kind text, at timestamp with time zone, held_by text, dup_key text, meta jsonb)'
    when 'todo'        then 'TABLE(key text, title text, detail text, due date, link text)'
    when 'measure'     then 'TABLE(key text, label text, value text, tone text, link text, starter boolean)'
    when 'review'      then 'jsonb'
    when 'process'     then 'jsonb' end
$$;

-- A check that was never run because an earlier one stopped is marked skipped: it is shown, and counted as neither a
-- pass nor a review.
create or replace function _review_rec(p_reasons jsonb, p_ready text, p_review text, p_stop text) returns jsonb
language sql immutable set search_path = public as $$
  select jsonb_build_object('reasons', p_reasons,
    'tone', case when s.stops > 0 then 'bad' when s.reviews > 0 then 'warn' else 'ok' end,
    'verdict', case when s.stops > 0 then p_stop when s.reviews > 0 then p_review else p_ready end,
    'summary', case when s.stops > 0 then format('%s of %s checks stopped.', s.stops, s.n)
                    when s.reviews > 0 then format('%s of %s checks need your review.', s.reviews, s.n)
                    else format('All %s checks passed.', s.n) end)
    from (select count(*) as n, count(*) filter (where (x ->> 'ok') = 'false') as stops,
                 count(*) filter (where (x -> 'ok' = 'null'::jsonb or not x ? 'ok') and not coalesce((x ->> 'skipped')::boolean, false)) as reviews
            from jsonb_array_elements(p_reasons) x) s
$$;

-- ---------------------------------------------------------------- Work Order: report a maintenance problem
create or replace function facilities_request_process(p_args jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare op text := p_args ->> 'op'; f jsonb := coalesce(p_args -> 'facts', '{}'); me uuid := current_person_id();
  loc records; miss text[] := '{}'; reasons jsonb; dup record; r jsonb; cat text; pri text;
begin
  if op = 'describe' then
    return jsonb_build_object('title', 'Report a maintenance problem', 'app', 'work_orders',
      'can', me is not null and coalesce(current_level(), -1) between 1 and 5,
      'say', jsonb_build_array('work order', 'maintenance', 'repair', 'fix', 'broken', 'not working', 'leak', 'cold', 'hot', 'air conditioning', 'heat', 'lights', 'toilet', 'door'),
      'facts', jsonb_build_array(
        jsonb_build_object('key', 'title', 'label', 'Problem', 'ask', 'What is the problem?', 'kind', 'text'),
        jsonb_build_object('key', 'location_key', 'label', 'Campus or building', 'ask', 'Which campus or building is it in?', 'kind', 'choice'),
        jsonb_build_object('key', 'room', 'label', 'Room or area', 'ask', 'Which room or area?', 'kind', 'text'),
        jsonb_build_object('key', 'category', 'label', 'Kind of work', 'ask', 'What kind of work is it?', 'kind', 'choice', 'optional', true),
        jsonb_build_object('key', 'priority', 'label', 'Priority', 'ask', 'How urgent is it?', 'kind', 'choice', 'optional', true)));
  elsif op = 'choices' then
    return case p_args ->> 'fact'
      when 'location_key' then (select coalesce(jsonb_agg(jsonb_build_object('value', key, 'label', name) order by name), '[]') from records where kind = 'location')
      when 'category' then (select coalesce(jsonb_agg(jsonb_build_object('value', c, 'label', c)), '[]') from settings, jsonb_array_elements_text(value) c where key = 'wo_categories')
      when 'priority' then '[{"value":"Low","label":"Low"},{"value":"Medium","label":"Medium"},{"value":"High","label":"High"},{"value":"Emergency","label":"Emergency"}]'::jsonb
      else '[]'::jsonb end;
  end if;
  select * into loc from records where kind = 'location' and key = f ->> 'location_key';
  cat := (select c from settings, jsonb_array_elements_text(value) c where key = 'wo_categories' and c = f ->> 'category');
  pri := case when f ->> 'priority' in ('Low', 'Medium', 'High', 'Emergency') then f ->> 'priority' else 'Medium' end;
  if nullif(trim(f ->> 'title'), '') is null then miss := miss || 'title'::text; end if;
  if loc.id is null then miss := miss || 'location_key'::text; end if;
  if nullif(trim(f ->> 'room'), '') is null then miss := miss || 'room'::text; end if;
  f := jsonb_strip_nulls(jsonb_build_object('title', left(trim(f ->> 'title'), 120), 'location_key', loc.key, 'room', left(trim(f ->> 'room'), 80), 'category', cat, 'priority', pri));
  if op = 'preview' then
    select w.id, w.title into dup from work_orders w
     where w.location = loc.id and w.status <> 'Completed' and w.created_at > now() - interval '7 days'
       and (cat is null or w.category is not distinct from cat) order by w.created_at desc limit 1;
    reasons := jsonb_build_array(
      case when loc.id is not null and not ('room' = any (miss)) then jsonb_build_object('name', 'Where it is', 'ok', true, 'text', loc.name || ', ' || (f ->> 'room') || '.')
           when loc.id is not null then jsonb_build_object('name', 'Where it is', 'ok', null, 'text', loc.name || ', with no room or area.', 'fix', 'Add the room so the technician can find it.')
           else jsonb_build_object('name', 'Where it is', 'ok', false, 'text', 'No campus or building chosen.', 'fix', 'Choose the campus or building.') end,
      case when 'title' = any (miss) then jsonb_build_object('name', 'The problem', 'ok', false, 'text', 'Nothing describes the problem yet.', 'fix', 'Say what is wrong in a few words.')
           else jsonb_build_object('name', 'The problem', 'ok', true, 'text', (f ->> 'title') || case when cat is null then '.' else '. Kind of work: ' || cat || '.' end) end,
      case when dup.id is null then jsonb_build_object('name', 'Already reported', 'ok', true, 'text', 'No open request like this at that building in the last 7 days.')
           else jsonb_build_object('name', 'Already reported', 'ok', null, 'text', format('%s is already open there: %s.', dup.id, dup.title),
                  'fix', 'If it is the same problem, do not send another. If it is a different one, go ahead.') end);
    return jsonb_build_object('facts', f, 'missing', to_jsonb(miss),
      'review', jsonb_build_object('facts', jsonb_build_array(jsonb_build_array('Priority', pri)),
                                   'rec', _review_rec(reasons, 'Ready to send', 'Review, then send', 'Not ready to send')));
  elsif op = 'submit' then
    r := save_wo_draft(coalesce(p_args ->> 'said', f ->> 'title'), f, 'assistant');
    if not coalesce((r ->> 'allowed')::boolean, false) then return r; end if;
    return confirm_wo_draft((r ->> 'id')::uuid);
  end if;
  return null;
end $$;
revoke all on function facilities_request_process(jsonb) from public, anon, authenticated;
select _register_provider('process', 'facilities.request', 'facilities', 'facilities_request_process(jsonb)', 'Report a maintenance problem');

-- ---------------------------------------------------------------- Business and Finance: request a purchase
-- The check card is requisition_checks itself (0085): contract, competitive threshold, budget, in that order; a
-- check after the one that stopped is not run. Submit is submit_requisition.
create or replace function procurement_requisition_process(p_args jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare op text := p_args ->> 'op'; f jsonb := coalesce(p_args -> 'facts', '{}'); me uuid := current_person_id();
  ven records; acct records; amt numeric; dept text; miss text[] := '{}'; c record; reasons jsonb; stopped int; notrun jsonb;
begin
  if op = 'describe' then
    return jsonb_build_object('title', 'Request a purchase', 'app', 'business_office',
      'can', me is not null and coalesce(current_level(), -1) between 1 and 5 and person_rank(me) >= 1,
      'say', jsonb_build_array('order', 'buy', 'purchase', 'requisition', 'req', 'need a', 'need to get', 'quote'),
      'facts', jsonb_build_array(
        jsonb_build_object('key', 'title', 'label', 'What you need', 'ask', 'What do you need to buy?', 'kind', 'text'),
        jsonb_build_object('key', 'amount', 'label', 'Amount', 'ask', 'About how much will it cost, in dollars?', 'kind', 'number'),
        jsonb_build_object('key', 'vendor_key', 'label', 'Vendor', 'ask', 'Which vendor?', 'kind', 'choice'),
        jsonb_build_object('key', 'account_key', 'label', 'Budget account', 'ask', 'Which budget account pays for it?', 'kind', 'choice'),
        jsonb_build_object('key', 'department', 'label', 'Department', 'ask', 'Which of your departments is this for?', 'kind', 'choice')));
  elsif op = 'choices' then
    return case p_args ->> 'fact'
      when 'vendor_key' then (select coalesce(jsonb_agg(jsonb_build_object('value', key, 'label', name) order by name), '[]') from records where kind = 'vendor')
      when 'account_key' then (select coalesce(jsonb_agg(jsonb_build_object('value', key, 'label', name) order by name), '[]') from records where kind = 'account_code')
      when 'department' then (select coalesce(jsonb_agg(jsonb_build_object('value', u.id, 'label', u.name) order by u.name), '[]')
                                from role_assignments ra join org_units u on u.id = ra.department_id where ra.person_id = me)
      else '[]'::jsonb end;
  end if;
  select * into ven from records where kind = 'vendor' and key = f ->> 'vendor_key';
  select * into acct from records where kind = 'account_code' and key = f ->> 'account_key';
  amt := case when (f ->> 'amount') ~ '^\s*[0-9]+(\.[0-9]+)?\s*$' and (f ->> 'amount')::numeric > 0 then round((f ->> 'amount')::numeric, 2) end;
  dept := (select ra.department_id from role_assignments ra where ra.person_id = me
            order by (ra.department_id = f ->> 'department') desc, ra.department_id limit 1);
  if nullif(trim(f ->> 'title'), '') is null then miss := miss || 'title'::text; end if;
  if amt is null then miss := miss || 'amount'::text; end if;
  if ven.id is null then miss := miss || 'vendor_key'::text; end if;
  if acct.id is null then miss := miss || 'account_key'::text; end if;
  f := jsonb_strip_nulls(jsonb_build_object('title', left(trim(f ->> 'title'), 120), 'amount', amt, 'vendor_key', ven.key, 'account_key', acct.key, 'department', dept));
  if op = 'preview' then
    if cardinality(miss) > 0 then return jsonb_build_object('facts', f, 'missing', to_jsonb(miss), 'review', null); end if;
    select * into c from requisition_checks(ven.id, acct.id, amt);
    stopped := case when c.status like 'Stopped: contract%' or c.status = 'Stopped: over contract limit' then 1
                    when c.status = 'Held: procurement needed' then 2 when c.status = 'Stopped: over budget' then 3 else 0 end;
    notrun := jsonb_build_object('ok', null, 'skipped', true, 'text', 'Not run. The request already stopped.');
    reasons := jsonb_build_array(
      jsonb_build_object('name', 'Contract') || case
        when stopped = 1 then jsonb_build_object('ok', false, 'text', c.note, 'fix', 'Send it to Purchasing: the contract has to be renewed, raised by the board or rebid first.')
        when c.contract is not null then jsonb_build_object('ok', true, 'text', split_part(c.note, ' Over the grant', 1))
        else jsonb_build_object('ok', true, 'text', 'No contract with this vendor. The competitive threshold decides.') end,
      jsonb_build_object('name', 'Competitive threshold') || case
        when stopped = 1 then notrun
        when stopped = 2 then jsonb_build_object('ok', false, 'text', c.note, 'fix', 'Send it to Purchasing to run a competitive method before anything is ordered.')
        when c.contract is not null then jsonb_build_object('ok', true, 'text', 'Bought under a board-approved contract.')
        else jsonb_build_object('ok', true, 'text', 'Spending with this vendor stays under the district''s threshold, or the purchase is exempt.') end,
      jsonb_build_object('name', 'Budget available') || case
        when stopped in (1, 2) then notrun
        when stopped = 3 then jsonb_build_object('ok', false, 'text', c.note, 'fix', 'Request a budget transfer, or choose another account.')
        when c.note like '%Over the grant budget%' then jsonb_build_object('ok', null, 'text', 'Over the grant budget' || split_part(c.note, 'Over the grant budget', 2),
               'fix', 'Federal Programs reviews it before it can be approved.')
        else jsonb_build_object('ok', true, 'text', 'The account has room for this purchase.') end);
    return jsonb_build_object('facts', f, 'missing', '[]'::jsonb,
      'review', jsonb_build_object(
        'facts', jsonb_build_array(jsonb_build_array('Vendor', ven.name), jsonb_build_array('Account', acct.name), jsonb_build_array('Amount', '$' || to_char(amt, 'FM999,999,990.00'))),
        'rec', _review_rec(reasons, 'Ready to send for approval', 'Review before sending', 'It will be stopped') || jsonb_build_object('status', c.status)));
  elsif op = 'submit' then
    if cardinality(miss) > 0 then return jsonb_build_object('allowed', false, 'reason', 'Still needed: ' || array_to_string(miss, ', ') || '.'); end if;
    return submit_requisition(f ->> 'title', dept, acct.key, ven.key, amt);
  end if;
  return null;
end $$;
revoke all on function procurement_requisition_process(jsonb) from public, anon, authenticated;
select _register_provider('process', 'procurement.requisition', 'procurement', 'procurement_requisition_process(jsonb)', 'Request a purchase');

-- ---------------------------------------------------------------- Human Resource: ask for time off
create or replace function people_absence_process(p_args jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare op text := p_args ->> 'op'; f jsonb := coalesce(p_args -> 'facts', '{}'); me uuid := current_person_id();
  t leave_types; d1 date; d2 date; miss text[] := '{}'; plan jsonb; problems jsonb; covered text; reasons jsonb; clash boolean;
begin
  if op = 'describe' then
    return jsonb_build_object('title', 'Ask for time off', 'app', 'campus',
      'can', me is not null and coalesce(current_level(), -1) between 1 and 5,
      'say', jsonb_build_array('time off', 'day off', 'absence', 'leave', 'be out', 'out sick', 'sick', 'vacation', 'personal day', 'off on', 'off tomorrow'),
      'facts', jsonb_build_array(
        jsonb_build_object('key', 'starts', 'label', 'First day', 'ask', 'Which day or days do you need off?', 'kind', 'date'),
        jsonb_build_object('key', 'ends', 'label', 'Last day', 'ask', 'What is the last day?', 'kind', 'date', 'optional', true),
        jsonb_build_object('key', 'leave_type', 'label', 'Leave', 'ask', 'Which leave should it use?', 'kind', 'choice')));
  elsif op = 'choices' then
    perform _hr_ensure_leave_types();
    return case p_args ->> 'fact' when 'leave_type' then
      (select coalesce(jsonb_agg(jsonb_build_object('value', id, 'label', name) order by sort), '[]') from leave_types where active)
      else '[]'::jsonb end;
  end if;
  perform _hr_ensure_leave_types();
  select * into t from leave_types where id = f ->> 'leave_type' and active;
  begin d1 := (f ->> 'starts')::date; d2 := coalesce((f ->> 'ends')::date, d1); exception when others then d1 := null; end;
  if d1 is null or d2 < d1 then miss := miss || 'starts'::text; end if;
  if t.id is null then miss := miss || 'leave_type'::text; end if;
  f := jsonb_strip_nulls(jsonb_build_object('starts', d1, 'ends', d2, 'leave_type', t.id));
  if op = 'preview' then
    if cardinality(miss) > 0 then return jsonb_build_object('facts', f, 'missing', to_jsonb(miss), 'review', null); end if;
    plan := _hr_absence_plan(me, t.id, d1, d2, null, null);
    problems := coalesce(plan -> 'problems', '[]') || case when plan ? 'problem' then jsonb_build_array(plan ->> 'problem') else '[]'::jsonb end;
    clash := exists (select 1 from absences where person = me and status in ('Requested', 'Approved') and daterange(starts, ends, '[]') && daterange(d1, d2, '[]'));
    select string_agg(format('%s %s', trim_scale((c.value)::numeric), lt.name), ', ') into covered
      from jsonb_each_text(coalesce(plan -> 'charged', '{}')) c join leave_types lt on lt.id = c.key;
    reasons := jsonb_build_array(
      case when clash then jsonb_build_object('name', 'Dates', 'ok', false, 'text', 'These dates overlap another absence of yours.', 'fix', 'Change the dates, or withdraw the other request first.')
           else jsonb_build_object('name', 'Dates', 'ok', true, 'text', to_char(d1, 'FMMon FMDD') || case when d2 > d1 then ' to ' || to_char(d2, 'FMMon FMDD') else '' end
                  || case when plan ? 'workdays' then format(': %s workday(s).', trim_scale((plan ->> 'workdays')::numeric)) else '.' end) end,
      case when jsonb_array_length(problems) = 0 then jsonb_build_object('name', 'Leave rules', 'ok', true, 'text', 'Within the limits for ' || t.name || '.')
           else jsonb_build_object('name', 'Leave rules', 'ok', false, 'text', (select string_agg(x, ' ') from jsonb_array_elements_text(problems) x),
                  'fix', 'Choose other dates or another kind of leave, or ask Human Resource.') end,
      case when plan ? 'problem' then jsonb_build_object('name', 'Leave available', 'ok', null, 'skipped', true, 'text', 'Not run. The request already stopped.')
           when coalesce((plan ->> 'unpaid_days')::numeric, 0) = 0
           then jsonb_build_object('name', 'Leave available', 'ok', true, 'text', case when covered is null then t.name || ' is paid on its own. No balance is used.' else 'Covered by ' || covered || '.' end)
           else jsonb_build_object('name', 'Leave available', 'ok', null,
                  'text', format('%s day(s) would be unpaid%s.', trim_scale((plan ->> 'unpaid_days')::numeric), case when covered is null then '' else '; the rest is covered by ' || covered end),
                  'fix', 'Send it only if you expect unpaid days, or shorten the request.') end);
    return jsonb_build_object('facts', f, 'missing', '[]'::jsonb,
      'review', jsonb_build_object('facts', jsonb_build_array(jsonb_build_array('Leave', t.name)),
                                   'rec', _review_rec(reasons, 'Ready to send to your supervisor', 'Review before sending', 'It cannot be sent as it is')));
  elsif op = 'submit' then
    if cardinality(miss) > 0 then return jsonb_build_object('allowed', false, 'reason', 'Still needed: ' || array_to_string(miss, ', ') || '.'); end if;
    return request_absence(me, t.id, d1, d2);
  end if;
  return null;
end $$;
revoke all on function people_absence_process(jsonb) from public, anon, authenticated;
select _register_provider('process', 'people.absence', 'people', 'people_absence_process(jsonb)', 'Ask for time off');

-- ---------------------------------------------------------------- Core: what I can ask for, and one step of it
create or replace function my_processes() returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); out jsonb := '[]'; p record; d jsonb;
begin
  if me is null or coalesce(current_level(), 6) = 6 then
    return jsonb_build_object('allowed', false, 'reason', 'Sign in with your own staff account first.');
  end if;
  for p in select c.key, c.module from core_providers c
            where c.kind = 'process'
              and (c.module = 'core' or exists (select 1 from org_stacks o where o.org_id = current_org() and o.stack_id = c.module))
            order by c.key loop
    begin
      d := call_provider('process', p.key, '{"op":"describe"}');
      if coalesce((d ->> 'can')::boolean, false) then out := out || ((d - 'can') || jsonb_build_object('key', p.key)); end if;
    exception when others then null;
    end;
  end loop;
  return jsonb_build_object('allowed', true, 'items', out);
end $$;

-- choices and preview read; submit is the person's yes, and runs the stack's own function with its own checks.
create or replace function process_step(p_key text, p_op text, p_args jsonb default '{}') returns jsonb
language plpgsql security definer set search_path = public as $$
declare m jsonb;
begin
  if p_op not in ('choices', 'preview', 'submit') then
    return jsonb_build_object('allowed', false, 'reason', 'That is not a step.');
  end if;
  m := my_processes();
  if not (m ->> 'allowed')::boolean then return m; end if;
  if not exists (select 1 from jsonb_array_elements(m -> 'items') x where x ->> 'key' = p_key) then
    return jsonb_build_object('allowed', false, 'reason', 'That is not something you can start from here.');
  end if;
  if p_op = 'submit' then
    return call_provider('process', p_key, coalesce(p_args, '{}') || '{"op":"submit"}');
  end if;
  return jsonb_build_object('allowed', true, 'answer', call_provider('process', p_key, coalesce(p_args, '{}') || jsonb_build_object('op', p_op)));
end $$;
grant execute on function my_processes(), process_step(text, text, jsonb) to authenticated;
revoke execute on function my_processes(), process_step(text, text, jsonb) from public, anon;

select _hand_functions_to_app();
