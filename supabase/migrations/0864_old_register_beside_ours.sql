-- 0864: the old system's register beside our run, on screen, then the chief's switch for real pay.
-- compare_pay_run, sign_payroll_cutover and set_payroll_release were built in 0149 and no screen could reach them. This adds what the screen
-- reads, and puts two things right in the comparison:
--   * A register holds everyone paid that day. A run holds one pay group. With two groups the comparison could never come out even, so it now takes
--     every run of that pay date together.
--   * A run that pays no one, beside a register with nothing in it, had no differences and could be signed. It can't now.
-- The gates stay as they were: no difference left, the chief over Payroll signs, then the chief turns real releases on (owner decision 0003).
create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> 1 then raise exception '0864: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

create function _register_differences(p_run text) returns table (employee_id text, code text, ours numeric, theirs numeric) language sql stable security definer set search_path = public as $$
  with r as (select * from pay_runs where id = p_run),
  o as (select pp.employee_id, l.code, sum(l.amount) amt from pay_run_lines l join pay_runs x on x.id = l.run join payroll_people pp on pp.person = l.person, r
         where x.id = r.id or (r.kind = 'regular' and x.kind = 'regular' and x.pay_date = r.pay_date) group by 1, 2),
  t as (select g.employee_id, g.code, sum(g.amount) amt from payroll_register_lines g where g.pay_date = (select pay_date from r) group by 1, 2)
  select coalesce(o.employee_id, t.employee_id), coalesce(o.code, t.code), o.amt, t.amt from o full join t on t.employee_id = o.employee_id and t.code = o.code where coalesce(o.amt, 0) <> coalesce(t.amt, 0)
$$;
create or replace function compare_pay_run(p_run text) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('allowed', payroll_staff(), 'run', p_run,
    'differences', coalesce((select jsonb_agg(jsonb_build_object('employee_id', d.employee_id, 'code', d.code, 'ours', d.ours, 'theirs', d.theirs, 'difference', coalesce(d.ours, 0) - coalesce(d.theirs, 0)) order by d.employee_id, d.code) from _register_differences(p_run) d), '[]'))
  where payroll_staff()
$$;

