-- 0272: Payroll on the phone (2026-12-20).
--
-- Thomas, Dec 19: "I never want anything to be available on the web and not the app. I need them both to be in sync
-- always. Add the payroll to the app and anything else that's not on there." Dec 20: "Native only."
--
-- Everything the website's three Payroll screens show (Payroll, Pay runs, Payroll setup; 0149, 0257), for the same
-- people:
--   * payroll_app(), payroll_run_app(run), payroll_setup_app() and payroll_person_app(person) give the phone each
--     screen in one call, to read. Each is Payroll staff and the chief over Payroll only (payroll_staff(), as
--     payroll_overview()). Withholding orders are Managers in Payroll only, as on the website.
--   * Pay runs and one-time adjustments waiting on the person come to their list (payroll.runs, payroll.adjustments)
--     with the run's own checks and who is on first. The steps themselves are taken on the website. Thomas, Dec 19:
--     "Anything extremely sensitive like sending money out stays on the site." and "Once it hits business and finance
--     it's got to be on the site so I can have better security parameters". Payroll is Business and Finance, so the
--     phone shows Payroll and never changes it.
--   * "Where payroll stands" (payroll.status) says each open run's step and who is on first. Counts and dates only:
--     no one's pay is said aloud or put on a lock screen.

-- ---------------------------------------------------------------- who and what a release touches
-- Everyone release_pay_run keeps from releasing: whoever drafted it, and whoever hired someone it pays for the first time.
create or replace function _payroll_release_creators(p_run text) returns uuid[]
language sql stable security definer set search_path = public as $$
  select array_remove(array[(select drafted_by from pay_runs where id = p_run)]
         || coalesce((select array_agg(distinct x.hired_by) from payroll_people x
                       where x.person in (select person from pay_run_lines where run = p_run)
                         and not exists (select 1 from paychecks c where c.person = x.person and c.status = 'Issued')
                         and x.hired_by is not null), '{}'), null)
$$;
revoke all on function _payroll_release_creators(text) from public, anon, authenticated;

create or replace function _payroll_name(p uuid) returns text language sql stable security definer set search_path = public as $$
  select full_name from people where id = p
$$;
revoke all on function _payroll_name(uuid) from public, anon, authenticated;

-- One run's step: what happens next and who takes it.
create or replace function _payroll_run_step(p_run text) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare r pay_runs; me uuid := current_person_id(); owners jsonb; mine boolean := false; what text; code text; n_block int;
begin
  select * into r from pay_runs where id = p_run and org_id = current_org();
  if not found then return null; end if;
  n_block := (select count(*) from pay_run_exceptions e where e.run = r.id and e.blocking);
  if r.status = 'Draft' then
    code := 'submit';
    what := case when n_block > 0 then format('%s clears %s and submits it.', _payroll_name(r.drafted_by), _n_words(n_block, 'blocking exception', 'blocking exceptions'))
                 else format('%s, who drafted it, submits it.', _payroll_name(r.drafted_by)) end;
    owners := jsonb_build_array(jsonb_build_object('id', r.drafted_by, 'name', _payroll_name(r.drafted_by),
                                                   'title', (select title from people where id = r.drafted_by)));
    mine := r.drafted_by = me;
  elsif r.status = 'Submitted' then
    code := 'approve';
    what := case when n_block > 0 then format('A Manager in Payroll approves it once %s cleared.', _n_words(n_block, 'blocking exception is', 'blocking exceptions are'))
                 else 'A Manager in Payroll other than whoever drafted it approves it.' end;
    select coalesce(jsonb_agg(jsonb_build_object('id', w.id, 'name', w.full_name, 'title', w.title)), '[]') into owners
      from _who_may('payroll.run.approve', 'payroll', null, array[r.drafted_by]) w;
    mine := check_authority(me, 'payroll.run.approve', 'payroll', null, array[r.drafted_by]) is null;
  elsif r.status = 'Approved' then
    code := 'release';
    what := 'Someone who may release pay, other than whoever drafted it, releases it. That issues the paychecks.';
    select coalesce(jsonb_agg(jsonb_build_object('id', w.id, 'name', w.full_name, 'title', w.title)), '[]') into owners
      from _who_may('payroll.run.release', 'payroll', null, _payroll_release_creators(r.id)) w;
    mine := check_authority(me, 'payroll.run.release', 'payroll', null, _payroll_release_creators(r.id)) is null;
  else
    code := 'done';
    what := format('Released %s.', to_char(r.released_at at time zone _tz(), 'FMMon FMDD'));
    owners := '[]';
  end if;
  return jsonb_build_object('code', code, 'step', what, 'text', what, 'mine', mine and code <> 'done',
    'who', case when code = 'done' then '' when mine then 'You' else _who_words(owners) end, 'blocking', n_block);
