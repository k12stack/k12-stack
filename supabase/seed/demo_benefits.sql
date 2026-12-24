-- Demo district: the state wage report, raise options, benefits sign-up and the 1095-C (0615 to 0618).
-- Every plan, price, name and number is made up. Synthetic only; never run in a real district.
-- Run after demo_hr_group.sql and demo_office_files.sql.
--   * The state's employer account that starts with 99, which it does not give out.
--   * Raises: three ways to raise pay for next year, one of them sent to Finance.
--   * Benefits: last year, this year, and next year's sign-up open now. Most people have something; a few choices wait for a second person,
--     one with a new baby and no paper seen yet; the Demo Teacher has two choices left to make.
--   * Payroll: one person whose last check went out at the old amount, and one with no pay group.
-- Safe to run again: it stops when it has already run.
create or replace function pg_temp.bn_act(p_persona text) returns void language sql as $$ update demo_sessions set persona = p_persona where auth_user_id = 'd0000000-0000-0000-0000-0000000000fb' $$;
create or replace function pg_temp.bn_ok(j jsonb, what text) returns jsonb language plpgsql as $$
begin
  if j is null or (j ->> 'allowed') = 'false' then raise exception 'Demo seed step refused: % (%)', what, coalesce(j ->> 'reason', 'no result'); end if;
  return j;
end $$;
do $seed$
declare
  t uuid := 'a0000000-0000-0000-0000-000000000001'; uid constant uuid := 'd0000000-0000-0000-0000-0000000000fb'; teacher uuid := 'd0000000-0000-0000-0000-000000000012'; hrdir uuid := 'd0000000-0000-0000-0000-00000000000f';
  jordan uuid := 'd1000000-0000-0000-0000-000000000004'; lena uuid := 'd1000000-0000-0000-0000-000000000005'; grace uuid := 'd1000000-0000-0000-0000-000000000007'; priya uuid := 'd1000000-0000-0000-0000-000000000009'; dana uuid := 'd2000000-0000-0000-0000-000000000002'; omar uuid := 'd1000000-0000-0000-0000-000000000008';
  today date; m0 date; s date[]; y uuid[] := '{}'; k int; id_ uuid; r jsonb; nxt text; x record; i int := 0; pid uuid; o uuid; paid date;
  words text := 'I choose these benefits and agree that my part of the cost comes out of my pay each check. What I said about my family is true. (Demo wording only; a district''s counsel writes its own.)';