-- The screen: which runs have an old register to stand beside, each person who differs and on which lines, and where the switch stands
create function register_compare(p_run text default null, p_q text default null, p_offset int default 0) returns jsonb
language plpgsql stable security definer set search_path = public set jit to off as $$
declare r pay_runs; me uuid := current_person_id(); real_ boolean := (select kind = 'district' from organizations where id = current_org()); chief boolean; c payroll_cutover; out_ jsonb;
begin
  if not payroll_staff() then return jsonb_build_object('allowed', false, 'reason', 'Payroll staff and the chief over Payroll see this.'); end if;
  chief := chief_over(me, 'payroll');
  if nullif(p_run, '') is not null then select * into r from pay_runs where id = p_run;
  else select * into r from pay_runs x where exists (select 1 from payroll_register_lines l where l.pay_date = x.pay_date) order by x.pay_date desc, x.id desc limit 1; end if;
  select * into c from payroll_cutover limit 1;
  with d as materialized (select * from _register_differences(r.id)),
       g as (select d.employee_id, max(p.full_name) as name, sum(abs(coalesce(d.ours, 0) - coalesce(d.theirs, 0))) as off_by, bool_and(d.theirs is null) as only_ours, bool_and(d.ours is null) as only_theirs,
               jsonb_agg(jsonb_build_object('code', d.code, 'name', coalesce(e.name, k.name, _order_name(d.code), case d.code when 'FIT' then 'Federal income tax' when 'MED' then 'Medicare' when 'SS' then 'Social Security' when 'TRS' then 'TRS member contribution' when 'TRS_CARE' then 'TRS-Care member contribution'
                   when 'MED_ER' then 'Medicare, district share' when 'SS_ER' then 'Social Security, district share' when 'TRS_ER' then 'TRS, district share' when 'TRS_CARE_ER' then 'TRS-Care, district share' end, d.code), 'ours', d.ours, 'theirs', d.theirs, 'difference', coalesce(d.ours, 0) - coalesce(d.theirs, 0)) order by d.code) as lines
             from d left join payroll_people w on w.employee_id = d.employee_id left join people p on p.id = w.person left join earning_codes e on e.code = d.code left join deduction_codes k on k.code = d.code group by d.employee_id),
       f as (select * from g where nullif(trim(p_q), '') is null or name ilike '%' || trim(p_q) || '%' or employee_id = trim(p_q))
  select jsonb_build_object('allowed', true, 'run', case when r.id is not null then jsonb_build_object('id', r.id, 'pay_date', r.pay_date, 'group', r.pay_group, 'status', r.status) end,
    'together', (select coalesce(jsonb_agg(x.id order by x.id), '[]') from pay_runs x where x.pay_date = r.pay_date and x.kind = 'regular'),
    'runs', (select coalesce(jsonb_agg(jsonb_build_object('id', x.id, 'pay_date', x.pay_date, 'group', x.pay_group) order by x.pay_date desc, x.id desc), '[]') from (select * from pay_runs x where exists (select 1 from payroll_register_lines l where l.pay_date = x.pay_date) order by pay_date desc, id desc limit 24) x),
    'loaded', (select jsonb_build_object('lines', count(*), 'people', count(distinct l.employee_id), 'at', max(l.loaded_at), 'by', max(_payroll_name(l.loaded_by)),
         'twice', (select count(*) from (select 1 from payroll_register_lines y where y.pay_date = r.pay_date group by y.employee_id, y.code, y.amount having count(distinct y.loaded_at) > 1) z)) from payroll_register_lines l where l.pay_date = r.pay_date),
    'paid_here', (select count(distinct l.person) from pay_run_lines l join pay_runs x on x.id = l.run where x.id = r.id or (x.kind = 'regular' and x.pay_date = r.pay_date)),
    'differ', (select count(*) from g), 'lines_differ', (select count(*) from d), 'total', (select count(*) from f),
    'rows', (select coalesce(jsonb_agg(to_jsonb(z)), '[]') from (select * from f order by off_by desc, name, employee_id limit 50 offset greatest(coalesce(p_offset, 0), 0)) z),
    'signed', case when c.signed_at is not null then jsonb_build_object('run', c.compared_run, 'at', c.signed_at, 'by', _payroll_name(c.signed_by)) end,
    'chief', chief, 'real', real_, 'enabled', coalesce((_setting('payroll_release_enabled') #>> '{}')::boolean, false),
    'why_not', case when not real_ then 'This is a practice district. Its pay runs already use made-up money, so there is nothing to turn on.' when c.signed_at is null then 'Real pay stays off until the chief over Payroll has signed a run that matches the old system with no difference.'
                    when not chief then 'The chief over Payroll turns real pay on.' end,
    -- what the chief should know before the switch, because it changes people's checks
    'cautions', case when real_ then (select coalesce(jsonb_agg(w), '[]') from (values (case when _payroll_area_stop('w4') is not null then 'W-4s are still off here, so everyone is withheld as Single with no other entries.' end),
        (case when _payroll_area_stop('orders') is not null and exists (select 1 from withholding_orders where ended_at is null) then 'Withholding orders are still off here, so no order on file is taken from pay.' end),
        (case when _numbers_mode() = 'off' then 'Bank files are still off here, so everyone is paid by numbered check.' end)) v(w) where w is not null) else '[]'::jsonb end) into out_;
  return out_;
end $$;

do $do$ begin
  perform pg_temp.swap('sign_payroll_cutover(text)', $x$  if d > 0 then return refuse('payroll.cutover.sign', format('The parallel run still has %s difference(s). Explain or fix each one first.', d), p_run); end if;$x$,
    $x$  if d > 0 then return refuse('payroll.cutover.sign', format('%s %s still different from the old system. Fix the cause, build the run again and compare again.', d, case when d = 1 then 'line is' else 'lines are' end), p_run); end if;
  if not exists (select 1 from pay_run_lines where run = p_run) then return refuse('payroll.cutover.sign', 'That run pays no one, so it proves nothing. Choose a run with people in it.', p_run); end if;$x$);
  perform pg_temp.swap('set_payroll_release(boolean)', $x$'The chief over Payroll turns real releases on or off (decision 0003).'$x$, $x$'The chief over Payroll turns real pay on or off.'$x$);
  perform pg_temp.swap('set_payroll_release(boolean)', $x$'Sign the payroll cut-over first: a parallel run with no differences.'$x$, $x$'Real pay stays off until the chief over Payroll has signed a run that matches the old system with no difference.'$x$);
  perform pg_temp.swap('release_pay_run(text)', $x$'Real pay runs are not turned on for this district (decision 0003, G1). It needs the signed payroll cut-over, then the chief over Payroll turns it on.'$x$,
    $x$'Real pay is not turned on for this district. The chief over Payroll signs a run that matches the old system, then turns it on (Payroll, Compare with the old system).'$x$);
  perform pg_temp.swap('payroll_run_app(text,text)', $x$'Real pay runs are not turned on for this district (decision 0003).',$x$, $x$'Real pay is not turned on for this district.',$x$);
  perform pg_temp.swap('payroll_run_app(text,text)', $x$'The chief over Payroll turns them on after the signed cut-over.'$x$, $x$'The chief over Payroll turns it on after signing a run that matches the old system.'$x$);
  -- the files were built in 0607, 0608 and 0615, so this no longer says there are none
  perform pg_temp.swap('payroll_period_totals(date,date)', $x$'Totals worksheet only. UNVERIFIED — LEGAL REVIEW REQUIRED: the TRS, federal and state report layouts have not been loaded, so no file is produced.'$x$,
    $x$'Totals to check figures against. This is not a filing. The files for the bank, TRS, the IRS and the state are on Bank and tax files.'$x$);
end $do$;
update settings set basis = 'Owner decision: pay runs move real money only after the entity owns the project, a second reviewer is named and the district has signed a run that matches its old system.' where key = 'payroll_release_enabled';
update subscriptions set purpose = 'Payroll: an employee''s own W-4, kept as written' where stack = 'payroll' and pattern = 'employee.withholding.submitted';

-- The to-do card, the import sheets and one message, in the same words
do $do$ begin
  perform pg_temp.swap('signoff_todo(jsonb)', $x$'Sign: payroll cut-over on parallel run ' || v_run$x$, $x$'Sign: payroll here matches the old system, run ' || v_run$x$);
  perform pg_temp.swap('signoff_review(jsonb)', $x$paper := 'The payroll cut-over'; who := 'The chief over Payroll signs the cut-over.';$x$, $x$paper := 'Payroll matches the old system'; who := 'The chief over Payroll signs it.';$x$);
  perform pg_temp.swap('_import_row(text,jsonb)', $x$(tax and TRS meaning: Pause and confirm)$x$, $x$(say what it does to taxes and TRS on Payroll setup)$x$);
end $do$;
update import_kinds set description = 'The district''s own deductions (insurance, annuities, dues). After loading, Payroll says on Payroll setup what each one does to taxes and TRS. A run that uses a code with no answer stops until then.' where kind = 'deduction_codes';
update import_kinds set description = 'The old system''s register for one pay date, in K12 Stack''s own layout: one row per employee and code. Payroll then sees each person and line that differs, on Payroll, Compare with the old system. No other system''s layout is built without a real sample.' where kind = 'payroll_register';

revoke all on function _register_differences(text), register_compare(text, text, int) from public, anon, authenticated;
grant execute on function register_compare(text, text, int) to authenticated;
select _hand_functions_to_app();