end $$;
revoke all on function _payroll_run_step(text) from public, anon, authenticated;

-- ---------------------------------------------------------------- the Payroll screen
create or replace function payroll_app() returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); o jsonb := payroll_overview();
begin
  if o is null then
    return jsonb_build_object('allowed', false, 'reason', 'Payroll staff and the chief over Payroll see Payroll.');
  end if;
  return jsonb_build_object('allowed', true, 'overview', o,
    'manager', payroll_manager(),
    'may_draft', check_authority(me, 'payroll.run.draft', 'payroll') is null,
    'groups', (select coalesce(jsonb_agg(jsonb_build_object('id', g.id, 'name', g.name, 'frequency', g.frequency, 'pay_type', g.pay_type,
                                                            'people', (select count(*) from payroll_people p where p.pay_group = g.id and p.status = 'Active'))
                                         order by g.name), '[]') from pay_groups g where g.org_id = current_org()),
    'runs', (select coalesce(jsonb_agg(jsonb_build_object('id', r.id, 'group', r.pay_group, 'pay_date', r.pay_date, 'kind', r.kind, 'status', r.status,
                                                          'gross', money_text(r.gross), 'net', money_text(r.net),
                                                          'people', (select count(distinct person) from pay_run_lines where run = r.id),
                                                          'next', _payroll_run_step(r.id))
                                       order by r.pay_date desc, r.id desc), '[]')
               from (select * from pay_runs where org_id = current_org() order by pay_date desc, id desc limit 40) r),
    'adjustments', (select coalesce(jsonb_agg(jsonb_build_object('id', a.id, 'person', _payroll_name(a.person), 'amount', money_text(a.amount),
                                                                 'note', a.note, 'status', a.status, 'paid_run', a.paid_run,
                                                                 'entered_by', _payroll_name(a.entered_by), 'approved_by', _payroll_name(a.approved_by),
                                                                 'may_approve', a.status = 'Pending' and check_authority(me, 'payroll.adjust.approve', 'payroll', abs(a.amount), array[a.entered_by, a.person]) is null)
                                              order by case a.status when 'Pending' then 0 when 'Approved' then 1 else 2 end, a.id), '[]')
                      from pay_adjustments a where a.org_id = current_org()),
    'paychecks', (select coalesce(jsonb_agg(jsonb_build_object('id', c.id, 'run', c.run, 'person', _payroll_name(c.person), 'pay_date', c.pay_date,
                                                               'number', c.number, 'gross', money_text(c.gross), 'net', money_text(c.net), 'status', c.status,
                                                               'void_reason', c.void_reason, 'reissued_as', c.reissued_as)
                                            order by c.pay_date desc, c.id desc), '[]')
                    from (select * from paychecks where org_id = current_org() order by pay_date desc, id desc limit 60) c),
    'rates', (select coalesce(jsonb_agg(jsonb_build_object('kind', s.kind, 'covers', s.covers, 'status', s.status, 'publisher', s.publisher,
                                                           'document', s.document, 'edition', s.edition, 'checked', s.checked, 'next_check', s.next_check)
                                        order by s.kind, s.covers), '[]') from payroll_rate_sources s),
    'people', (select coalesce(jsonb_agg(jsonb_build_object('id', p.person, 'name', _payroll_name(p.person)) order by _payroll_name(p.person)), '[]')
                 from payroll_people p where p.org_id = current_org() and p.status = 'Active'));
end $$;

