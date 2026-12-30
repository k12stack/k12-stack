-- Demo district: new hire papers, the I-9, personnel files and the State's list of new hires (0870 to 0874).
-- Every person, paper and number is made up. Synthetic only; never run in a real district. Run after demo_hr_group.sql.
--   * The HR Specialist is the person named to see I-9 forms, and one document goes to everyone hired: using district devices.
--   * Demo Teacher, three weeks in: the I-9 is signed by both, the device paper waits to be signed, and the transcript is on file.
--   * Elena Vasquez, who starts in January: section 1 is signed, so the HR Specialist can try section 2.
--   * Where no key is set for locked papers, the I-9 stays unsigned. Safe to run again: it stops when it has already run.
create or replace function pg_temp.nh_act(p_persona text) returns void language sql as $$
  update demo_sessions set persona = p_persona where auth_user_id = 'd0000000-0000-0000-0000-0000000000fb' $$;
create or replace function pg_temp.nh_ok(j jsonb, what text) returns jsonb language plpgsql as $$
begin
  if j is null or (j ->> 'allowed') = 'false' then raise exception 'Demo seed step refused: % (%)', what, coalesce(j ->> 'reason', 'no result'); end if;
  return j;
end $$;
do $seed$
declare
  t uuid := 'a0000000-0000-0000-0000-000000000001'; uid constant uuid := 'd0000000-0000-0000-0000-0000000000fb';
  teacher uuid := 'd0000000-0000-0000-0000-000000000012'; elena uuid := 'd1000000-0000-0000-0000-000000000011'; spec uuid := 'd0000000-0000-0000-0000-000000000010';
  tpl uuid := '5a9e0000-0000-4000-8000-0000000000d2'; x record; f uuid; first_ date; was uuid; names text;
