-- Demo district: the Teacher Incentive Allotment workspace in the Elevate Stack, for the phone's Incentive allotment
-- screen (0292). Synthetic only; never run in a real district. Run after demo_elevate.sql.
-- The demo's setting said the district has no local designation system, so the screen only said so. This turns the
-- demo district's setting on and adds three made-up designation records, one at each stage: a draft the committee is
-- still filling in, one recommended and waiting on TEA, and one TEA validated. Every name is an existing synthetic
-- demo teacher; every count and date is invented and marked `sample`. No real teacher was designated.
do $seed$
declare
  t uuid := 'a0000000-0000-0000-0000-000000000001';
  dir uuid := 'e1e00000-0000-0000-0000-000000000001';
  teacher uuid := 'd0000000-0000-0000-0000-000000000012';
  jordan uuid := 'd1000000-0000-0000-0000-000000000004';
  lena uuid := 'd1000000-0000-0000-0000-000000000005';
  measure uuid := 'e1e00000-0000-0000-0000-0000000000d1';
  sy int := extract(year from current_date)::int - case when extract(month from current_date) < 7 then 1 else 0 end;
  last_year text; two_years text;
begin
  perform set_config('k12.org', t::text, true);
  if not exists (select 1 from people where id in (teacher, jordan, lena) having count(*) = 3) then return; end if;
  if not exists (select 1 from elv_growth_measures where id = measure) then measure := null; end if;
  if exists (select 1 from elv_tia_records where org_id = t) then return; end if;   -- run once
  last_year := (sy - 1)::text || '-' || lpad(((sy) % 100)::text, 2, '0');
  two_years := (sy - 2)::text || '-' || lpad(((sy - 1) % 100)::text, 2, '0');

  update settings set value = '"yes"' where org_id = t and key = 'elevate_tia_participates';

  insert into elv_tia_records (employee, school_year, assignment, growth_measure, growth_students, growth_met, attested,
                               recommendation, committee_note, status, designation, decided_on, expires_on,
                               recorded_by, recommended_by, recommended_at, decided_by, sample, org_id) values
    (teacher, last_year, 'Grade 3, all subjects (demo)', measure, 22, 17,
     '{"employed_as_teacher": true, "employed_in_data_year": true, "not_already_designated": false, "certificate_in_good_standing": false}',
     null, null, 'Draft', null, null, null, dir, null, null, null, true, t),
    (jordan, last_year, 'Grade 4 mathematics (demo)', measure, 26, 21,
     '{"employed_as_teacher": true, "employed_in_data_year": true, "not_already_designated": true, "certificate_in_good_standing": true}',
     'Recognized', 'The committee read the growth data and the appraisal beside the district''s standards (demo).',
     'Recommended', null, null, null, dir, dir, now() - interval '20 days', null, true, t),
    (lena, two_years, 'Grade 2 reading (demo)', measure, 19, 15,
     '{"employed_as_teacher": true, "employed_in_data_year": true, "not_already_designated": true, "certificate_in_good_standing": true}',
     'Acknowledged', 'Recommended on the growth data and the appraisal (demo).',
     'Designated', 'Acknowledged', make_date(sy, 6, 15), make_date(sy + 5, 8, 31), dir, dir, make_date(sy - 1, 11, 1), dir, true, t);
end $seed$;

-- One of the demo district's own walkthrough forms (0833): what to look for, in made-up words. An answer is never a rating.
do $seed$
declare t uuid := 'a0000000-0000-0000-0000-000000000001'; dir uuid := 'e1e00000-0000-0000-0000-000000000001'; fw elv_frameworks; codes_ text[]; f uuid;
begin
  if to_regclass('public.elv_walk_forms') is null then return; end if;
  perform set_config('k12.org', t::text, true);
  if not exists (select 1 from people where id = dir) or exists (select 1 from elv_walk_forms where org_id = t) then return; end if;   -- run once
  select * into fw from elv_frameworks where org_id = t and status = 'Active' order by (select count(*) from elv_evaluations e where e.framework = elv_frameworks.id) desc limit 1;
  select array_agg(i.code order by d.sort, i.sort, i.code) into codes_ from elv_framework_items i join elv_framework_items d on d.framework = i.framework and d.code = i.parent where i.framework = fw.id and i.kind = 'dimension';
  insert into elv_walk_forms (name, purpose, framework_short, status, created_by, org_id) values ('Ten-minute walkthrough', 'Four things to look for on a short visit (demo).', fw.short, 'In use', dir, t) returning id into f;
  insert into elv_walk_questions (form, position, ask, kind, answers, codes, required, org_id) values
    (f, 1, 'Students can say what they are learning', 'scale', '{Not yet,Some,Most,All}', coalesce(codes_[1:1], '{}'), true, t),
    (f, 2, 'Students explain their thinking to each other', 'scale', '{Not yet,Some,Most,All}', coalesce(codes_[5:5], '{}'), false, t),
    (f, 3, 'The learning goal is where students can see it', 'yesno', '{}', '{}', false, t),
    (f, 4, 'One thing that worked, in a sentence', 'words', '{}', coalesce(codes_[6:6], '{}'), false, t);
end $seed$;
