-- Applied to the dev project on 2026-11-28 as migration 20261128231020_hr_hiring_public_and_candidates.

-- Public job board functions (read only, open to anyone) and the hiring helpers that must see across districts are
-- owned by postgres, like public_bond_dashboard. Keep _hand_functions_to_app from handing them to k12_app or closing them.
create or replace function public._hand_functions_to_app()
 returns integer language plpgsql set search_path to 'public' as $function$
declare f record; n int := 0;
begin
  for f in select p.oid::regprocedure as sig from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'public' and p.prosecdef and pg_get_userbyid(p.proowner) <> 'k12_app'
              and p.proname not in ('current_org', 'public_bond_dashboard', 'sweep_all_organizations', 'create_organization',
                                    'choose_organization', 'auth_user_for_email', 'link_staff_account', 'start_demo',
                                    'register_renter', '_clone_org', 'reset_sandbox', 'my_organizations', '_enable_stacks',
                                    '_hire_orgs', 'my_applications')
              and p.proname not like 'public\_%' loop
    execute format('alter function %s owner to k12_app', f.sig);
    n := n + 1;
  end loop;
  -- New functions are executable by PUBLIC by default: close that, open the API to signed-in users, keep helpers private.
  -- public_* functions stay open to signed-out visitors (the job board, the bond dashboard, the reference form).
  for f in select p.oid::regprocedure as sig, p.proname from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'public' and p.prokind = 'f' and p.proname <> 'current_org' and p.proname not like 'public\_%'
              and has_function_privilege('anon', p.oid, 'execute') loop
    execute format('revoke execute on function %s from public, anon', f.sig);
    if f.proname like '\_%' then execute format('revoke execute on function %s from authenticated', f.sig);
    else execute format('grant execute on function %s to authenticated', f.sig); end if;
  end loop;
  return n;
end $function$;

-- Districts whose jobs can be listed: real districts, and the demo district as a labeled sample. 'demo' means the
-- caller's own sandbox copy when they have one, so a demo application never touches the shared template.
create or replace function _hire_orgs(p_slug text default null)
returns table (id uuid, slug text, name text, kind text)
language plpgsql stable security definer set search_path = public as $$
begin
  if lower(p_slug) = 'demo' and auth.uid() is not null then
    return query select o.id, 'demo'::text, o.name, o.kind from organizations o join org_members m on m.org_id = o.id
      where m.auth_user_id = auth.uid() and o.kind = 'sandbox' and o.status = 'Active' and o.expires_at > now()
      order by o.created_at desc limit 1;
    if found then return; end if;
  end if;
  return query select o.id, o.slug, o.name, o.kind from organizations o
    where o.status = 'Active' and o.kind in ('district', 'demo') and (p_slug is null or o.slug = lower(p_slug));
end $$;

create or replace function _hire_money(p numeric) returns text language sql immutable set search_path = public, pg_temp as $$
  select '$' || to_char(p, 'FM999,999,990')
$$;
create or replace function _hire_strip(p text) returns text language sql immutable set search_path = public, pg_temp as $$
  select nullif(replace(replace(coalesce(p, ''), ' (demo)', ''), ' (synthetic)', ''), '')
$$;
create or replace function _hire_pay(j job_postings) returns text language sql immutable set search_path = public, pg_temp as $$
  select coalesce(case when j.salary_min is not null and j.salary_max is not null and j.salary_max > j.salary_min
                         then _hire_money(j.salary_min) || ' to ' || _hire_money(j.salary_max)
                       when j.salary_min is not null then 'From ' || _hire_money(j.salary_min) end
                  || coalesce(' · ' || j.salary_note, ''), j.salary_note, j.pay_grade)
$$;
create or replace function _hire_live(j job_postings) returns boolean language sql stable set search_path = public, pg_temp as $$
  select j.status = 'Open' and j.opens_on <= current_date and (j.closes_on is null or j.closes_on >= current_date)
