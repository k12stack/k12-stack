-- 0237 The App: guided contractor pay (2026-12-16, Thomas Lawing: "I don't want to have to open K12stack ... Time to
-- pay contractors should walk me through the process ... I want to know who's on first without having to open the
-- website. I need this app to hold the users hand through each interaction.")
--
-- An answer can now carry steps: for each thing it is about, the step it is on, who may take that step (by name, as
-- check_authority decides, the same rule the step itself uses), what comes after, and one of two buttons. Decide
-- opens the decision card when the step is the person's own; Nudge asks whoever owns the step when it is not.
--
--   steps   [{"ref", "title", "step", "who", "next", "since", "tone", "mine": bool,
--             "decide": {"source", "key", "title", "detail"} | null, "nudge": {"source", "ref"} | null}]
--
-- The first answer with steps is Time to pay contractors (capital.contractor_pay, 0228). A pay application moves
-- through five owners: the project manager enters it from the contractor's application, a construction manager
-- certifies it, the construction director approves it (which makes an Accounts Payable invoice), Accounts Payable
-- approves the invoice (and a second approver at the district's amount), and a payment run pays it.
--
-- Rules set here:
--   * Who owns a step is never stored. It is worked out each time from check_authority with the same department,
--     amount and people barred as the step's own function, so the names are the people who could actually do it.
--   * Certify and approve are decided on the phone with the stack's own functions (certify_pay_app,
--     approve_pay_app, return_pay_app), which check everything again. Accounts Payable's invoice approval was
--     already on the phone (finance.needs_me); the steps open that same card.
--   * A nudge stays inside K12 Stack (Thomas Lawing, 2026-12-16: "Inside K12 Stack only"): a row on the owner's
--     to-do list and an in-app notice through notify(), which a phone shows with only the stack's name and the kind
--     of ask (0222). The topic sends no email by default. One nudge per person per step per day. No record's words
--     go in a push.

-- ---------------------------------------------------------------- who may take a step
-- Active staff in this district for whom check_authority allows the action, lowest level first, so the person who
-- normally does the step leads and the chiefs over them follow.
create or replace function _who_may(p_action text, p_dept text, p_amount numeric default null, p_creators uuid[] default '{}')
returns table (id uuid, full_name text, title text)
language sql stable security definer set search_path = public as $$
  select p.id, p.full_name, p.title
    from people p
   where p.active and p.org_id = current_org() and p.level between 1 and 5
     and check_authority(p.id, p_action, p_dept, p_amount, coalesce(p_creators, '{}')) is null
   order by p.level, p.full_name
$$;
revoke all on function _who_may(text, text, numeric, uuid[]) from public, anon, authenticated;

-- "Pat Lee, AP Manager", "Pat Lee, AP Manager, or 2 others".
create or replace function _who_words(p_names jsonb) returns text language sql immutable set search_path = public as $$
  select case when jsonb_array_length(coalesce(p_names, '[]')) = 0 then 'No one is set up to do this step'
              else concat_ws(', ', p_names -> 0 ->> 'name', nullif(p_names -> 0 ->> 'title', ''))
                   || case jsonb_array_length(p_names) when 1 then '' when 2 then ', or 1 other' else format(', or %s others', jsonb_array_length(p_names) - 1) end end
$$;
revoke all on function _who_words(jsonb) from public, anon, authenticated;

-- ---------------------------------------------------------------- where one contract's pay application stands
-- The step this contract is on for the person asking. "ids" (the owners' people ids) is for the server only; the
-- answer drops it before it reaches the phone.
create or replace function _pay_app_step(p_cc text) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); c construction_contracts; pa pay_apps; i invoices; run payment_runs;
  cap text := dept_for('capital'); ap text := dept_for('accounts_payable');
  pp int := coalesce(setting_num('prompt_pay_days'), 30)::int; second numeric := setting_num('ap_second_approval');
  last_end date := (date_trunc('month', current_date) - interval '1 day')::date;
  month_end date := (date_trunc('month', current_date) + interval '1 month - 1 day')::date;
  proj text; ven text; enterer uuid; code text; what text; nxt text; since date; action text; creators uuid[];
  owners jsonb; mine boolean := false; decide jsonb; tone text := 'warn'; due date; paid boolean := false;
begin
  select * into c from construction_contracts where id = p_cc and org_id = current_org();
  if not found then return null; end if;
  select cp.name into proj from capital_projects cp where cp.id = c.project;
  ven := coalesce((select name from records where id = c.vendor), 'The contractor');
  select * into pa from pay_apps where cc = p_cc order by number desc limit 1;
  -- The project manager who enters the next one: whoever entered the last, or the project's manager.
  enterer := coalesce(pa.submitted_by, (select manager from capital_projects where id = c.project));
  if pa.invoice is not null then
    select * into i from invoices where id = pa.invoice;
    if i.run is not null then select * into run from payment_runs where id = i.run; end if;
  end if;
  paid := pa.id is not null and (pa.status = 'Paid' or i.status = 'Paid');
  due := (pa.submitted_at at time zone _tz())::date + pp;

  if pa.id is null or pa.status = 'Returned' or (paid and pa.period_to < last_end and c.status = 'Active') then
    code := 'enter';
    what := case when pa.status = 'Returned' then format('The project manager enters pay application #%s again. It was sent back.', pa.number)
                 else format('The project manager enters the %s pay application from %s.', to_char(last_end, 'FMMonth'), ven) end;
    nxt := 'Then a construction manager certifies it.';
    since := case when pa.status = 'Returned' then (pa.submitted_at at time zone _tz())::date else last_end + 1 end;
    owners := coalesce((select jsonb_agg(jsonb_build_object('id', p.id, 'name', p.full_name, 'title', p.title))
                          from people p where p.id = enterer and p.active), '[]');
    mine := coalesce(enterer = me, false);
  elsif paid then
    code := 'done'; tone := 'ok';
    what := format('Paid through %s.', to_char(pa.period_to, 'FMMonth FMDD'));
    nxt := case when c.status = 'Active'
                then format('%s''s pay application is due from the project manager after %s.', to_char(month_end, 'FMMonth'), to_char(month_end, 'FMMon FMDD'))
                else 'The contract is past substantial completion; what is left is the retainage release.' end;
    owners := coalesce((select jsonb_agg(jsonb_build_object('id', p.id, 'name', p.full_name, 'title', p.title))
                          from people p where p.id = enterer and p.active), '[]');
    since := null;
  elsif pa.status = 'Submitted' then
    code := 'certify'; action := 'capital.pay_app.certify'; creators := array[pa.submitted_by];
    what := format('A construction manager certifies pay application #%s (%s).', pa.number, money_text(pa.amount_due));
    nxt := 'Then the construction director approves it, and Accounts Payable pays it.';
    since := (pa.submitted_at at time zone _tz())::date;
  elsif pa.status = 'Certified' then
    code := 'approve'; action := 'capital.pay_app.approve'; creators := array[pa.submitted_by, pa.certified_by];
    what := format('The construction director approves pay application #%s (%s).', pa.number, money_text(pa.amount_due));
    nxt := 'Approving it sends an invoice to Accounts Payable to pay.';
    since := (pa.certified_at at time zone _tz())::date;
  elsif i.status = 'Ready for approval' then
    code := 'ap_approve'; action := 'finance.invoice.approve'; cap := ap; creators := array[i.entered_by];
    what := format('Accounts Payable approves the invoice for pay application #%s (%s).', pa.number, money_text(coalesce(i.pay_amount, i.amount)));
    nxt := case when second is not null and coalesce(i.pay_amount, i.amount) >= second
                then 'Then a second approver signs off, and a payment run pays it.' else 'Then a payment run pays it.' end;
    since := (pa.approved_at at time zone _tz())::date;
  elsif i.status = 'Needs second approval' then
    code := 'ap_second'; action := 'finance.invoice.second_approve'; cap := ap; creators := array[i.entered_by, i.approved_by];
    what := format('A second approver signs off on the invoice for pay application #%s (%s).', pa.number, money_text(coalesce(i.pay_amount, i.amount)));
    nxt := 'Then a payment run pays it.';
    since := (pa.approved_at at time zone _tz())::date;
  elsif i.status = 'Ready to pay' then
    code := 'pay_run'; action := 'finance.payment_run.create'; cap := ap; creators := '{}';
    what := format('Accounts Payable puts pay application #%s in the next payment run.', pa.number);
    nxt := 'Then the run is released and the payment is issued.';
    since := (pa.approved_at at time zone _tz())::date;
  elsif i.status = 'In payment run' then
    code := 'release'; action := 'finance.payment.release'; cap := ap;
    creators := array_remove(array[run.created_by, i.entered_by, i.approved_by, i.second_approved_by,
                                   (select created_by from records where id = i.vendor)], null);
    what := format('Accounts Payable releases payment run %s, which pays pay application #%s.', run.id, pa.number);
    nxt := 'Releasing the run issues the payment.';
    since := run.run_date;
  else
    code := 'ap_other'; action := 'finance.invoice.approve'; cap := ap; creators := array_remove(array[i.entered_by], null);
    what := format('Accounts Payable has the invoice for pay application #%s, marked %s.', pa.number, lower(coalesce(i.status, 'not started')));
    nxt := 'Accounts Payable clears it, then a payment run pays it.';
    since := (pa.approved_at at time zone _tz())::date;
  end if;

  if action is not null then
    select coalesce(jsonb_agg(jsonb_build_object('id', w.id, 'name', w.full_name, 'title', w.title)), '[]') into owners
      from _who_may(action, cap, null, creators) w;
    mine := me is not null and check_authority(me, action, cap, null, creators) is null;
  end if;
  if code not in ('enter', 'done') and current_date > due then tone := 'bad'; end if;

  decide := case when not mine then null
                 when code = 'certify' then jsonb_build_object('source', 'capital.pay_apps', 'key', 'Certify:' || pa.id,
                        'title', 'Certify pay application ' || pa.id, 'detail', concat_ws(' · ', ven, proj, money_text(pa.amount_due)))
                 when code = 'approve' then jsonb_build_object('source', 'capital.pay_apps', 'key', 'Approve:' || pa.id,
                        'title', 'Approve pay application ' || pa.id, 'detail', concat_ws(' · ', ven, proj, money_text(pa.amount_due)))
                 when code = 'ap_approve' then jsonb_build_object('source', 'finance.needs_me', 'key', 'Approve an invoice:' || i.id,
                        'title', 'Approve an invoice: ' || ven || ' invoice ' || i.invoice_no, 'detail', money_text(coalesce(i.pay_amount, i.amount)))
                 when code = 'ap_second' then jsonb_build_object('source', 'finance.needs_me', 'key', 'Second approval:' || i.id,
                        'title', 'Second approval: ' || ven || ' invoice ' || i.invoice_no, 'detail', money_text(coalesce(i.pay_amount, i.amount)))
                 end;

  return jsonb_build_object(
    'ref', c.id, 'code', code, 'pay_app', pa.id, 'title', concat_ws(' · ', proj, ven),
    'step', what, 'next', nxt, 'tone', tone, 'mine', mine,
    'who', case when code = 'done' then '' when mine then 'You' else _who_words(owners) end,
    'since', case when since is null then ''
                  when current_date - since <= 0 then 'Waiting since today'
                  else 'Waiting ' || _n_words(current_date - since, 'day', 'days') end
             || case when since is null then '' when code not in ('enter', 'done') then format('. Prompt payment is due %s.', to_char(due, 'FMMon FMDD')) else '.' end,
    'decide', decide,
    'nudge', case when code <> 'done' and not mine and jsonb_array_length(owners) > 0
                  then jsonb_build_object('source', 'capital.contractor_pay', 'ref', c.id) end,
    'period', case when code = 'enter' and pa.status is distinct from 'Returned' then to_char(last_end, 'YYYY-MM') else pa.id end,
    'ids', coalesce((select jsonb_agg(x -> 'id') from jsonb_array_elements(owners) x), '[]'));
end $$;
revoke all on function _pay_app_step(text) from public, anon, authenticated;

-- Every open contract's step: the person's own first, then the late ones.
create or replace function _pay_app_steps() returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(s - 'ids' - 'code' - 'period' - 'pay_app'
           order by (s ->> 'mine')::boolean desc, (s ->> 'code') = 'done', s ->> 'tone' = 'bad' desc, s ->> 'title'), '[]')
    from (select _pay_app_step(c.id) s from construction_contracts c
           where c.org_id = current_org() and c.status in ('Active', 'Substantially complete')) x
   where s is not null