-- ---------------------------------------------------------------- one pay run
create or replace function payroll_run_app(p_run text) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare r pay_runs; me uuid := current_person_id(); step jsonb; prev pay_runs; ex jsonb; people jsonb; used jsonb; checks jsonb; o jsonb := payroll_overview();
begin
  if o is null then return jsonb_build_object('allowed', false, 'reason', 'Payroll staff and the chief over Payroll see pay runs.'); end if;
  select * into r from pay_runs where id = p_run and org_id = current_org();
  if not found then return jsonb_build_object('allowed', false, 'reason', 'There is no such pay run.'); end if;
  step := _payroll_run_step(r.id);
  select * into prev from pay_runs where org_id = current_org() and pay_group = r.pay_group and status = 'Released' and pay_date < r.pay_date
   order by pay_date desc limit 1;
  select coalesce(jsonb_agg(jsonb_build_object('person', coalesce(_payroll_name(e.person), 'The whole run'), 'kind', e.kind, 'blocking', e.blocking, 'message', e.message)
                            order by e.blocking desc, _payroll_name(e.person)), '[]') into ex
    from pay_run_exceptions e where e.run = r.id;
  select coalesce(jsonb_agg(x order by x ->> 'name'), '[]') into people from (
    select jsonb_build_object('id', l.person, 'name', _payroll_name(l.person),
             'gross', money_text(sum(l.amount) filter (where l.kind = 'earning')),
             'net', money_text(coalesce(sum(l.amount) filter (where l.kind = 'earning'), 0) - coalesce(sum(l.amount) filter (where l.kind in ('deduction', 'tax')), 0)),
             'lines', jsonb_agg(jsonb_build_object('code', l.code, 'kind', l.kind, 'amount', money_text(l.amount), 'hours', l.hours, 'explanation', l.explanation)
                                order by case l.kind when 'earning' then 0 when 'tax' then 1 when 'deduction' then 2 else 3 end, l.code)) x
      from pay_run_lines l where l.run = r.id group by l.person) y;
  select coalesce(jsonb_agg(distinct jsonb_build_object('publisher', s.publisher, 'document', s.document, 'edition', s.edition, 'checked', s.checked)), '[]') into used
    from payroll_rate_sources s
   where s.status = 'published' and exists (select 1 from pay_run_lines l where l.run = r.id and position(s.id in coalesce(l.explanation, '')) > 0);
  checks := jsonb_build_array(
    case when jsonb_array_length(ex) = 0 then jsonb_build_object('name', 'Exceptions', 'ok', true, 'text', 'None.')
         when (step ->> 'blocking')::int = 0 then jsonb_build_object('name', 'Exceptions', 'ok', null,
                'text', format('%s to review, none blocking.', jsonb_array_length(ex)), 'fix', 'Look over the people listed for review below.')
         else jsonb_build_object('name', 'Exceptions', 'ok', false, 'text', format('%s must be cleared: %s', _n_words((step ->> 'blocking')::int, 'blocking exception', 'blocking exceptions'),
                (select string_agg(distinct e ->> 'message', ' ') from jsonb_array_elements(ex) e where (e ->> 'blocking')::boolean)),
                'fix', 'Whoever drafted it fixes the cause with HR and rebuilds the draft.') end,
    case when (o ->> 'tax_loaded')::boolean and (o ->> 'trs_loaded')::boolean
         then jsonb_build_object('name', 'Tax and TRS rates', 'ok', true, 'text', 'This year''s federal and TRS rates are loaded from their official sources.')
         else jsonb_build_object('name', 'Tax and TRS rates', 'ok', false, 'text', 'This year''s federal or TRS rates are not loaded.', 'fix', 'Load them by migration before paying anyone.') end,
    case when prev.id is null then jsonb_build_object('name', 'Against the last run', 'ok', null, 'text', format('No earlier released run for %s to compare with.', coalesce((select name from pay_groups where id = r.pay_group), r.pay_group)),
                'fix', 'Check the totals against the old system''s register.')
         when abs(r.gross - prev.gross) <= greatest(prev.gross * 0.05, 1) then jsonb_build_object('name', 'Against the last run', 'ok', true,
                'text', format('Gross pay %s, within 5%% of %s on %s.', money_text(r.gross), money_text(prev.gross), to_char(prev.pay_date, 'FMMon FMDD')))
         else jsonb_build_object('name', 'Against the last run', 'ok', null,
                'text', format('Gross pay %s against %s on %s, a change of %s%%.', money_text(r.gross), money_text(prev.gross), to_char(prev.pay_date, 'FMMon FMDD'),
                               round(100 * (r.gross - prev.gross) / nullif(prev.gross, 0))),
                'fix', 'Check the people added, ended or paid differently since then.') end,
    jsonb_build_object('name', 'Separation of duties', 'ok', true, 'text',
      case r.status when 'Draft' then format('%s drafted it. Someone else approves it, and someone else again releases it.', _payroll_name(r.drafted_by))
                    when 'Submitted' then format('%s drafted it; you did not.', _payroll_name(r.drafted_by))
                    when 'Approved' then format('%s drafted it and %s approved it.', _payroll_name(r.drafted_by), coalesce(_payroll_name(r.approved_by), 'someone else'))
                    else format('%s drafted it, %s approved it and %s released it.', _payroll_name(r.drafted_by), coalesce(_payroll_name(r.approved_by), 'someone'), coalesce(_payroll_name(r.released_by), 'someone')) end));
  if r.status = 'Approved' then
    checks := checks || jsonb_build_array(case
      when (o ->> 'demo')::boolean then jsonb_build_object('name', 'Releases', 'ok', true, 'text', 'This is the demo district. Releases run on made-up data only.')
      when (o ->> 'release_enabled')::boolean then jsonb_build_object('name', 'Releases', 'ok', true, 'text', 'Real releases are on for this district.')
      else jsonb_build_object('name', 'Releases', 'ok', false, 'text', 'Real pay runs are not turned on for this district (decision 0003).',
             'fix', 'The chief over Payroll turns them on after the signed cut-over.') end);
  end if;
  return jsonb_build_object('allowed', true,
    'run', jsonb_build_object('id', r.id, 'group', r.pay_group, 'group_name', (select name from pay_groups where id = r.pay_group), 'pay_date', r.pay_date,
                              'kind', r.kind, 'status', r.status, 'gross', money_text(r.gross), 'net', money_text(r.net), 'entry', r.entry,
                              'drafted_by', _payroll_name(r.drafted_by), 'approved_by', _payroll_name(r.approved_by), 'released_by', _payroll_name(r.released_by),
                              'people', jsonb_array_length(people)),
    'next', step,
    'review', jsonb_build_object(
      'facts', jsonb_build_array(jsonb_build_array('Pay run', r.id), jsonb_build_array('Pay group', coalesce((select name from pay_groups where id = r.pay_group), r.pay_group)),
                                 jsonb_build_array('Pay date', to_char(r.pay_date, 'FMMon FMDD, YYYY')), jsonb_build_array('People', jsonb_array_length(people)),
                                 jsonb_build_array('Gross', money_text(r.gross)), jsonb_build_array('Net', money_text(r.net)),
                                 jsonb_build_array('Drafted by', _payroll_name(r.drafted_by))),
      'rec', _review_rec(checks, case r.status when 'Draft' then 'Ready to submit' when 'Submitted' then 'Ready to approve'
                                               when 'Approved' then 'Ready to release on the website' else 'Released' end,
                         'Ready, and mind the notes', 'Pause and confirm'),
      'next', step),
    'can', jsonb_build_object('submit', r.status = 'Draft' and r.drafted_by = me,
                              'rebuild', r.status = 'Draft' and check_authority(me, 'payroll.run.draft', 'payroll') is null,
                              'approve', r.status = 'Submitted' and check_authority(me, 'payroll.run.approve', 'payroll', null, array[r.drafted_by]) is null,
                              'release', r.status = 'Approved' and check_authority(me, 'payroll.run.release', 'payroll', null, _payroll_release_creators(r.id)) is null),
    'exceptions', ex, 'people', people, 'sources', used,
    'paychecks', (select coalesce(jsonb_agg(jsonb_build_object('id', c.id, 'person', _payroll_name(c.person), 'number', c.number, 'net', money_text(c.net), 'status', c.status) order by c.number), '[]')
                    from paychecks c where c.run = r.id));