begin
  perform set_config('k12.org', t::text, true);
  if to_regclass('public.hire_notices') is null or not exists (select 1 from demo_personas where key = 'hr_specialist') then return; end if;
  if exists (select 1 from sig_templates where id = tpl) then raise notice 'New hire papers demo already loaded; skipping.'; return; end if;
  insert into auth.users (id, is_anonymous) values (uid, true) on conflict do nothing;
  perform set_config('request.jwt.claims', json_build_object('sub', uid, 'role', 'authenticated', 'is_anonymous', true)::text, true);
  insert into demo_sessions (auth_user_id, persona, org_id) values (uid, 'hr_director', t) on conflict (auth_user_id) do update set persona = excluded.persona, org_id = excluded.org_id;

  -- ---------- Who sees an I-9, and what every new hire signs ----------
  perform pg_temp.nh_ok(i9_name_person(spec), 'named for the I-9');
  insert into sig_templates (id, name, title, message, file_name, file_path, file_sha256, file_bytes, pages, roles, fields, link_days, reminder_days, shared, sample, created_by)
  values (tpl, 'Using district devices (demo)', 'Using district devices and accounts (demo)', 'Read it, then sign. Questions? Ask Human Resources.', 'device-agreement.pdf', 'sample:device-agreement.pdf',
          '883469722c83e6a4d29e63d904ee0cc92c95d228d2a6fd8e381daa745620f8ba', 1409, '[{"w":612,"h":792}]',
          '[{"key": "r1", "name": "New hire", "role": "Signer", "step": 1, "verify": "Sign-in", "person": null}]',
          '[{"role": "r1", "kind": "Signature", "page": 1, "x": 0.098, "y": 0.302, "w": 0.30, "h": 0.05, "required": true, "label": null},
            {"role": "r1", "kind": "Date signed", "page": 1, "x": 0.55, "y": 0.328, "w": 0.16, "h": 0.025, "required": true, "label": null}]', 30, 3, true, true, spec);
  perform pg_temp.nh_ok(hire_notice_add(tpl, 'Everyone', null, 'Using district devices and accounts', 3), 'the device paper');

  -- ---------- The two newest people get their lists ----------
  perform pg_temp.nh_act('hr_specialist');
  update people set email = 'elena.vasquez@example.com' where id = elena and email is null;   -- somewhere to send what she signs
  delete from onboarding_items where person = elena and item_key = 'i9' and paper is null and done_at is null;   -- the older tick box, on a demo loaded before 0870
  for x in select h.person from hr_employees h where h.person in (teacher, elena) and h.status <> 'Terminated' loop perform pg_temp.nh_ok(start_hire_papers(x.person), 'the papers'); end loop;

  -- Each of today's demos is a copy of this one, and the mark in a signing link belongs to one person only. They sign from My papers, signed in.
  update sig_recipients set token_hash = null, token_expires_at = null where envelope in (select envelope from onboarding_items where person in (teacher, elena) and envelope is not null);

  -- ---------- The I-9 ----------
  if _i9_key() then
    select id, first_day into f, first_ from i9_forms where person = teacher and set_aside_at is null;
    if f is not null then
      insert into i9_parts (form, part, said_enc, statement, signed_name, signed_by, signed_at, how) values
        (f, 'Section 1', sis_encrypt('{"last":"Teacher","first":"Demo","street":"100 Sample Street","city":"Cedar Springs","state":"TX","zip":"75001","born":"1994-05-17","status":"citizen","helped":"No"}'), _i9_words('Section 1'), 'Demo Teacher', teacher, first_ - 1 + time '16:20', 'phone'),
        (f, 'Section 2', sis_encrypt(jsonb_build_object('papers', jsonb_build_array(jsonb_build_object('doc', 'B1', 'issuer', 'Texas', 'number', 'SAMPLE-4471', 'expires', first_ + 900), jsonb_build_object('doc', 'C1', 'number', '0000')), 'first_day', first_, 'title', 'HR Specialist')::text),
          _i9_words('Section 2'), (select full_name from people where id = spec), spec, first_ + 1 + time '09:10', 'website');
      insert into hr_file_opens (what, record_id, about, who, did, at) values ('I-9', f, teacher, teacher, 'Signed section 1', first_ - 1 + time '16:20'), ('I-9', f, teacher, spec, 'Opened', first_ + 1 + time '09:02'), ('I-9', f, teacher, spec, 'Signed section 2', first_ + 1 + time '09:10');
      update onboarding_items set done_at = first_ - 1 + time '16:20', done_by = teacher where person = teacher and paper = 'i9_1' and done_at is null;
      update onboarding_items set done_at = first_ + 1 + time '09:10', done_by = spec where person = teacher and paper = 'i9_2' and done_at is null;
    end if;
    -- Elena signs her own part, as herself
    select id into f from i9_forms where person = elena and set_aside_at is null and not exists (select 1 from i9_parts p where p.form = i9_forms.id);
    if f is not null then
      select auth_user_id, full_name into was, names from people where id = elena;
      delete from demo_sessions where auth_user_id = uid;
      update people set auth_user_id = uid where id = elena;
      perform pg_temp.nh_ok(i9_section1(f, '{"last":"Vasquez","first":"Elena","street":"218 Sample Avenue","apt":"4","city":"Cedar Springs","state":"TX","zip":"75001","born":"1989-11-02","status":"citizen","helped":"No","read":"Yes"}', trim(regexp_replace(names, '\s*\((synthetic|demo)\)', '', 'g')), 'phone'), 'section 1');
      update people set auth_user_id = was where id = elena;
      insert into demo_sessions (auth_user_id, persona, org_id) values (uid, 'hr_specialist', t);
    end if;
  end if;

  -- ---------- The State's list, and a personnel file ----------
  for x in select id, first_day from hire_reports where person = teacher and reported_on is null and first_day + 6 <= _gov_today() loop
    perform pg_temp.nh_ok(mark_new_hire_reported(x.id, x.first_day + 6, 'The State''s website', 'SAMPLE-2201'), 'reported');
  end loop;
  perform pg_temp.nh_act('hr_director');
  perform pg_temp.nh_ok(personnel_kinds_start(), 'the kinds');
  insert into personnel_documents (person, kind, title, dated_on, path, sha256, bytes, added_by, added_at)
    select teacher, k.id, 'College transcript (demo)', date '2016-05-14', 'sample:sample-transcript.pdf', '9f844ca18539a81a28d93e707a81a2ba42ae3d1bdb19e061f22d4705069e0246', 1446, spec, now() - interval '12 days' from personnel_kinds k where k.name = 'Transcript';
  insert into hr_file_opens (what, record_id, about, who, did, at) select 'Personnel file', d.id::text, d.person, spec, 'Added', d.added_at from personnel_documents d where d.person = teacher and d.path = 'sample:sample-transcript.pdf';

  delete from demo_sessions where auth_user_id = uid;
  delete from auth.users where id = uid;
  perform set_config('request.jwt.claims', '', true);
end $seed$;