$$;
create or replace function _hire_card(j job_postings, o_slug text, o_name text, o_kind text) returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object('job_no', j.job_no, 'title', j.title, 'category', j.category, 'district', _hire_strip(o_name), 'district_slug', o_slug,
    'sample', o_kind in ('demo', 'sandbox'), 'campus', _hire_strip((select r.name from records r where r.id = j.campus)),
    'city', b.city, 'state', b.state, 'region', b.region, 'logo', b.logo, 'color', b.primary_color,
    'employment_type', j.employment_type, 'fte', j.fte, 'openings', j.openings, 'pay', _hire_pay(j), 'salary_min', j.salary_min, 'salary_max', j.salary_max,
    'school_year', j.school_year, 'start_date', j.start_date, 'posted', j.opens_on, 'closes', j.closes_on, 'listing', j.listing,
    'internal_too', j.visibility = 'Both', 'certification', j.certification, 'summary', left(coalesce(j.summary, ''), 280))
  from (select 1) x left join brand_kits b on b.org_id = j.org_id
$$;

-- The combined board (k12stack.org/jobs) or one district's page. Search and filters run here, not in the browser.
create or replace function public_jobs(p_q text default null, p_district text default null, p_category text default null,
  p_type text default null, p_region text default null, p_limit int default 50, p_offset int default 0)
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare q text := nullif(trim(lower(coalesce(p_q, ''))), ''); res jsonb; tot int; facets jsonb;
begin
  with o as (select * from _hire_orgs(p_district)),
  j as (select jp.*, o.slug o_slug, o.name o_name, o.kind o_kind from job_postings jp join o on o.id = jp.org_id
         where _hire_live(jp) and jp.visibility in ('External', 'Both')
           and (p_district is not null or jp.listing = 'Global')),
  f as (select j.* from j left join brand_kits b on b.org_id = j.org_id left join records r on r.id = j.campus
         where (q is null or lower(concat_ws(' ', j.title, j.category, j.o_name, r.name, j.summary, j.certification, j.job_no, b.city)) like '%' || q || '%')
           and (p_category is null or j.category = p_category)
           and (p_type is null or j.employment_type = p_type)
           and (p_region is null or b.region = p_region or b.city ilike p_region))
  select (select count(*) from f),
         (select coalesce(jsonb_agg(_hire_card(f, f.o_slug, f.o_name, f.o_kind) order by f.opens_on desc, f.job_no), '[]')
            from (select * from f order by opens_on desc, job_no limit greatest(1, least(p_limit, 200)) offset greatest(p_offset, 0)) f),
         jsonb_build_object(
           'categories', (select coalesce(jsonb_object_agg(category, n), '{}') from (select category, count(*) n from j group by 1) c),
           'types', (select coalesce(jsonb_object_agg(employment_type, n), '{}') from (select employment_type, count(*) n from j group by 1) c),
           'districts', (select coalesce(jsonb_agg(jsonb_build_object('slug', o_slug, 'name', _hire_strip(o_name), 'sample', o_kind in ('demo', 'sandbox'), 'jobs', n) order by o_name), '[]')
                           from (select o_slug, o_name, o_kind, count(*) n from j group by 1, 2, 3) d))
    into tot, res, facets;
  return jsonb_build_object('total', tot, 'jobs', res, 'facets', facets);
end $$;

create or replace function public_job(p_district text, p_job_no text) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare o record; j job_postings; b brand_kits;
begin
  select * into o from _hire_orgs(p_district) limit 1;
  if o.id is null then return jsonb_build_object('found', false); end if;
  select * into j from job_postings where org_id = o.id and job_no = upper(p_job_no) and visibility in ('External', 'Both');
  if j.id is null then return jsonb_build_object('found', false); end if;
  select * into b from brand_kits where org_id = o.id;
  return _hire_card(j, o.slug, o.name, o.kind) || jsonb_build_object('found', true, 'open', _hire_live(j), 'status', j.status,
    'summary', j.summary, 'duties', j.duties, 'qualifications', j.qualifications, 'attachments', to_jsonb(j.attachments),
    'questions', (select coalesce(jsonb_agg(jsonb_build_object('id', x->>'id', 'q', x->>'q', 'type', coalesce(x->>'type', 'text'),
                    'required', coalesce((x->>'required')::boolean, false), 'options', x->'options')), '[]') from jsonb_array_elements(j.questions) x),
    'about', b.about, 'website', b.website, 'tagline', b.tagline, 'department', (select u.name from org_units u where u.org_id = o.id and u.id = j.department_id));
end $$;