end $$;

-- ---------------------------------------------------------------- Payroll setup
create or replace function payroll_setup_app() returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  if not payroll_staff() then return jsonb_build_object('allowed', false, 'reason', 'Payroll staff and the chief over Payroll see Payroll setup.'); end if;
  return jsonb_build_object('allowed', true, 'manager', payroll_manager(),
    'people', (select coalesce(jsonb_agg(jsonb_build_object('id', p.person, 'name', coalesce(_payroll_name(p.person), p.employee_id), 'employee_id', p.employee_id,
                                                            'group', p.pay_group, 'pay_type', p.pay_type,
                                                            'pay', case when p.pay_type = 'Hourly' then money_text(p.hourly_rate) || ' an hour'
                                                                        when p.check_amount is not null then money_text(p.check_amount) || ' × ' || p.checks end,
                                                            'trs', p.trs_eligible, 'status', p.status, 'trace', p.trace,
                                                            'deductions', (select coalesce(jsonb_agg(d.code order by d.code), '[]') from person_deductions d where d.person = p.person))
                                         order by coalesce(_payroll_name(p.person), p.employee_id)), '[]')
                 from payroll_people p where p.org_id = current_org()),
    'groups', (select coalesce(jsonb_agg(jsonb_build_object('id', id, 'name', name, 'frequency', frequency, 'pay_type', pay_type) order by name), '[]')
                 from pay_groups where org_id = current_org()),
    'earnings', (select coalesce(jsonb_agg(jsonb_build_object('code', code, 'name', name, 'federal', federal_taxable, 'trs', trs_creditable) order by code), '[]')
                   from earning_codes where org_id = current_org()),
    'deductions', (select coalesce(jsonb_agg(jsonb_build_object('code', code, 'name', name, 'side', side, 'limit', money_text(annual_limit),
                                                                'federal', reduces_federal, 'trs', reduces_trs) order by code), '[]')
                     from deduction_codes where org_id = current_org()));
