-- Demo district: hiring at volume, contract season, pay plans, service records and job descriptions (0570 to 0575).
-- Every name, amount and year is made up. Synthetic only; never run in a real district.
-- Run after demo.sql, demo_hiring.sql, demo_campus.sql and demo_leaving.sql.
--   * Service records: years at made-up districts, checked by a second person; one year nobody has checked, one a person
--     has to decide, a request to a former district that is a month old, and one TRS retiree.
--   * Pay plans: this year's teacher steps, adopted; next year's as a draft with a raise to try; hourly ranges.
--   * Contracts: next year's season, open. Riverbend's went to the Board and out for signatures; the rest are partway.
--   * Job descriptions: a rewritten one waits for approval, and employees sign the one for their job.
--   * Hiring: two requests for positions, forty applicants for one job, and an offer above the posted pay.
-- It turns on three choices that are off in a new district, so the demo shows them: contracts signed here, job
-- descriptions signed, and the business office's check. Safe to run again: it stops when it has already run.
create or replace function pg_temp.hg_act(p_persona text) returns void language sql as $$
  update demo_sessions set persona = p_persona where auth_user_id = 'd0000000-0000-0000-0000-0000000000fc' $$;
create or replace function pg_temp.hg_ok(j jsonb, what text) returns jsonb language plpgsql as $$
begin
  if j is null or (j ->> 'allowed') = 'false' then raise exception 'Demo seed step refused: % (%)', what, coalesce(j ->> 'reason', 'no result'); end if;
  return j;
end $$;
do $seed$
declare
  t uuid := 'a0000000-0000-0000-0000-000000000001'; uid constant uuid := 'd0000000-0000-0000-0000-0000000000fc';
  jordan uuid := 'd1000000-0000-0000-0000-000000000004'; lena uuid := 'd1000000-0000-0000-0000-000000000005'; sam uuid := 'd1000000-0000-0000-0000-000000000006';
  grace uuid := 'd1000000-0000-0000-0000-000000000007'; priya uuid := 'd1000000-0000-0000-0000-000000000009'; rosa uuid := 'd1000000-0000-0000-0000-000000000015';
  teacher uuid := 'd0000000-0000-0000-0000-000000000012'; dana uuid := 'd2000000-0000-0000-0000-000000000002'; hrdir uuid := 'd0000000-0000-0000-0000-00000000000f';
  y0 int; yr text; nxt text; today date; pl uuid; pl2 uuid; op uuid; se uuid; jd uuid; j uuid; i int; x record; first text[]; last text[]; job jsonb;