create or replace function public_districts() returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('slug', o.slug, 'name', _hire_strip(o.name), 'sample', o.kind = 'demo', 'city', b.city, 'state', b.state,
    'region', b.region, 'logo', b.logo, 'color', b.primary_color, 'tagline', b.tagline, 'about', b.about, 'website', b.website,
    'jobs', (select count(*) from job_postings j where j.org_id = o.id and _hire_live(j) and j.visibility in ('External', 'Both'))) order by o.kind = 'demo', o.name), '[]')
  from organizations o left join brand_kits b on b.org_id = o.id
  where o.status = 'Active' and o.kind in ('district', 'demo')
$$;

-- ===========================================================================
-- Candidates
-- ===========================================================================
create or replace function candidate_profile() returns jsonb
language plpgsql security definer set search_path = public as $$
declare c candidates; em text;
begin
  if auth.uid() is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in first.'); end if;
  select * into c from candidates where auth_user_id = auth.uid();
  if not found then
    select email into em from auth.users where id = auth.uid();
    insert into candidates (auth_user_id, email, full_name)
    values (auth.uid(), em, (select raw_user_meta_data->>'full_name' from auth.users where id = auth.uid()))
    returning * into c;
  end if;
  return jsonb_build_object('allowed', true, 'profile', to_jsonb(c) - 'auth_user_id',
    'anonymous', coalesce((select is_anonymous from auth.users where id = auth.uid()), true),
    'files', (select coalesce(jsonb_agg(jsonb_build_object('id', f.id, 'kind', f.kind, 'name', f.file_name, 'size', f.size_bytes, 'path', f.storage_path, 'uploaded', f.uploaded_at) order by f.uploaded_at desc), '[]')
              from candidate_files f where f.auth_user_id = auth.uid()));
end $$;