end $$;

-- One person's Payroll part. Pay itself is HR's; withholding orders are Managers in Payroll only.
create or replace function payroll_person_app(p_person uuid) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare p payroll_people; bank deposit_elections;
begin
  if not payroll_staff() then return jsonb_build_object('allowed', false, 'reason', 'Payroll staff and the chief over Payroll see this.'); end if;
  select * into p from payroll_people where person = p_person and org_id = current_org();
  if not found then return jsonb_build_object('allowed', false, 'reason', 'That person is not paid through Payroll.'); end if;
  select * into bank from deposit_elections where person = p_person order by effective desc limit 1;
  return jsonb_build_object('allowed', true, 'mine', p_person = current_person_id(),
    'person', jsonb_build_object('id', p.person, 'name', coalesce(_payroll_name(p.person), p.employee_id), 'employee_id', p.employee_id,
                                 'group', p.pay_group, 'pay_type', p.pay_type, 'trs', p.trs_eligible, 'status', p.status,
                                 'pay', case when p.pay_type = 'Hourly' then money_text(p.hourly_rate) || ' an hour'
                                             when p.check_amount is not null then money_text(p.check_amount) || ' × ' || p.checks end),
    'deductions', (select coalesce(jsonb_agg(jsonb_build_object('code', d.code, 'amount', money_text(d.amount), 'percent', d.percent, 'starts', d.starts, 'ends', d.ends) order by d.starts), '[]')
                     from person_deductions d where d.person = p_person),
    'deposit', case when bank.person is null then null
                    else jsonb_build_object('bank', bank.bank_name, 'last4', bank.last4, 'effective', bank.effective) end,
    'orders', case when payroll_manager()
                   then (select coalesce(jsonb_agg(jsonb_build_object('kind', w.kind, 'payee', w.payee, 'amount', money_text(w.amount), 'percent', w.percent,
                                                                      'starts', w.starts, 'ends', w.ends) order by w.starts), '[]')
                           from withholding_orders w where w.person = p_person) end,
    'deduction_codes', (select coalesce(jsonb_agg(jsonb_build_object('code', code, 'name', name) order by code), '[]') from deduction_codes where org_id = current_org()));
end $$;

grant execute on function payroll_app(), payroll_run_app(text), payroll_setup_app(), payroll_person_app(uuid) to authenticated;
revoke execute on function payroll_app(), payroll_run_app(text), payroll_setup_app(), payroll_person_app(uuid) from public, anon;