$$;
revoke all on function _pay_app_steps() from public, anon, authenticated;

-- ---------------------------------------------------------------- Time to pay contractors, with its steps
do $do$
declare def text := pg_get_functiondef('capital_contractor_pay_answer(jsonb)'::regprocedure);
        old_ret text := $s$  return jsonb_build_object('facts', '{}'::jsonb, 'missing', '[]'::jsonb, 'private', false, 'count', n, 'rows', rows,
    'link', '#/projects/pay-applications', 'say', ltrim(say));$s$;
        old_dec text := $s$rows jsonb; say text;$s$;
begin
  if position(old_ret in def) = 0 or position(old_dec in def) = 0 then
    raise exception '0237: capital_contractor_pay_answer is not the function this migration expects';
  end if;
  def := replace(def, old_dec, $s$rows jsonb; say text; steps jsonb; open_n int; lead_step jsonb;$s$);
  def := replace(def, old_ret, $s$  -- Who is on first: each open contract's step, the person's own first. The sentence leads with it, so Siri says it.
  steps := _pay_app_steps();
  open_n := (select count(*) from jsonb_array_elements(steps) s where s ->> 'who' <> '');
  lead_step := (select s from jsonb_array_elements(steps) s where s ->> 'who' <> '' limit 1);
  if lead_step is not null then
    say := case when (lead_step ->> 'mine')::boolean then 'The next step is yours: ' || (lead_step ->> 'title') || '. ' || (lead_step ->> 'step')
                else (lead_step ->> 'title') || ': ' || (lead_step ->> 'step') || ' Waiting on ' || (lead_step ->> 'who') || '.' end
           || case when open_n = 2 then ' 1 more contract has a step waiting.'
                   when open_n > 2 then format(' %s more contracts have a step waiting.', open_n - 1) else '' end
           || ' ' || ltrim(say);
  end if;
  return jsonb_build_object('facts', '{}'::jsonb, 'missing', '[]'::jsonb, 'private', false, 'count', n, 'rows', rows,
    'steps', steps, 'link', '#/projects/pay-applications', 'say', ltrim(say));$s$);
  execute def;