create or replace function save_candidate_profile(p jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in first.'); end if;
  perform candidate_profile();
  if coalesce(trim(p->>'full_name'), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'Enter your full name.'); end if;
  if coalesce(trim(p->>'email'), '') !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$' then return jsonb_build_object('allowed', false, 'reason', 'Enter a valid email address.'); end if;
  update candidates set full_name = trim(p->>'full_name'), email = lower(trim(p->>'email')), phone = nullif(trim(p->>'phone'), ''),
    city = nullif(trim(p->>'city'), ''), state = nullif(upper(trim(p->>'state')), ''), zip = nullif(trim(p->>'zip'), ''),
    headline = nullif(trim(p->>'headline'), ''), summary = nullif(trim(p->>'summary'), ''),
    years_experience = nullif(p->>'years_experience', '')::int, certifications = nullif(trim(p->>'certifications'), ''),
    education = coalesce(p->'education', education), experience = coalesce(p->'experience', experience), refs = coalesce(p->'refs', refs),
    preferences = coalesce(p->'preferences', preferences), work_authorized = coalesce((p->>'work_authorized')::boolean, work_authorized),
    updated_at = now()
  where auth_user_id = auth.uid();
  return jsonb_build_object('allowed', true);
end $$;

create or replace function register_candidate_file(p_kind text, p_name text, p_mime text, p_size int, p_path text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare fid uuid;
begin
  if auth.uid() is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in first.'); end if;
  if split_part(p_path, '/', 1) <> auth.uid()::text then return jsonb_build_object('allowed', false, 'reason', 'That file isn''t in your folder.'); end if;
  if not exists (select 1 from storage.objects where bucket_id = 'candidate-files' and name = p_path) then
    return jsonb_build_object('allowed', false, 'reason', 'The upload didn''t finish. Try again.');
  end if;
  if p_kind not in ('Resume', 'Letter of intent', 'Certificate', 'Transcript', 'Other') then return jsonb_build_object('allowed', false, 'reason', 'Pick what the file is.'); end if;
  perform candidate_profile();
  insert into candidate_files (auth_user_id, kind, file_name, mime, size_bytes, storage_path)
  values (auth.uid(), p_kind, left(coalesce(nullif(trim(p_name), ''), 'file'), 200), p_mime, p_size, p_path)
  on conflict (storage_path) do update set kind = excluded.kind returning id into fid;
  return jsonb_build_object('allowed', true, 'id', fid);
end $$;

create or replace function remove_candidate_file(p_id uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  delete from candidate_files where id = p_id and auth_user_id = auth.uid();
  if not found then return jsonb_build_object('allowed', false, 'reason', 'No such file.'); end if;
  return jsonb_build_object('allowed', true, 'note', 'Removed from your profile. Districts you already applied to keep the copy you sent.');
end $$;

-- What the candidate sees, in plain words
create or replace function _hire_candidate_status(p text) returns text language sql immutable set search_path = public, pg_temp as $$
  select case when p = 'Submitted' then 'Received' when p in ('HR screening', 'Manager review', 'References', 'Recommended') then 'Under review'
              else p end
$$;

create or replace function _hire_no(p_kind text) returns text language plpgsql volatile security definer set search_path = public as $$
declare y text := to_char(current_date, 'YYYY'); n int;
begin
  if p_kind = 'job' then
    select coalesce(max(substr(job_no, 8)::int), 0) + 1 into n from job_postings where job_no like 'J-' || y || '-%';
    return 'J-' || y || '-' || lpad(n::text, 4, '0');
  end if;
  select coalesce(max(substr(app_no, 8)::int), 0) + 1 into n from applications where app_no like 'A-' || y || '-%';
  return 'A-' || y || '-' || lpad(n::text, 5, '0');
end $$;

create or replace function _hire_event(p_app uuid, p_kind text, p_body text, p_visible boolean) returns void
language sql security definer set search_path = public as $$
  insert into application_events (application, kind, body, visible_to_candidate, entered_by) values (p_app, p_kind, p_body, p_visible, current_person_id())
$$;

create or replace function _hire_task(p_key text, p_title text, p_details text, p_due date, p_people uuid[], p_event text, p_payload jsonb)
returns boolean language plpgsql security definer set search_path = public as $$
declare tid uuid; ev bigint; p uuid;
begin
  if exists (select 1 from hire_alerts where key = p_key) then return false; end if;
  ev := _publish(p_event, p_payload, null);
  insert into tasks (kind, title, details, due) values ('other', p_title, p_details, p_due) returning id into tid;
  foreach p in array coalesce((select array_agg(distinct x) from unnest(p_people) x where x is not null), '{}'::uuid[]) loop
    insert into task_assignments (task_id, assignee) values (tid, p);
    perform _publish('core.task.assigned', jsonb_build_object('task', tid, 'assignee', p), ev);
  end loop;
  insert into hire_alerts (key, task) values (p_key, tid);
  return true;
end $$;

-- A job as the apply page needs it: whether the caller can apply and what they still need
create or replace function careers_job(p_district text, p_job_no text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare o record; j job_postings; base jsonb; me_person uuid; employee boolean := false; applied jsonb; anon boolean;
begin
  base := public_job(p_district, p_job_no);
  if not coalesce((base->>'found')::boolean, false) then
    -- an internal-only job is found only by the district's own employees
    select * into o from _hire_orgs(p_district) limit 1;
    if o.id is null then return jsonb_build_object('found', false); end if;
    perform set_config('k12.org', o.id::text, true);
    select * into j from job_postings where job_no = upper(p_job_no) and visibility = 'Internal';
    if j.id is null then return jsonb_build_object('found', false); end if;
    base := _hire_card(j, o.slug, o.name, o.kind) || jsonb_build_object('found', true, 'open', _hire_live(j), 'status', j.status, 'summary', j.summary,
      'duties', j.duties, 'qualifications', j.qualifications, 'attachments', to_jsonb(j.attachments), 'questions', j.questions, 'internal_only', true);
  end if;
  select * into o from _hire_orgs(p_district) limit 1;
  perform set_config('k12.org', o.id::text, true);
  select * into j from job_postings where job_no = upper(p_job_no);
  me_person := current_person_id();
  employee := me_person is not null and exists (select 1 from hr_employees e where e.person = me_person and e.status <> 'Terminated');
  anon := coalesce((select is_anonymous from auth.users where id = auth.uid()), true);
  select jsonb_build_object('app_no', a.app_no, 'status', _hire_candidate_status(a.status), 'submitted_at', a.submitted_at) into applied
    from applications a where a.posting = j.id and a.candidate = auth.uid() and auth.uid() is not null;
  return base || jsonb_build_object('signed_in', auth.uid() is not null, 'anonymous', anon, 'employee', employee,
    'sandbox', o.kind = 'sandbox', 'needs_sandbox', o.kind = 'demo',
    'can_apply', _hire_live(j) and applied is null and (j.visibility <> 'Internal' or employee) and auth.uid() is not null
                 and (o.kind in ('sandbox') or not anon),
    'applied', applied, 'min_references', coalesce((select (value #>> '{}')::int from settings where key = 'hr_min_references'), 3));
end $$;

-- The application: profile snapshot, files, answers, references and the affidavit, in one transaction
create or replace function submit_application(p_district text, p_job_no text, p_answers jsonb, p_files uuid[], p_letter text,
  p_refs jsonb, p_affidavit jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare o record; j job_postings; c candidates; me_person uuid; employee boolean; anon boolean; aid uuid; no text; files jsonb;
  missing text; q jsonb; ko boolean := false; ans jsonb := coalesce(p_answers, '{}'); refs jsonb := coalesce(p_refs, '[]'); r jsonb;
  min_refs int; aff jsonb := coalesce(p_affidavit, '{}'); any_yes boolean := false; i int; due date;
begin
  if auth.uid() is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in first.'); end if;
  select * into o from _hire_orgs(p_district) limit 1;
  if o.id is null then return jsonb_build_object('allowed', false, 'reason', 'No such district.'); end if;
  anon := coalesce((select is_anonymous from auth.users where id = auth.uid()), true);
  if anon and o.kind <> 'sandbox' then
    return jsonb_build_object('allowed', false, 'reason', 'Sign in with Google to apply. Your profile is saved for every district on K12 Stack.');
  end if;
  perform set_config('k12.org', o.id::text, true);
  select * into j from job_postings where job_no = upper(p_job_no);
  if j.id is null or not _hire_live(j) then return jsonb_build_object('allowed', false, 'reason', 'This job isn''t taking applications.'); end if;
  me_person := current_person_id();
  employee := me_person is not null and exists (select 1 from hr_employees e where e.person = me_person and e.status <> 'Terminated');
  if j.visibility = 'Internal' and not employee then return jsonb_build_object('allowed', false, 'reason', 'This job is open to current employees only.'); end if;
  if exists (select 1 from applications where posting = j.id and candidate = auth.uid()) then
    return jsonb_build_object('allowed', false, 'reason', 'You already applied for this job. Check its status under My applications.');
  end if;
  select * into c from candidates where auth_user_id = auth.uid();
  if c.auth_user_id is null or coalesce(c.full_name, '') = '' or coalesce(c.email, '') = '' or coalesce(c.phone, '') = '' then
    return jsonb_build_object('allowed', false, 'reason', 'Finish your profile first: name, email and phone.');
  end if;
  -- files: only the candidate's own, and every kind the job asks for
  select coalesce(jsonb_agg(jsonb_build_object('id', f.id, 'kind', f.kind, 'name', f.file_name, 'path', f.storage_path, 'size', f.size_bytes)), '[]') into files
    from candidate_files f where f.auth_user_id = auth.uid() and f.id = any(coalesce(p_files, '{}'));
  select string_agg(k, ', ') into missing from unnest(j.attachments) k
   where not exists (select 1 from jsonb_array_elements(files) f where f->>'kind' = k)
     and not (k = 'Letter of intent' and coalesce(trim(p_letter), '') <> '');
  if missing is not null then return jsonb_build_object('allowed', false, 'reason', 'This job asks for: ' || missing || '.'); end if;
  -- questions
  for q in select * from jsonb_array_elements(j.questions) loop
    if coalesce((q->>'required')::boolean, false) and coalesce(trim(ans->>(q->>'id')), '') = '' then
      return jsonb_build_object('allowed', false, 'reason', 'Answer: ' || (q->>'q'));
    end if;
    if q ? 'knockout' and coalesce(ans->>(q->>'id'), '') = q->>'knockout' then ko := true; end if;
  end loop;
  -- references
  min_refs := coalesce((select (value #>> '{}')::int from settings where key = 'hr_min_references'), 3);
  if (select count(*) from jsonb_array_elements(refs) x where coalesce(trim(x->>'name'), '') <> ''
        and (coalesce(trim(x->>'email'), '') <> '' or coalesce(trim(x->>'phone'), '') <> '')) < min_refs then
    return jsonb_build_object('allowed', false, 'reason', format('List at least %s references with an email or phone for each.', min_refs));
  end if;
  if not exists (select 1 from jsonb_array_elements(refs) x where coalesce((x->>'supervisor')::boolean, false)) then
    return jsonb_build_object('allowed', false, 'reason', 'At least one reference must be a current or former supervisor.');
  end if;
  -- the affidavit (TEC 22A.055): all eight answered, consent to release records, signed with the name on the profile
  for i in 1..8 loop
    if aff->'answers'->>('q' || i) is null then return jsonb_build_object('allowed', false, 'reason', 'Answer every question on the affidavit.'); end if;
  end loop;
  if (aff->'answers'->>'q2')::boolean is distinct from true then
    return jsonb_build_object('allowed', false, 'reason', 'Texas law requires consent to release your employment records before a school can consider you (TEC 22A.055).');
  end if;
  any_yes := exists (select 1 from generate_series(3, 8) g where (aff->'answers'->>('q' || g))::boolean);
  if any_yes and coalesce(trim(aff->>'facts'), '') = '' then
    return jsonb_build_object('allowed', false, 'reason', 'You answered yes on the affidavit. Describe all the relevant facts, including whether it was found true or false.');
  end if;
  if lower(regexp_replace(trim(coalesce(aff->>'signed_name', '')), '\s+', ' ', 'g')) <> lower(regexp_replace(trim(c.full_name), '\s+', ' ', 'g')) then
    return jsonb_build_object('allowed', false, 'reason', 'Sign the affidavit by typing your full name exactly as it is on your profile.');
  end if;

  no := _hire_no('application');
  insert into applications (app_no, posting, candidate, internal, person, snapshot, answers, files, letter, knockout, status, assigned_to)
  values (no, j.id, auth.uid(), employee, case when employee then me_person end,
    to_jsonb(c) - 'auth_user_id' - 'created_at' - 'updated_at', ans, files, nullif(trim(p_letter), ''), ko, 'Submitted', j.requested_by)
  returning id into aid;
  insert into application_index (application, candidate, org_id) values (aid, auth.uid(), o.id);
  for r in select * from jsonb_array_elements(refs) loop
    if coalesce(trim(r->>'name'), '') <> '' then
      insert into application_references (application, name, title, organization, relationship, email, phone, supervisor)
      values (aid, trim(r->>'name'), nullif(trim(r->>'title'), ''), nullif(trim(r->>'organization'), ''), nullif(trim(r->>'relationship'), ''),
        nullif(lower(trim(r->>'email')), ''), nullif(trim(r->>'phone'), ''), coalesce((r->>'supervisor')::boolean, false));
    end if;
  end loop;
  insert into application_affidavits (application, answers, any_yes, facts, signed_name)
  values (aid, aff->'answers', any_yes, nullif(trim(aff->>'facts'), ''), trim(aff->>'signed_name'));
  -- keep the references on the profile for next time
  update candidates set refs = refs where auth_user_id = auth.uid() and jsonb_array_length(candidates.refs) = 0;
  perform _hire_event(aid, 'Status', 'Application received.' || case when ko then ' A screening answer didn''t meet the posted requirement; HR will review it.' else '' end, true);
  due := current_date + 3;
  perform _hire_task('screen:' || j.id || ':' || current_date, j.job_no || ': screen new applications for ' || j.title,
    'Open Human Resources › Hiring to check minimum qualifications, certification and the affidavit, then send qualified applicants to the hiring manager.',
    due, array[coalesce(j.requested_by, (select head_person from org_units where id = 'human_resources'))], 'people.application.submitted',
    jsonb_build_object('posting', j.id, 'application', aid));
  perform _publish('people.application.submitted', jsonb_build_object('application', aid, 'posting', j.id, 'internal', employee), null);
  return jsonb_build_object('allowed', true, 'app_no', no, 'id', aid);
end $$;

-- Every application the signed-in candidate has made, in every district
create or replace function my_applications() returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  if auth.uid() is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in first.'); end if;
  return jsonb_build_object('allowed', true, 'applications', (
    select coalesce(jsonb_agg(jsonb_build_object('id', a.id, 'app_no', a.app_no, 'job_no', j.job_no, 'title', j.title,
      'district', _hire_strip(o.name), 'district_slug', case when o.kind = 'sandbox' then 'demo' else o.slug end, 'sample', o.kind in ('demo', 'sandbox'),
      'campus', _hire_strip((select r.name from records r where r.id = j.campus)), 'status', _hire_candidate_status(a.status), 'submitted_at', a.submitted_at,
      'offer', case when a.status in ('Offer', 'Hired') then a.offer end,
      'interviews', (select coalesce(jsonb_agg(jsonb_build_object('id', i.id, 'starts_at', i.starts_at, 'minutes', i.minutes, 'mode', i.mode,
                       'location', i.location, 'link', i.link, 'status', i.status) order by i.starts_at), '[]')
                     from interviews i where i.application = a.id and i.status in ('Scheduled', 'Completed')),
      'messages', (select coalesce(jsonb_agg(jsonb_build_object('kind', e.kind, 'body', e.body, 'at', e.entered_at) order by e.entered_at desc), '[]')
                   from application_events e where e.application = a.id and e.visible_to_candidate)) order by a.submitted_at desc), '[]')
    from application_index x join applications a on a.id = x.application join job_postings j on j.id = a.posting
    join organizations o on o.id = a.org_id
    where x.candidate = auth.uid()));
end $$;

create or replace function withdraw_application(p_id uuid, p_reason text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a applications; o uuid;
begin
  select org_id into o from application_index where application = p_id and candidate = auth.uid();
  if o is null then return jsonb_build_object('allowed', false, 'reason', 'No such application.'); end if;
  perform set_config('k12.org', o::text, true);
  select * into a from applications where id = p_id;
  if a.status in ('Hired', 'Not selected', 'Withdrawn') then return jsonb_build_object('allowed', false, 'reason', 'This application is already closed.'); end if;
  update applications set status = 'Withdrawn', updated_at = now() where id = p_id;
  perform _hire_event(p_id, 'Candidate', 'Withdrawn by the candidate.' || coalesce(' ' || nullif(trim(p_reason), ''), ''), true);
  return jsonb_build_object('allowed', true);
end $$;

create or replace function respond_offer(p_id uuid, p_accept boolean, p_note text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a applications; o uuid; j job_postings;
begin
  select org_id into o from application_index where application = p_id and candidate = auth.uid();
  if o is null then return jsonb_build_object('allowed', false, 'reason', 'No such application.'); end if;
  perform set_config('k12.org', o::text, true);
  select * into a from applications where id = p_id;
  if a.status <> 'Offer' or a.offer ? 'response' then return jsonb_build_object('allowed', false, 'reason', 'There is no open offer to answer.'); end if;
  select * into j from job_postings where id = a.posting;
  update applications set offer = offer || jsonb_build_object('response', case when p_accept then 'Accepted' else 'Declined' end, 'responded_at', now(),
    'response_note', nullif(trim(p_note), '')), status = case when p_accept then status else 'Withdrawn' end, updated_at = now() where id = p_id;
  perform _hire_event(p_id, 'Offer', case when p_accept then 'Offer accepted by the candidate.' else 'Offer declined by the candidate.' end
    || coalesce(' ' || nullif(trim(p_note), ''), ''), true);
  perform _hire_task('offer:' || p_id, a.app_no || ': offer ' || case when p_accept then 'accepted' else 'declined' end || ' for ' || j.title,
    case when p_accept then 'Record the fingerprint clearance, then hire from Human Resources › Hiring. The employee number is assigned at hire.'
         else 'Pick another finalist or reopen the posting.' end,
    current_date + 2, array[j.requested_by, j.hiring_manager], 'people.offer.answered', jsonb_build_object('application', p_id, 'accepted', p_accept));
  return jsonb_build_object('allowed', true);
end $$;

-- ===========================================================================
-- References answer by link, without an account (like the public bond dashboard, open to anyone with the link)
-- ===========================================================================
create or replace function public_reference_form(p_token uuid) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare r application_references; a applications; j job_postings; o organizations;
begin
  select * into r from application_references where token = p_token;
  if r.id is null or r.status not in ('Requested') then return jsonb_build_object('found', false); end if;
  select * into a from applications where id = r.application;
  select * into j from job_postings where id = a.posting;
  select * into o from organizations where id = a.org_id;
  return jsonb_build_object('found', true, 'reference', r.name, 'candidate', a.snapshot->>'full_name', 'job', j.title, 'district', _hire_strip(o.name),
    'logo', (select logo from brand_kits where org_id = o.id), 'color', (select primary_color from brand_kits where org_id = o.id),
    'questions', jsonb_build_array(
      jsonb_build_object('id', 'relationship', 'q', 'How do you know the candidate, and for how long?', 'type', 'text'),
      jsonb_build_object('id', 'strengths', 'q', 'What are the candidate''s greatest strengths?', 'type', 'text'),
      jsonb_build_object('id', 'growth', 'q', 'Where could the candidate grow?', 'type', 'text'),
      jsonb_build_object('id', 'students', 'q', 'How does the candidate work with students and families?', 'type', 'text'),
      jsonb_build_object('id', 'rehire', 'q', 'Would you hire or work with the candidate again?', 'type', 'choice', 'options', jsonb_build_array('Yes', 'With reservations', 'No')),
      jsonb_build_object('id', 'misconduct', 'q', 'To your knowledge, was the candidate ever investigated for, or found to have engaged in, misconduct involving a student or minor?', 'type', 'choice', 'options', jsonb_build_array('No', 'Yes', 'I don''t know')),
      jsonb_build_object('id', 'rating', 'q', 'Overall, how would you rate the candidate?', 'type', 'choice', 'options', jsonb_build_array('5 Outstanding', '4 Strong', '3 Solid', '2 Fair', '1 Poor'))));
end $$;

create or replace function public_submit_reference(p_token uuid, p_responses jsonb, p_decline boolean default false) returns jsonb
language plpgsql security definer set search_path = public as $$
declare r application_references; a applications; j job_postings;
begin
  select * into r from application_references where token = p_token for update;
  if r.id is null or r.status <> 'Requested' then return jsonb_build_object('allowed', false, 'reason', 'This link has already been used or has expired.'); end if;
  if not p_decline and (coalesce(trim(p_responses->>'relationship'), '') = '' or coalesce(p_responses->>'rehire', '') = '' or coalesce(p_responses->>'misconduct', '') = '') then
    return jsonb_build_object('allowed', false, 'reason', 'Please answer how you know the candidate, whether you would work with them again, and the misconduct question.');
  end if;
  update application_references set status = case when p_decline then 'Declined' else 'Received' end, received_at = now(),
    responses = case when p_decline then null else p_responses end,
    rating = case when p_decline then null else nullif(left(coalesce(p_responses->>'rating', ''), 1), '')::int end
  where id = r.id;
  select * into a from applications where id = r.application;
  select * into j from job_postings where id = a.posting;
  perform set_config('k12.org', a.org_id::text, true);
  insert into application_events (org_id, application, kind, body, visible_to_candidate)
  values (a.org_id, a.id, 'Reference', r.name || case when p_decline then ' declined to give a reference.' else ' sent a reference.' end
    || case when p_responses->>'misconduct' = 'Yes' then ' They reported possible misconduct involving a student or minor: HR must review before any offer.' else '' end, false);
  if p_responses->>'misconduct' = 'Yes' then
    perform _hire_task('refflag:' || r.id, a.app_no || ': a reference reported possible misconduct',
      'A reference answered yes to the misconduct question. Review it, and check the Do Not Hire Registry and SBEC records before going further (TEC 22A).',
      current_date + 1, array[(select head_person from org_units where id = 'human_resources'), j.requested_by], 'people.reference.flagged', jsonb_build_object('application', a.id));
  end if;
  return jsonb_build_object('allowed', true);
end $$;

select _hand_functions_to_app();
alter function _hire_orgs(text) owner to postgres;
alter function public_jobs(text, text, text, text, text, int, int) owner to postgres;
alter function public_job(text, text) owner to postgres;
alter function public_districts() owner to postgres;
alter function public_reference_form(uuid) owner to postgres;
alter function public_submit_reference(uuid, jsonb, boolean) owner to postgres;
alter function my_applications() owner to postgres;
grant execute on function public_jobs(text, text, text, text, text, int, int), public_job(text, text), public_districts(),
  public_reference_form(uuid), public_submit_reference(uuid, jsonb, boolean) to anon, authenticated;
grant execute on all functions in schema public to k12_app, service_role;