-- ---------------------------------------------------------------- on the to-do list
create or replace function payroll_runs_todo(p_args jsonb) returns table (key text, title text, detail text, due date, link text)
language sql stable security definer set search_path = public as $$
  select initcap(s ->> 'code') || ':' || r.id,
         case s ->> 'code' when 'submit' then 'Submit pay run ' when 'approve' then 'Approve pay run ' else 'Release pay run ' end || r.id,
         concat_ws(' · ', (select name from pay_groups where id = r.pay_group), 'Pay date ' || to_char(r.pay_date, 'FMMon FMDD'),
                   _n_words((select count(distinct person)::int from pay_run_lines where run = r.id), 'person', 'people'),
                   case when (s ->> 'blocking')::int > 0 then _n_words((s ->> 'blocking')::int, 'blocking exception', 'blocking exceptions') end),
         r.pay_date, '#/business_office/pay-runs'
    from pay_runs r, _payroll_run_step(r.id) s
   where r.org_id = current_org() and r.status in ('Draft', 'Submitted', 'Approved') and current_person_id() is not null and payroll_staff()
     and (s ->> 'mine')::boolean
$$;
revoke all on function payroll_runs_todo(jsonb) from public, anon, authenticated;
select _register_provider('todo', 'payroll.runs', 'payroll', 'payroll_runs_todo(jsonb)', 'Pay runs waiting on you');

create or replace function payroll_adjustments_todo(p_args jsonb) returns table (key text, title text, detail text, due date, link text)
language sql stable security definer set search_path = public as $$
  select 'Approve:' || a.id, 'Approve a pay adjustment for ' || coalesce(_payroll_name(a.person), 'an employee'),
         concat_ws(' · ', money_text(a.amount), 'Entered by ' || _payroll_name(a.entered_by)), null::date, '#/business_office/payroll'
    from pay_adjustments a
   where a.org_id = current_org() and a.status = 'Pending' and current_person_id() is not null
     and check_authority(current_person_id(), 'payroll.adjust.approve', 'payroll', abs(a.amount), array[a.entered_by, a.person]) is null
$$;
revoke all on function payroll_adjustments_todo(jsonb) from public, anon, authenticated;
select _register_provider('todo', 'payroll.adjustments', 'payroll', 'payroll_adjustments_todo(jsonb)', 'Pay adjustments waiting for your approval');

-- ---------------------------------------------------------------- the cards behind them
create or replace function payroll_runs_review(p_args jsonb) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare k text := p_args ->> 'key'; v_kind text := split_part(k, ':', 1); v_id text := substr(k, position(':' in k) + 1); x jsonb;
begin
  if v_kind not in ('Submit', 'Approve', 'Release') then return null; end if;
  x := payroll_run_app(v_id);
  if not coalesce((x ->> 'allowed')::boolean, false) then return null; end if;
  if not coalesce((x -> 'can' ->> lower(v_kind))::boolean, false) then return null; end if;
  return (x -> 'review') || jsonb_build_object('rec', (x -> 'review' -> 'rec')
           || jsonb_build_object('recommend', case when (x -> 'review' -> 'rec' ->> 'tone') = 'bad' or v_kind = 'Release' then 'hold' else 'approve' end));
end $$;
revoke all on function payroll_runs_review(jsonb) from public, anon, authenticated;
select _register_provider('review', 'payroll.runs', 'payroll', 'payroll_runs_review(jsonb)', 'Submitting, approving or releasing a pay run');