end $do$;
revoke all on function capital_contractor_pay_answer(jsonb) from public, anon, authenticated;

-- ---------------------------------------------------------------- nudges
create table pay_app_nudges (
  id        uuid primary key default gen_random_uuid(),
  cc        text not null references construction_contracts(id) on delete cascade,
  step      text not null,                -- the step's code when asked
  ref       text not null,                -- the pay application, or the month an entry is owed for
  person    uuid not null references people(id) on delete cascade,
  asked_by  uuid not null references people(id),
  asked_at  timestamptz not null default now()
);
select _org_table('pay_app_nudges');
create unique index pay_app_nudges_one on pay_app_nudges (org_id, cc, step, ref, person);
create index on pay_app_nudges (person);
revoke select, insert, update, delete on pay_app_nudges from authenticated;

insert into notification_topics (topic, module, label, required, default_channels, subject, body, link) values
  ('capital.pay_app_nudge', 'capital', 'A pay application is waiting on you', false, '{inapp}',
   'A pay application is waiting on you',
   '{asker} asked about {contract}: {step}', '#/projects/pay-applications')
on conflict (topic) do nothing;
insert into notification_templates (org_id, topic, subject, body)
select o.id, t.topic, t.subject, t.body from organizations o, notification_topics t
 where t.topic = 'capital.pay_app_nudge' on conflict do nothing;