begin
  perform set_config('k12.org', t::text, true);
  if not exists (select 1 from pg_tables where tablename = 'contract_seasons') then return; end if;
  if exists (select 1 from pay_plans where org_id = t) then raise notice 'Pay plans demo already loaded; skipping.'; return; end if;
  if not exists (select 1 from demo_personas where key = 'campus_principal') or not exists (select 1 from job_postings where org_id = t) then raise notice 'Load demo_campus.sql and demo_hiring.sql first; skipping contracts and pay plans.'; return; end if;
  today := _gov_today(); y0 := extract(year from today)::int - case when extract(month from today) < 7 then 1 else 0 end;
  yr := y0 || '-' || (y0 + 1); nxt := (y0 + 1) || '-' || (y0 + 2);
  update settings set value = 'true' where org_id = t and key in ('hr_contracts_signed_here', 'hr_job_description_signed', 'hr_budget_check');
  insert into auth.users (id, is_anonymous) values (uid, true) on conflict do nothing;
  perform set_config('request.jwt.claims', json_build_object('sub', uid, 'role', 'authenticated', 'is_anonymous', true)::text, true);
  insert into demo_sessions (auth_user_id, persona, org_id) values (uid, 'hr_specialist', t) on conflict (auth_user_id) do update set persona = excluded.persona, org_id = excluded.org_id;

  -- ---------- Service records ----------
  for x in select * from (values
      (jordan, 6, 5, 'Pine Hollow ISD (synthetic)', 'Teacher, Grade 3', 187, 100), (sam, 5, 3, 'Pine Hollow ISD (synthetic)', 'Teacher, Special Education', 187, 100),
      (grace, 9, 5, 'Cypress Bend ISD (synthetic)', 'Teacher, Math 6', 187, 100), (priya, 12, 6, 'Cypress Bend ISD (synthetic)', 'Teacher, English 7', 187, 50), (teacher, 4, 1, 'Lakeside Charter Schools (synthetic)', 'Teacher, Grade 2', 180, 100)) v(who, back1, back2, district, job, days, part) loop
    for i in x.back2 .. x.back1 loop
      perform pg_temp.hg_ok(save_service_year(null, x.who, jsonb_build_object('school_year', (y0 - i) || '-' || (y0 - i + 1), 'employer', x.district, 'position', x.job, 'days', x.days, 'percent_day', x.part, 'state', 'TX')), 'a service year');
    end loop;
  end loop;
  -- A short year that doesn't count by itself, and one from years when the State's rule was different: a person decides
  perform pg_temp.hg_ok(save_service_year(null, lena, jsonb_build_object('school_year', (y0 - 9) || '-' || (y0 - 8), 'employer', 'Pine Hollow ISD (synthetic)', 'position', 'Teacher, Kindergarten', 'days', 64, 'percent_day', 100, 'state', 'TX')), 'a short year');
  perform pg_temp.hg_ok(save_service_year(null, dana, '{"school_year":"1977-1978","employer":"Old Mill Schools (synthetic)","position":"Teacher","days":175,"percent_day":100,"state":"OK"}'), 'an old year');
  perform pg_temp.hg_ok(save_service_request(null, lena, 'Ask for it', 'Old Mill Schools (synthetic)', 'records@oldmill.example', today - 34, null, 'Two years, she says. Called on the second week.'), 'a request');
  perform pg_temp.hg_ok(save_service_request(null, 'e5000000-0000-0000-0000-000000000001', 'Send it', 'Cypress Bend ISD (synthetic)', 'hr@cypressbend.example', today - 3, null, null), 'a request to send');
  perform pg_temp.hg_act('hr_director');
  foreach jd in array array[jordan, sam, grace, priya] loop perform pg_temp.hg_ok(verify_service_years(null, jd, null), 'checked'); end loop;
  perform pg_temp.hg_ok(set_retiree(rosa, make_date(y0 - 8, 5, 31)), 'a retiree');

  -- ---------- Pay plans: every amount is made up ----------
  perform pg_temp.hg_act('hr_specialist');
  pl := (pg_temp.hg_ok(save_pay_plan(null, 'Teachers, librarians, counselors and nurses', yr, 'Steps', 'Yearly', 187, true), 'a plan') ->> 'id')::uuid;
  for i in 0 .. 25 loop
    perform pg_temp.hg_ok(save_pay_plan_line(pl, 'Teacher scale', i, 58500 + 420 * i + 15 * i * greatest(i - 10, 0)), 'a step');
    perform pg_temp.hg_ok(save_pay_plan_line(pl, 'Teacher scale + coaching', i, 60700 + 430 * i + 15 * i * greatest(i - 10, 0)), 'a coaching step');
  end loop;
  perform pg_temp.hg_ok(save_pay_stipend(pl, 'Bilingual', 4000, 'Bilingual classrooms'), 'a stipend');
  perform pg_temp.hg_ok(save_pay_stipend(pl, 'Master''s degree', 1200, 'A master''s in the subject taught'), 'a stipend');
  perform pg_temp.hg_ok(save_pay_stipend(pl, 'Special education', 3000, 'Self-contained and resource'), 'a stipend');
  perform pg_temp.hg_ok(place_people(pl), 'placing');
  perform pg_temp.hg_ok(place_person(pl, sam, 'Teacher scale', (select step from pay_placements where plan = pl and person = sam), null, (select array_agg(id) from pay_stipends where plan = pl and name = 'Special education'), null), 'a stipend for one person');
  perform pg_temp.hg_ok(submit_pay_plan(pl), 'sent');
  perform pg_temp.hg_act('hr_director');
  perform pg_temp.hg_ok(approve_pay_plan(pl, make_date(y0, 6, 22), 'Item 9.C (demo)'), 'approved');
  perform pg_temp.hg_act('hr_specialist');
  pl2 := (pg_temp.hg_ok(copy_pay_plan(pl, nxt, 3, 0), 'next year''s') ->> 'id')::uuid;
  perform pg_temp.hg_ok(place_people(pl2), 'placing next year');
  op := (pg_temp.hg_ok(save_pay_plan(null, 'Operations and support', nxt, 'Ranges', 'Hourly', null, false, 3, 'Middle of the range'), 'ranges') ->> 'id')::uuid;
  for x in select * from (values ('Auxiliary 2', 14.75, 18.25, 21.90), ('Auxiliary 3', 16.40, 20.50, 24.60), ('Paraprofessional 2', 15.10, 18.60, 22.30), ('Clerical 3', 17.80, 22.00, 26.40)) v(g, a, b, c) loop
    perform pg_temp.hg_ok(save_pay_plan_line(op, x.g, null, null, x.a, x.b, x.c), 'a range');
  end loop;
  perform pg_temp.hg_ok(place_people(op), 'placing operations');

  -- ---------- Contract season ----------
  insert into employment_contracts (person, contract_type, starts, ends, board_date, board_action, note, entered_by)
    select teacher, 'Probationary', h.hire_date, make_date(y0 + 1, 6, 26), h.hire_date - 14, 'Item 10.A (demo)', 'First contract here (demo)', hrdir from hr_employees h where h.person = teacher
      and not exists (select 1 from employment_contracts c where c.person = teacher) and h.hire_date < make_date(y0 + 1, 6, 26);
  perform pg_temp.hg_act('hr_director');
  se := (pg_temp.hg_ok(open_contract_season(nxt, today + 21, today + 75, today + 90, today + 120), 'the season') ->> 'id')::uuid;
  perform pg_temp.hg_ok(save_contract_words(se, 'Term', E'Demo wording only. A real district uses its own contract, read by its counsel.\n\n{district} employs {name} as {position} at {place} from {starts} to {ends}.\n\nThe Board''s policies and the pay plan it adopts for {year} are part of this contract.'), 'words');
  perform pg_temp.hg_ok(save_contract_words(se, 'Probationary', E'Demo wording only. A real district uses its own contract, read by its counsel.\n\n{district} employs {name} as {position} at {place} from {starts} to {ends}, on a probationary contract.'), 'words');
  perform pg_temp.hg_act('campus_principal');
  perform pg_temp.hg_ok(recommend_all_contracts(se), 'Riverbend''s');
  perform pg_temp.hg_act('hr_director');
  perform pg_temp.hg_ok(review_contracts(se), 'reviewed');
  perform pg_temp.hg_ok(record_contract_board(se, 'Renew', today - 2, 'Item 10.B (demo)'), 'the Board');
  perform pg_temp.hg_ok(send_contracts(se), 'sent');
  perform pg_temp.hg_ok(record_paper_contract(c.id, today - 1), 'one signed on paper') from contract_choices c where c.season = se and c.person = sam and c.sent_at is not null;
  perform pg_temp.hg_act('hr_hiring_manager');
  perform pg_temp.hg_ok(recommend_contract(c.id, 'Renew', null, null), 'Founders High''s') from contract_choices c join hr_employees h on h.person = c.person where c.season = se and c.supervisor = 'd1000000-0000-0000-0000-000000000003' and c.person = 'd1000000-0000-0000-0000-000000000012';

  -- ---------- Job descriptions ----------
  perform pg_temp.hg_act('hr_specialist');
  select id into jd from job_descriptions where org_id = t and code = 'JD-TCH-ELEM';
  if jd is not null then perform pg_temp.hg_ok(link_job_description(jd, 'teacher, grade 3'), 'linked'); perform pg_temp.hg_ok(link_job_description(jd, 'teacher, grade 4'), 'linked'); end if;
  select id into jd from job_descriptions where org_id = t and code = 'JD-CUST';
  if jd is not null then
    perform pg_temp.hg_ok(link_job_description(jd, 'custodian'), 'linked');
    select to_jsonb(d) || jsonb_build_object('duties', d.duties || ' Walk the building with the lead custodian once a week and score each area for cleanliness.', 'physical', 'Stands and walks for most of a shift; lifts up to 50 pounds; works on ladders up to 8 feet.') into job from job_descriptions d where d.id = jd;
    perform pg_temp.hg_ok(save_job_description(jd, job), 'rewritten');
    perform pg_temp.hg_ok(comment_job_description(jd, 'The weekly walk is new. Facilities asked for it so the cleanliness scores have a second pair of eyes.'), 'a comment');
  end if;

  -- ---------- Hiring at volume ----------
  -- The posting that already waited has the business office's answer, so it can be approved as before
  update job_postings set budget_ok_by = (select person from demo_personas where key = 'bo_ap_manager'), budget_ok_at = now() - interval '1 day', budget_note = 'In this year''s staffing plan (demo)' where org_id = t and status = 'Pending approval' and budget_ok_by is null;
  perform pg_temp.hg_act('campus_principal');
  perform pg_temp.hg_ok(request_position(jsonb_build_object('title', 'Teacher, Grade 4', 'why', 'Two grade 4 classes are over 22 students and 31 more enrolled since August (demo).', 'how_many', '2', 'pay_grade', 'Teacher scale', 'calendar_code', '187SEP',
    'campus', (select id from records where org_id = t and kind = 'location' and key = 'RBE'), 'needed_by', make_date(y0 + 1, 8, 10))), 'two teachers');
  perform pg_temp.hg_act('hr_hiring_manager');
  perform pg_temp.hg_ok(request_position(jsonb_build_object('title', 'Instructional Aide, Special Education', 'why', 'Three students'' plans call for a second adult in the room (demo).', 'pay_grade', 'Paraprofessional 2', 'calendar_code', '187SEP', 'account', 'INSTR',
    'campus', (select id from records where org_id = t and kind = 'location' and key = 'FHS'), 'needed_by', today + 30)), 'an aide');
  perform pg_temp.hg_act('bo_ap_manager');
  perform pg_temp.hg_ok(fund_position(r.id, true, null, 'Salary savings from two open positions (demo)'), 'the money') from position_requests r where r.org_id = t and r.title like 'Instructional Aide%' and r.status = 'Waiting on the business office';
  -- Forty people for the evening custodian job
  first := array['Ana', 'Ben', 'Cora', 'Dev', 'Elsa', 'Felix', 'Gina', 'Hugo', 'Ivy', 'Jon']; last := array['Alder', 'Birch', 'Cedar', 'Dogwood'];
  select id into j from job_postings where org_id = t and job_no like 'J-%-0005' and status = 'Open';
  if j is not null then
    for i in 0 .. 39 loop
      insert into applications (app_no, posting, snapshot, status, meets_minimum, submitted_at)
        values (_hire_no('application'), j, jsonb_build_object('full_name', first[1 + i % 10] || ' ' || last[1 + i / 10] || ' (synthetic)', 'email', lower(first[1 + i % 10] || '.' || last[1 + i / 10]) || '@example.com', 'phone', '(555) 010-' || (5000 + i), 'city', 'Cedar Springs', 'state', 'TX',
            'headline', (array['Custodian at a hotel', 'Warehouse, night shift', 'New to this work', 'Custodian, 4 years'])[1 + i % 4], 'years_experience', i % 7),
          case when i < 26 then 'Submitted' when i < 34 then 'HR screening' else 'Manager review' end, case when i >= 34 then true when i >= 26 and i % 2 = 0 then true end, now() - make_interval(hours => 5 * (40 - i)));
    end loop;
  end if;
  -- An offer above the posted pay waits for a second person
  select id into j from job_postings where org_id = t and job_no like 'J-%-0003' and status = 'Open';
  if j is not null then
    insert into applications (app_no, posting, snapshot, answers, status, meets_minimum, rating, submitted_at, offer_waiting)
      select _hire_no('application'), j, jsonb_build_object('full_name', 'Nadia Farrow (synthetic)', 'email', 'nadia.farrow@example.com', 'phone', '(555) 010-4490', 'city', 'Cedar Springs', 'state', 'TX', 'headline', 'Special education teacher, 14 years', 'years_experience', 14), '{}', 'Recommended', true, 5, now() - interval '12 days',
        jsonb_build_object('salary', p.salary_max + 1500, 'start', greatest(coalesce(p.start_date, today + 30), today + 14), 'respond_by', today + 7, 'why', 'Fourteen years, and the job has been open since October (demo).', 'made_by', 'd0000000-0000-0000-0000-000000000010', 'made_at', now() - interval '5 hours') from job_postings p where p.id = j and p.salary_max is not null;
  end if;

  delete from demo_sessions where auth_user_id = uid;
  delete from auth.users where id = uid;
  perform set_config('request.jwt.claims', '', true);
end $seed$;