create or replace function payroll_adjustments_review(p_args jsonb) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare k text := p_args ->> 'key'; a pay_adjustments; me uuid := current_person_id(); reasons jsonb; next_run pay_runs;
begin
  if split_part(k, ':', 1) <> 'Approve' then return null; end if;
  select * into a from pay_adjustments where id::text = split_part(k, ':', 2) and org_id = current_org();
  if not found or a.status <> 'Pending' then return null; end if;
  if check_authority(me, 'payroll.adjust.approve', 'payroll', abs(a.amount), array[a.entered_by, a.person]) is not null then return null; end if;
  select r.* into next_run from pay_runs r join payroll_people p on p.pay_group = r.pay_group
   where p.person = a.person and r.status = 'Draft' and r.org_id = current_org() order by r.pay_date limit 1;
  reasons := jsonb_build_array(
    case when exists (select 1 from payroll_people where person = a.person and status = 'Active')
         then jsonb_build_object('name', 'Paid through Payroll', 'ok', true, 'text', format('%s is active in Payroll.', _payroll_name(a.person)))
         else jsonb_build_object('name', 'Paid through Payroll', 'ok', false, 'text', format('%s is not active in Payroll, so no run would pay it.', coalesce(_payroll_name(a.person), 'This person')),
                'fix', 'Check with HR before approving.') end,
    case when coalesce(trim(a.note), '') <> '' then jsonb_build_object('name', 'Why', 'ok', true, 'text', a.note)
         else jsonb_build_object('name', 'Why', 'ok', null, 'text', 'No reason was given.', 'fix', 'Ask whoever entered it why.') end,
    case when abs(a.amount) < 1000 then jsonb_build_object('name', 'Amount', 'ok', true, 'text', format('%s on the next check.', money_text(a.amount)))
         else jsonb_build_object('name', 'Amount', 'ok', null, 'text', format('%s is a large one-time amount.', money_text(a.amount)),
                'fix', 'Check the paperwork behind it before approving.') end,
    jsonb_build_object('name', 'Separation of duties', 'ok', true, 'text', format('%s entered it; you did not, and it is not your own pay.', _payroll_name(a.entered_by))),
    jsonb_build_object('name', 'When it is paid', 'ok', true, 'text',
      case when next_run.id is not null then format('In the next run drafted for this person. %s (%s) is a draft now; rebuild it to include this.', next_run.id, to_char(next_run.pay_date, 'FMMon FMDD'))
           else 'In the next run drafted for this person.' end));
  return jsonb_build_object(
    'facts', jsonb_build_array(jsonb_build_array('Person', _payroll_name(a.person)), jsonb_build_array('Amount', money_text(a.amount)),
                               jsonb_build_array('Why', coalesce(a.note, '')), jsonb_build_array('Entered by', _payroll_name(a.entered_by))),
    'rec', _review_rec(reasons, 'Approve', 'Approve once you have checked', 'Leave it for now')
           || jsonb_build_object('recommend', case when exists (select 1 from jsonb_array_elements(reasons) x where x ->> 'ok' = 'false') then 'hold' else 'approve' end));
end $$;
revoke all on function payroll_adjustments_review(jsonb) from public, anon, authenticated;
select _register_provider('review', 'payroll.adjustments', 'payroll', 'payroll_adjustments_review(jsonb)', 'Approving a pay adjustment');

-- ---------------------------------------------------------------- Where payroll stands
create or replace function payroll_status_answer(p_args jsonb) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare op text := p_args ->> 'op'; can boolean := _answer_staff() and payroll_staff(); rows jsonb; lead_row jsonb; n int; pend int; say text;
begin
  if op = 'describe' then
    return jsonb_build_object('title', 'Where payroll stands', 'app', 'payroll', 'can', can, 'private', false,
      'say', jsonb_build_array('payroll', 'pay run', 'pay runs', 'next payroll', 'payroll stand', 'payday', 'pay day', 'paychecks', 'pay adjustments'),
      'facts', '[]'::jsonb);
  end if;
  if not can then return null; end if;
  if op = 'choices' then return '[]'::jsonb; elsif op <> 'answer' then return null; end if;
  select coalesce(jsonb_agg(jsonb_build_object('ref', r.id, 'title', format('%s, pay date %s', coalesce(g.name, r.pay_group), to_char(r.pay_date, 'FMMon FMDD')),
                                               'step', s ->> 'step', 'who', s ->> 'who', 'mine', (s ->> 'mine')::boolean,
                                               'tone', case when (s ->> 'blocking')::int > 0 then 'bad' when r.pay_date - current_date <= 3 then 'warn' else 'ok' end,
                                               'status', r.status,
                                               'decide', case when (s ->> 'mine')::boolean then jsonb_build_object('source', 'payroll.runs', 'key', initcap(s ->> 'code') || ':' || r.id,
                                                   'title', initcap(s ->> 'code') || ' pay run ' || r.id, 'detail', coalesce(g.name, r.pay_group)) end)
                            order by (s ->> 'mine')::boolean desc, r.pay_date), '[]'), count(*)
    into rows, n
    from pay_runs r left join pay_groups g on g.id = r.pay_group, _payroll_run_step(r.id) s
   where r.org_id = current_org() and r.status in ('Draft', 'Submitted', 'Approved');
  pend := (select count(*) from pay_adjustments where org_id = current_org() and status = 'Pending');
  lead_row := rows -> 0;
  say := case when n = 0 then 'No pay run is open.'
              when (lead_row ->> 'mine')::boolean then format('The next step is yours: %s. %s', lead_row ->> 'title', lead_row ->> 'step')
              else format('%s: %s Waiting on %s.', lead_row ->> 'title', lead_row ->> 'step', lead_row ->> 'who') end
         || case when n = 2 then ' 1 more pay run is open.' when n > 2 then format(' %s more pay runs are open.', n - 1) else '' end
         || case when pend = 1 then ' 1 pay adjustment waits for approval.' when pend > 1 then format(' %s pay adjustments wait for approval.', pend) else '' end;
  return jsonb_build_object('facts', '{}'::jsonb, 'missing', '[]'::jsonb, 'private', false, 'count', n,
    'rows', (select coalesce(jsonb_agg(jsonb_build_object('label', x ->> 'title', 'value', x ->> 'status', 'detail', x ->> 'step', 'tone', x ->> 'tone')), '[]')
               from jsonb_array_elements(rows) x),
    'steps', rows, 'link', '#/business_office/pay-runs', 'say', say);