begin
  perform set_config('k12.org', t::text, true);
  if (select kind from organizations where id = t) is distinct from 'demo' or not exists (select 1 from pg_tables where tablename = 'benefit_years') then return; end if;
  if exists (select 1 from benefit_years where org_id = t) then raise notice 'Benefits demo already loaded; skipping.'; return; end if;
  if not exists (select 1 from pay_plans where org_id = t and status = 'Approved') then raise notice 'Load demo_hr_group.sql first; skipping benefits.'; return; end if;
  today := _gov_today(); m0 := date_trunc('month', today)::date;
  insert into auth.users (id, is_anonymous) values (uid, true) on conflict do nothing;
  perform set_config('request.jwt.claims', json_build_object('sub', uid, 'role', 'authenticated', 'is_anonymous', true)::text, true);
  insert into demo_sessions (auth_user_id, persona, org_id) values (uid, 'hr_specialist', t) on conflict (auth_user_id) do update set persona = excluded.persona, org_id = excluded.org_id;

  insert into wage_filing (org_id, account, pays, rate, layout, county) values (t, '990000001', 'Reimburses the state', 0, 'QuickFile', '079') on conflict do nothing;

  -- ---------- Raises ----------
  select (max(right(school_year, 4)::int)) || '-' || (max(right(school_year, 4)::int) + 1) into nxt from pay_plans where org_id = t and status = 'Approved';
  perform pg_temp.bn_ok(save_raise_option(null, 'Steps only', nxt, 0, 0, 0, 0, true, 11), 'steps only');
  o := (pg_temp.bn_ok(save_raise_option(null, '3 percent', nxt, 3, 0, 0, 0, true, 11), '3 percent') ->> 'id')::uuid;
  perform pg_temp.bn_ok(save_raise_option(null, '$1,500 each', nxt, 0, 1500, 0, 0.75, true, 11), 'a flat raise');
  perform pg_temp.bn_act('hr_director');
  perform pg_temp.bn_ok(share_raise_option(o), 'a raise to Finance');

  -- ---------- Three plan years: last year, this year, and next year with sign-up open ----------
  insert into deduction_codes (org_id, code, name, side, reduces_federal) values (t, 'HEALTH', 'Health plan', 'employee', true), (t, 'HEALTH_D', 'Health plan, the district''s part', 'employer', null), (t, 'VISION', 'Vision plan', 'employee', true), (t, 'HSA', 'Health savings account', 'employee', true) on conflict do nothing;
  s := array[(m0 - interval '22 months')::date, (m0 - interval '10 months')::date, (m0 + interval '2 months')::date, (m0 + interval '14 months')::date];
  for k in 1 .. 3 loop
    perform pg_temp.bn_act('hr_specialist');
    id_ := (pg_temp.bn_ok(save_benefit_year(null, to_char(s[k], 'FMMonth YYYY') || ' to ' || to_char(s[k + 1] - 1, 'FMMonth YYYY'), s[k], s[k + 1] - 1, case k when 3 then today - 6 else s[k] - 45 end, case k when 3 then today + 15 else s[k] - 20 end, 31, 'The day they start', 'The end of that month', 'Keep what they have', words), 'a plan year') ->> 'id')::uuid;
    y := y || id_;
    if k = 1 then
      perform pg_temp.bn_ok(save_benefit_plan(null, id_, '{"kind":"Medical","name":"Demo Health High Deductible","carrier":"Practice Health (made up)","about":"You pay the first $3,400 yourself, then 30 percent. The lowest price, and it works with a savings account.","code":"HEALTH","district_code":"HEALTH_D","minimum_value":true,"self_insured":false,"prices":{"Employee only":{"total":470,"employee":95},"Employee and spouse":{"total":1180,"employee":755},"Employee and children":{"total":800,"employee":375},"Employee and family":{"total":1510,"employee":1085}}}'), 'a plan');
      perform pg_temp.bn_ok(save_benefit_plan(null, id_, '{"kind":"Medical","name":"Demo Health Copay","carrier":"Practice Health (made up)","about":"$30 for a doctor visit from the first day. A higher price each month.","code":"HEALTH","district_code":"HEALTH_D","minimum_value":true,"self_insured":false,"prices":{"Employee only":{"total":565,"employee":190},"Employee and spouse":{"total":1420,"employee":995},"Employee and children":{"total":960,"employee":535},"Employee and family":{"total":1815,"employee":1390}}}'), 'a plan');
      perform pg_temp.bn_ok(save_benefit_plan(null, id_, '{"kind":"Dental","name":"Demo Dental","carrier":"Practice Dental (made up)","about":"Two cleanings a year at no cost.","code":"DENTAL","offered_to":"Everyone","prices":{"Employee only":{"employee":24.5},"Employee and family":{"employee":71}}}'), 'a plan');
      perform pg_temp.bn_ok(save_benefit_plan(null, id_, '{"kind":"Vision","name":"Demo Vision","carrier":"Practice Vision (made up)","about":"An exam each year and $150 toward glasses.","code":"VISION","offered_to":"Everyone","prices":{"Employee only":{"employee":7.4},"Employee and family":{"employee":19.6}}}'), 'a plan');
      perform pg_temp.bn_ok(save_benefit_plan(null, id_, '{"kind":"Health savings","name":"Demo Savings Account","carrier":"Demo Practice Bank","about":"Money you set aside before tax for care. It stays yours. Only with the high deductible plan.","code":"HSA","most_yearly":4400}'), 'a plan');
    elsif k = 3 then
      select id into pid from benefit_plans where year = id_ and name = 'Demo Health High Deductible';
      perform pg_temp.bn_ok(save_benefit_plan(pid, null, '{"kind":"Medical","name":"Demo Health High Deductible","carrier":"Practice Health (made up)","about":"You pay the first $3,500 yourself, then 30 percent. The lowest price, and it works with a savings account.","code":"HEALTH","district_code":"HEALTH_D","minimum_value":true,"self_insured":false,"prices":{"Employee only":{"total":495,"employee":105},"Employee and spouse":{"total":1240,"employee":800},"Employee and children":{"total":840,"employee":400},"Employee and family":{"total":1585,"employee":1145}}}'), 'next year''s price');
    end if;
    perform pg_temp.bn_act('hr_chief');
    perform pg_temp.bn_ok(open_benefit_year(id_), 'opening a year');
  end loop;

  -- ---------- What people have ----------
  insert into benefit_family (org_id, person, name, relation, born, seen, checked_by, checked_at) values
    (t, teacher, 'Robin Teacher (synthetic)', 'Child', today - 2900, 'Birth certificate', hrdir, now()), (t, jordan, 'Asha Patel (synthetic)', 'Spouse', today - 12400, 'Marriage certificate', hrdir, now()), (t, jordan, 'Kiran Patel (synthetic)', 'Child', today - 1500, 'Birth certificate', hrdir, now()),
    (t, grace, 'Min Kim (synthetic)', 'Child', today - 3900, 'Birth certificate', hrdir, now()), (t, lena, 'Mateo Ortiz (synthetic)', 'Spouse', today - 13100, 'Marriage certificate', hrdir, now());
  for x in select h.person, h.hire_date, row_number() over (order by h.hire_date, h.person)::int as n from hr_employees h where h.org_id = t and h.status <> 'Terminated' and h.employment_type = 'Full time' and h.hire_date <= today loop
    continue when x.n % 9 = 4 and x.person not in (teacher, jordan, grace, lena, priya, omar);   -- a few turned everything down
    for k in 1 .. 2 loop
      continue when x.hire_date > s[k + 1] - 40;
      insert into benefit_choices (org_id, person, year, why, starts, status, signed_name, sent_at, decided_by, decided_at) values (t, x.person, y[k], case when x.hire_date > s[k] then 'New hire' else 'Sign-up' end, greatest(s[k], x.hire_date), 'Accepted', 'On paper (demo)', now() - make_interval(months => 12 * (3 - k)), hrdir, now() - make_interval(months => 12 * (3 - k)) + interval '1 day') returning id into id_;
      perform _benefit_pick(id_, 'Medical', (select p.id::text from benefit_plans p where p.year = y[k] and p.name = case when x.n % 3 = 0 then 'Demo Health Copay' else 'Demo Health High Deductible' end), case when x.person in (jordan) then 'Employee and family' when x.person in (teacher, grace) then 'Employee and children' when x.person = lena then 'Employee and spouse' else 'Employee only' end, null, null);
      perform _benefit_pick(id_, 'Dental', case when x.n % 4 = 1 then 'none' else (select p.id::text from benefit_plans p where p.year = y[k] and p.kind = 'Dental') end, 'Employee only', null, null);
      perform _benefit_pick(id_, 'Vision', case when x.n % 2 = 1 then 'none' else (select p.id::text from benefit_plans p where p.year = y[k] and p.kind = 'Vision') end, 'Employee only', null, null);
      perform _benefit_pick(id_, 'Health savings', case when x.n % 3 = 1 then (select p.id::text from benefit_plans p where p.year = y[k] and p.kind = 'Health savings') else 'none' end, null, null, 1200);
    end loop;
  end loop;
  -- Their deductions, from the first check that is not paid yet, so no check already made looks wrong
  select coalesce(max(pay_date), today) into paid from pay_runs where org_id = t and status = 'Released';
  delete from person_deductions where org_id = t and code = 'DENTAL';
  insert into person_deductions (org_id, person, code, amount, starts, ends)
    select t, c.person, q.code, round(sum(q.m) * 12 / case g.frequency when 'monthly' then 12 when 'semimonthly' then 24 when 'biweekly' then 26 else 52 end, 2), paid + 1, s[3] - 1 from benefit_choices c join benefit_choice_lines l on l.choice = c.id join benefit_plans p on p.id = l.plan cross join lateral (values (p.code, l.employee), (p.district_code, l.district)) q(code, m)
      join payroll_people w on w.person = c.person and w.org_id = t join pay_groups g on g.id = w.pay_group and g.org_id = t where c.org_id = t and c.year = y[2] and q.code is not null and q.m > 0 and c.person not in (omar) group by c.person, q.code, g.frequency;

  -- ---------- Sign-up for next year ----------
  for x in select c.person, c.id as had, row_number() over (order by c.person)::int as n from benefit_choices c where c.org_id = t and c.year = y[2] and c.person not in (teacher, jordan, hrdir) loop
    continue when x.n % 4 = 0;   -- some have not answered
    insert into benefit_choices (org_id, person, year, why, starts, status, signed_name, signed_words, sent_at) values (t, x.person, y[3], 'Sign-up', s[3], 'Sent', 'Signed (demo)', words, now() - make_interval(hours => 7 * x.n)) returning id into id_;
    perform _benefit_carry(x.had, id_);
    insert into benefit_choice_lines (choice, kind) select id_, k2 from unnest(array['Medical', 'Dental', 'Vision', 'Health savings']) k2 on conflict (choice, kind) do nothing;
    if x.n % 3 = 0 then update benefit_choices set status = 'Accepted', decided_by = hrdir, decided_at = now() where id = id_; end if;
  end loop;
  -- A new baby this week: a life event for this year, with the paper still to see
  perform pg_temp.bn_act('hr_specialist');
  insert into benefit_family (org_id, person, name, relation, born) values (t, grace, 'Jae Kim (synthetic)', 'Child', today - 6);
  insert into benefit_choices (org_id, person, year, why, event, event_on, starts, status, signed_name, signed_words, sent_at) values (t, grace, y[2], 'Life event', 'Birth or adoption', today - 6, today - 6, 'Sent', 'Grace Kim', words, now() - interval '3 hours') returning id into id_;
  perform _benefit_carry(_benefits_on(grace, today - 6), id_);
  perform _benefit_pick(id_, 'Medical', (select p.id::text from benefit_plans p where p.year = y[2] and p.name = 'Demo Health High Deductible'), 'Employee and children', null, null);
  -- Omar added vision two weeks back, and a check has gone out since at the old amount; Dana has no pay group
  insert into benefit_choices (org_id, person, year, why, event, event_on, starts, status, signed_name, signed_words, sent_at) values (t, omar, y[2], 'Life event', 'My family lost other coverage', paid - 9, paid - 1, 'Sent', 'Omar Haddad', words, now() - interval '4 days') returning id into id_;
  perform _benefit_carry(_benefits_on(omar, paid - 1), id_);
  perform _benefit_pick(id_, 'Vision', (select p.id::text from benefit_plans p where p.year = y[2] and p.kind = 'Vision'), 'Employee only', null, null);
  perform pg_temp.bn_act('hr_director');
  perform pg_temp.bn_ok(check_benefits(id_, true, paid - 1, 'Letter from the old plan'), 'a life event');
  insert into benefit_choices (org_id, person, year, why, event, event_on, starts, status, signed_name, signed_words, sent_at) values (t, dana, y[2], 'Life event', 'My hours changed', today - 20, m0, 'Sent', 'Dana Whitfield', words, now() - interval '5 days') returning id into id_;
  perform _benefit_pick(id_, 'Medical', (select p.id::text from benefit_plans p where p.year = y[2] and p.name = 'Demo Health High Deductible'), 'Employee only', null, null);
  perform pg_temp.bn_ok(check_benefits(id_, true, m0, 'Hours letter'), 'a life event');

  -- ---------- The Demo Teacher, partway through ----------
  perform pg_temp.bn_act('campus_teacher');
  perform pg_temp.bn_ok(choose_my_benefit(y[3], 'Medical', (select p.id::text from benefit_plans p where p.year = y[3] and p.name = 'Demo Health High Deductible'), 'Employee and children'), 'a medical plan');
  delete from benefit_choice_lines l using benefit_choices c where c.id = l.choice and c.person = teacher and c.year = y[3] and l.kind in ('Dental', 'Vision');

  -- ---------- The 1095-C ----------
  perform pg_temp.bn_act('hr_director');
  perform pg_temp.bn_ok(save_health_form_year(extract(year from today - 120)::int, 'Rate of pay'), 'a safe harbor');

  delete from demo_sessions where auth_user_id = uid;
  delete from auth.users where id = uid;
  perform set_config('request.jwt.claims', '', true);
end $seed$;