create or replace function _nudge_pay_app(p_cc text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); s jsonb; who uuid; asked text[] := '{}'; already text[] := '{}'; nm text;
begin
  if not app_staff('projects', 'business_office') then
    return jsonb_build_object('allowed', false, 'reason', 'Only Construction and Business and Finance staff follow pay applications.');
  end if;
  s := _pay_app_step(p_cc);
  if s is null then return jsonb_build_object('allowed', false, 'reason', 'That contract is not in this district.'); end if;
  if s ->> 'code' = 'done' then return jsonb_build_object('allowed', false, 'reason', 'Nothing is waiting on that contract.'); end if;
  if (s ->> 'mine')::boolean then return jsonb_build_object('allowed', false, 'reason', 'This step is yours.'); end if;
  for who in select (x #>> '{}')::uuid from jsonb_array_elements(s -> 'ids') x limit 3 loop
    nm := (select full_name from people where id = who);
    if exists (select 1 from pay_app_nudges n where n.cc = p_cc and n.step = s ->> 'code' and n.ref = s ->> 'period'
                and n.person = who and n.asked_at > now() - interval '1 day') then
      already := already || nm;
      continue;
    end if;
    insert into pay_app_nudges (cc, step, ref, person, asked_by) values (p_cc, s ->> 'code', s ->> 'period', who, me)
      on conflict (org_id, cc, step, ref, person) do update set asked_by = excluded.asked_by, asked_at = now();
    perform notify(who, 'capital.pay_app_nudge', jsonb_build_object(
      'asker', (select full_name from people where id = me), 'contract', s ->> 'title', 'step', s ->> 'step'));
    asked := asked || nm;
  end loop;
  perform write_audit('capital.pay_app.nudge', 'Allowed', format('%s %s', p_cc, s ->> 'code'));
  return jsonb_build_object('allowed', true, 'asked', to_jsonb(asked), 'already', to_jsonb(already),
    'say', case when cardinality(asked) = 0 then format('%s was already asked today.', array_to_string(already, ' and '))
                else format('I asked %s. It is on their list and their phone.', array_to_string(asked, ' and '))
                     || case when cardinality(already) > 0 then format(' %s was already asked today.', array_to_string(already, ' and ')) else '' end end);
end $$;
revoke all on function _nudge_pay_app(text) from public, anon, authenticated;

-- The one nudge the phone calls. A step names its source; only sources listed here can be nudged.
create or replace function nudge_step(p_source text, p_ref text) returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  if current_person_id() is null or coalesce(current_level(), 6) not between 1 and 5 then
    return jsonb_build_object('allowed', false, 'reason', 'Sign in with your own staff account.');
  end if;
  if p_source = 'capital.contractor_pay' then return _nudge_pay_app(p_ref); end if;
  return jsonb_build_object('allowed', false, 'reason', 'That step can''t be nudged.');
end $$;
revoke all on function nudge_step(text, text) from public, anon;
grant execute on function nudge_step(text, text) to authenticated;

-- ---------------------------------------------------------------- the to-dos: certify, approve, and a nudged entry
-- Certify and Approve for whoever may (Accounts Payable's invoice steps are already on finance.needs_me). A nudge
-- adds who asked to that line. An entry owed by the project manager, or a payment-run step, shows only once someone
-- asked, and only while it is still the step; it leaves the list when the step moves.
create or replace function capital_pay_app_todo(p_args jsonb) returns table (key text, title text, detail text, due date, link text)
language plpgsql stable security definer set search_path = public as $$
#variable_conflict use_column
declare me uuid := current_person_id(); cap text := dept_for('capital'); pp int := coalesce(setting_num('prompt_pay_days'), 30)::int;
begin
  if me is null then return; end if;
  return query
  with asked as (
    select n.cc, n.step, n.ref, (array_agg(a.full_name order by n.asked_at desc))[1] as asker
      from pay_app_nudges n join people a on a.id = n.asked_by
     where n.person = me and n.asked_at > now() - interval '14 days'
     group by n.cc, n.step, n.ref)
  select x.k, x.t, x.d, x.due, '#/projects/pay-applications'::text from (
    select case pa.status when 'Submitted' then 'Certify:' else 'Approve:' end || pa.id k,
           case pa.status when 'Submitted' then 'Certify pay application ' else 'Approve pay application ' end || pa.id t,
           concat_ws(' · ', v.name, cp.name, money_text(pa.amount_due),
                     (select q.asker || ' asked' from asked q where q.cc = pa.cc and q.ref = pa.id and q.step in ('certify', 'approve') limit 1)) d,
           (pa.submitted_at at time zone _tz())::date + pp due
      from pay_apps pa join construction_contracts c on c.id = pa.cc left join records v on v.id = c.vendor
      left join capital_projects cp on cp.id = c.project
     where c.org_id = current_org()
       and ((pa.status = 'Submitted' and check_authority(me, 'capital.pay_app.certify', cap, null, array[pa.submitted_by]) is null)
         or (pa.status = 'Certified' and check_authority(me, 'capital.pay_app.approve', cap, null, array[pa.submitted_by, pa.certified_by]) is null))
    union all
    select 'Nudge:' || q.cc || ':' || q.step, s ->> 'step', concat_ws(' · ', s ->> 'title', q.asker || ' asked'), null::date
      from asked q, _pay_app_step(q.cc) s
     where q.step in ('enter', 'pay_run', 'ap_other') and s ->> 'code' = q.step and s ->> 'period' = q.ref and (s ->> 'mine')::boolean
  ) x;
end $$;
revoke all on function capital_pay_app_todo(jsonb) from public, anon, authenticated;
select _register_provider('todo', 'capital.pay_apps', 'capital', 'capital_pay_app_todo(jsonb)', 'Pay applications waiting on you');

-- ---------------------------------------------------------------- the card behind Certify and Approve
create or replace function capital_pay_app_review(p_args jsonb) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); k text := p_args ->> 'key'; v_kind text := split_part(k, ':', 1); v_id text := substr(k, position(':' in k) + 1);
  pa pay_apps; c construction_contracts; cap text := dept_for('capital'); pp int := coalesce(setting_num('prompt_pay_days'), 30)::int;
  value numeric; billed numeric; due date; days int; reasons jsonb; rec jsonb; ven text; proj text; lines int; why text;
begin
  if v_kind not in ('Certify', 'Approve') then return null; end if;
  select * into pa from pay_apps where id = v_id;
  if not found then return null; end if;
  select * into c from construction_contracts where id = pa.cc and org_id = current_org();
  if not found then return null; end if;
  why := case v_kind when 'Certify' then check_authority(me, 'capital.pay_app.certify', cap, null, array[pa.submitted_by])
                     else check_authority(me, 'capital.pay_app.approve', cap, null, array[pa.submitted_by, pa.certified_by]) end;
  if why is not null or pa.status <> (case v_kind when 'Certify' then 'Submitted' else 'Certified' end) then return null; end if;
  ven := coalesce((select name from records where id = c.vendor), 'The contractor');
  proj := (select name from capital_projects where id = c.project);
  value := c.original_amount + coalesce((select sum(amount) from change_orders where cc = c.id and status = 'Approved'), 0);
  billed := pa.work_to_date + pa.stored_to_date;
  lines := (select count(*) from pay_app_lines where pay_app = pa.id);
  due := (pa.submitted_at at time zone _tz())::date + pp;
  days := due - current_date;
  reasons := jsonb_build_array(
    case when c.status in ('Active', 'Substantially complete')
         then jsonb_build_object('name', 'Contract', 'ok', true, 'text', format('%s is %s.', c.id, lower(c.status)))
         else jsonb_build_object('name', 'Contract', 'ok', false, 'text', format('%s is %s, so it takes no more progress billing.', c.id, lower(c.status)),
                'fix', 'Return it to the project manager.') end,
    case when billed <= value
         then jsonb_build_object('name', 'Billed to date', 'ok', true, 'text', format('%s of %s, %s%% of the contract with approved change orders.',
                money_text(billed), money_text(value), round(100 * billed / nullif(value, 0))))
         else jsonb_build_object('name', 'Billed to date', 'ok', false, 'text', format('%s is more than the contract''s %s with approved change orders.',
                money_text(billed), money_text(value)), 'fix', 'Return it so the contractor bills within the contract, or approve a change order first.') end,
    case when lines > 0 then jsonb_build_object('name', 'Schedule of values', 'ok', true, 'text', format('Billed against %s.', _n_words(lines, 'line', 'lines')))
         else jsonb_build_object('name', 'Schedule of values', 'ok', null, 'text', 'No schedule of values lines are attached.',
                'fix', 'Check the contractor''s application against the schedule of values.') end,
    case when pa.retainage_pct = c.retainage_pct
         then jsonb_build_object('name', 'Retainage', 'ok', true, 'text', format('%s%% held, %s to date, as the contract says.', trim_scale(pa.retainage_pct), money_text(pa.retainage_to_date)))
         else jsonb_build_object('name', 'Retainage', 'ok', null, 'text', format('%s%% held; the contract says %s%%.', trim_scale(pa.retainage_pct), trim_scale(c.retainage_pct)),
                'fix', 'Make sure the change in retainage was agreed in writing.') end,
    case when days < 0 then jsonb_build_object('name', 'Prompt payment', 'ok', null, 'text', format('Payment was due %s, %s ago.', to_char(due, 'FMMon FMDD'), _n_words(-days, 'day', 'days')),
                'fix', 'Decide today; interest runs on a late payment (Gov''t Code 2251.025).')
         when days <= 10 then jsonb_build_object('name', 'Prompt payment', 'ok', null, 'text', format('Payment is due %s, in %s.', to_char(due, 'FMMon FMDD'), _n_words(days, 'day', 'days')),
                'fix', 'Decide soon so Accounts Payable has time to pay it.')
         else jsonb_build_object('name', 'Prompt payment', 'ok', true, 'text', format('Payment is due %s.', to_char(due, 'FMMon FMDD'))) end,
    case v_kind when 'Certify'
         then jsonb_build_object('name', 'Separation of duties', 'ok', true, 'text', format('%s entered it; you did not.',
                coalesce((select full_name from people where id = pa.submitted_by), 'Someone else')))
         else jsonb_build_object('name', 'Separation of duties', 'ok', true, 'text', format('%s entered it and %s certified it; you did neither.',
                coalesce((select full_name from people where id = pa.submitted_by), 'Someone else'),
                coalesce((select full_name from people where id = pa.certified_by), 'someone else'))) end)
    || case v_kind when 'Certify'
            then jsonb_build_array(jsonb_build_object('name', 'Work in place', 'ok', null,
                   'text', 'Certifying says the work billed is in place. Only someone who has seen the site can say that.',
                   'fix', 'Compare the billed lines with what you saw on your last site visit.'))
            else '[]'::jsonb end;
  rec := _review_rec(reasons, case v_kind when 'Certify' then 'Certify' else 'Approve' end,
                     case v_kind when 'Certify' then 'Certify once the work matches' else 'Approve, and mind the note' end, 'Return it for now');
  return jsonb_build_object(
    'facts', jsonb_build_array(jsonb_build_array('Pay application', format('%s (#%s)', pa.id, pa.number)),
                               jsonb_build_array('Contractor', ven), jsonb_build_array('Project', coalesce(proj, c.project)),
                               jsonb_build_array('Period to', to_char(pa.period_to, 'FMMon FMDD, YYYY')),
                               jsonb_build_array('Amount due', money_text(pa.amount_due))),
    'rec', rec || jsonb_build_object('recommend', case when (rec ->> 'tone') = 'bad' then 'decline' else 'approve' end));
end $$;
revoke all on function capital_pay_app_review(jsonb) from public, anon, authenticated;
select _register_provider('review', 'capital.pay_apps', 'capital', 'capital_pay_app_review(jsonb)', 'Certifying or approving a pay application');

-- The phone calls the stack's own functions to decide (0010). They were already published to signed-in people.
grant execute on function certify_pay_app(text), approve_pay_app(text), return_pay_app(text, text) to authenticated;

select _hand_functions_to_app();