end $$;
revoke all on function payroll_status_answer(jsonb) from public, anon, authenticated;
select _register_provider('answer', 'payroll.status', 'payroll', 'payroll_status_answer(jsonb)', 'Where payroll stands');

-- ---------------------------------------------------------------- the phone's own list of screens
-- Every website screen the phone has natively, by the website's own stack and menu name (stacks/manifest.js), and
-- who sees it there. The phone's Areas list is my_app_areas(): the screens the signed-in person may open. Each stack
-- registers its own screens as it comes to the phone; app/tests/parity.test.mjs checks every website screen is here
-- or on the short list of steps kept on the website.
create table if not exists app_screens (
  stack   text not null,
  screen  text not null,
  area    text not null,
  title   text not null,
  symbol  text not null default 'square.grid.2x2',
  may     regprocedure,
  sort    int not null default 100,
  primary key (stack, screen)
);
alter table app_screens enable row level security;
create policy app_screens_read on app_screens for select to authenticated using (true);
revoke insert, update, delete on app_screens from authenticated;
grant select on app_screens to authenticated, k12_app;

create or replace function _register_app_screen(p_stack text, p_screen text, p_area text, p_title text, p_symbol text,
                                                p_may text, p_sort int default 100) returns void
-- Not SECURITY DEFINER, like _register_provider: only a migration registers a screen, as the table's owner.
language sql set search_path = public as $$
  insert into app_screens (stack, screen, area, title, symbol, may, sort)
  values (p_stack, p_screen, p_area, p_title, p_symbol, p_may::regprocedure, p_sort)
  on conflict (stack, screen) do update set area = excluded.area, title = excluded.title, symbol = excluded.symbol,
                                            may = excluded.may, sort = excluded.sort
$$;
revoke all on function _register_app_screen(text, text, text, text, text, text, int) from public, anon, authenticated;

create or replace function my_app_areas() returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare s app_screens; ok boolean; out jsonb := '[]';
begin
  if current_person_id() is null then return '[]'; end if;
  for s in select * from app_screens order by area, sort, title loop
    ok := true;
    if s.may is not null then
      begin execute format('select coalesce(%s, false)', s.may::text) into ok;
      exception when others then ok := false; end;
    end if;
    if ok then out := out || jsonb_build_array(jsonb_build_object('stack', s.stack, 'screen', s.screen, 'area', s.area,
                                                                  'title', s.title, 'symbol', s.symbol)); end if;
  end loop;
  return (select coalesce(jsonb_agg(jsonb_build_object('area', a, 'screens', x) order by a), '[]')
            from (select e ->> 'area' a, jsonb_agg(e - 'area') x from jsonb_array_elements(out) e group by e ->> 'area') g);
end $$;
grant execute on function my_app_areas() to authenticated;
revoke execute on function my_app_areas() from public, anon;

select _register_app_screen('business_office', 'Payroll', 'Payroll', 'Payroll', 'dollarsign.circle', 'payroll_staff()', 10);
select _register_app_screen('business_office', 'Pay runs', 'Payroll', 'Pay runs', 'list.bullet.rectangle', 'payroll_staff()', 20);
select _register_app_screen('business_office', 'Payroll setup', 'Payroll', 'Payroll setup', 'person.2.badge.gearshape', 'payroll_staff()', 30);

select _hand_functions_to_app();
