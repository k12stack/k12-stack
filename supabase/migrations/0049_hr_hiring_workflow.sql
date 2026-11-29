-- Applied to the dev project on 2026-11-28 as migration 20261128231319_hr_hiring_workflow.

-- ===========================================================================
-- Brand kit and templates: every district starts with a set, edited by HR until the Communications Stack owns them
-- ===========================================================================
create or replace function ensure_hiring_defaults() returns jsonb
language plpgsql security definer set search_path = public as $$
declare o organizations; n int := 0;
begin
  if current_org() is null then return jsonb_build_object('allowed', false, 'reason', 'No organization.'); end if;
  select * into o from organizations where id = current_org();
  insert into brand_kits (display_name, tagline, about, signer_name, signer_title)
  values (_hire_strip(o.name), 'Teach, lead and serve where it matters.',
    _hire_strip(o.name) || ' serves its community''s students and families. We hire people who put students first.', 'Human Resources', 'Human Resources Department')
  on conflict (org_id) do nothing;
  insert into doc_templates (key, name, kind, subject, body)
  select t.key, t.name, t.kind, t.subject, t.body from (values
    ('application_received', 'Application received', 'Email', 'We received your application for {{job.title}}',
     'Dear {{candidate.first_name}},' || E'\n\n' || 'Thank you for applying for {{job.title}} ({{job.no}}) at {{district.name}}. We received your application on {{application.date}}. You can follow its status any time under My applications.' || E'\n\n' || 'If your qualifications match the position, the hiring team will contact you about next steps.' || E'\n\n' || '{{signature}}'),
    ('interview_invite', 'Interview invitation', 'Email', 'Interview for {{job.title}} on {{interview.date}}',
     'Dear {{candidate.first_name}},' || E'\n\n' || 'We would like to interview you for {{job.title}} at {{campus}}.' || E'\n\n' || 'When: {{interview.when}}' || E'\n' || 'Where: {{interview.where}}' || E'\n' || 'Format: {{interview.mode}}' || E'\n\n' || 'Please reply to confirm, or tell us if you need a different time or an accommodation for the interview.' || E'\n\n' || '{{signature}}'),
    ('reference_request', 'Reference request', 'Email', 'Reference for {{candidate.name}}, {{job.title}}',
     'Dear {{reference.name}},' || E'\n\n' || '{{candidate.name}} has applied for {{job.title}} at {{district.name}} and listed you as a reference. Texas law asks schools to check with former employers before hiring (TEC 22A.055); the candidate has consented to the release of their employment records.' || E'\n\n' || 'The questions take about five minutes: {{reference.link}}' || E'\n\n' || 'Thank you for helping us keep students safe and hire well.' || E'\n\n' || '{{signature}}'),
    ('not_selected', 'Not selected', 'Email', 'Your application for {{job.title}}',
     'Dear {{candidate.first_name}},' || E'\n\n' || 'Thank you for your interest in {{job.title}} at {{district.name}}. After careful review, we have selected another candidate for this position.' || E'\n\n' || 'Your profile stays on K12 Stack, so applying to other openings takes only a few minutes. We encourage you to apply again.' || E'\n\n' || '{{signature}}'),
    ('offer_letter', 'Offer letter', 'Letter', 'Offer of employment: {{job.title}}',
     '{{today}}' || E'\n\n' || 'Dear {{candidate.name}},' || E'\n\n' || 'On behalf of {{district.name}}, I am pleased to offer you the position of {{job.title}} at {{campus}}, beginning {{offer.start}}, at an annual salary of {{offer.salary}}, subject to board approval where required.' || E'\n\n' || 'This offer is contingent on a cleared fingerprint-based criminal history check (TEC 22.0833), a check of the Do Not Hire Registry (TEC 22A), verification of any required certification (TEC 21.003), the notarized or sworn pre-employment affidavit (TEC 22A.055), and proof of eligibility to work in the United States (Form I-9).' || E'\n\n' || 'Please accept or decline this offer under My applications by {{offer.respond_by}}.' || E'\n\n' || 'Welcome to the team.' || E'\n\n' || '{{signature}}'),
    ('posting_flyer', 'Job flyer', 'Letter', '{{job.title}} at {{district.name}}',
     '{{district.name}} is hiring' || E'\n\n' || '{{job.title}}' || E'\n' || '{{campus}} · {{job.type}} · {{job.pay}}' || E'\n\n' || '{{job.summary}}' || E'\n\n' || 'Apply at {{job.link}}' || E'\n' || 'Job number {{job.no}}')
  ) as t(key, name, kind, subject, body)
  on conflict (org_id, key) do nothing;
  get diagnostics n = row_count;
  return jsonb_build_object('allowed', true, 'templates_added', n);
end $$;

create or replace function save_brand_kit(p jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb;
begin
  a := authorize('people.brand.manage', 'human_resources', null, null);
  if not (a ->> 'allowed')::boolean then return a; end if;
  perform ensure_hiring_defaults();
  if coalesce(p->>'primary_color', '#1F4E79') !~ '^#[0-9A-Fa-f]{6}$' or coalesce(p->>'accent_color', '#C8102E') !~ '^#[0-9A-Fa-f]{6}$' then
    return refuse('people.brand.manage', 'Colors are six-digit hex codes, like #1F4E79.', null);
  end if;
  if length(coalesce(p->>'logo', '')) > 300000 then return refuse('people.brand.manage', 'The logo is too large. Use an image under 200 KB.', null); end if;
  update brand_kits set display_name = nullif(trim(p->>'display_name'), ''), tagline = nullif(trim(p->>'tagline'), ''), about = nullif(trim(p->>'about'), ''),
    logo = case when p ? 'logo' then nullif(p->>'logo', '') else logo end,
    primary_color = coalesce(nullif(p->>'primary_color', ''), primary_color), accent_color = coalesce(nullif(p->>'accent_color', ''), accent_color),
    city = nullif(trim(p->>'city'), ''), state = coalesce(nullif(upper(trim(p->>'state')), ''), 'TX'), region = nullif(trim(p->>'region'), ''),
    website = nullif(trim(p->>'website'), ''), phone = nullif(trim(p->>'phone'), ''), address = nullif(trim(p->>'address'), ''),
    signer_name = nullif(trim(p->>'signer_name'), ''), signer_title = nullif(trim(p->>'signer_title'), ''), email_signature = nullif(trim(p->>'email_signature'), ''),
    updated_by = current_person_id(), updated_at = now()
  where org_id = current_org();
  return a;
end $$;

create or replace function save_doc_template(p_key text, p_name text, p_kind text, p_subject text, p_body text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb;
begin
  a := authorize('people.brand.manage', 'human_resources', null, null);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if coalesce(trim(p_key), '') !~ '^[a-z][a-z0-9_]{1,40}$' then return refuse('people.brand.manage', 'A template key is lowercase letters, numbers and underscores.', null); end if;
  if coalesce(trim(p_name), '') = '' or coalesce(trim(p_body), '') = '' then return refuse('people.brand.manage', 'Name the template and write its text.', null); end if;
  insert into doc_templates (key, name, kind, subject, body, updated_by) values (p_key, trim(p_name), coalesce(p_kind, 'Email'), nullif(trim(p_subject), ''), p_body, current_person_id())
  on conflict (org_id, key) do update set name = excluded.name, kind = excluded.kind, subject = excluded.subject, body = excluded.body,
    updated_by = excluded.updated_by, updated_at = now();
  return a;
end $$;

-- ===========================================================================
-- Job descriptions and position control
-- ===========================================================================
create or replace function save_job_description(p_id uuid, p jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; jd job_descriptions; nid uuid;
begin
  a := authorize('people.job.manage', 'human_resources', null, null);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if coalesce(trim(p->>'code'), '') = '' or coalesce(trim(p->>'title'), '') = '' then return refuse('people.job.manage', 'A job description needs a code and a title.', null); end if;
  if coalesce(trim(p->>'duties'), '') = '' or coalesce(trim(p->>'qualifications'), '') = '' then
    return refuse('people.job.manage', 'Write the essential duties and the qualifications; they decide who can be hired (and the ADA''s essential functions).', null);
  end if;
  if nullif(p->>'credential_type', '') is not null and not exists (select 1 from credential_types where id = p->>'credential_type') then
    return refuse('people.job.manage', 'Pick a certificate from Credentials.', null);
  end if;
  if p_id is null then
    insert into job_descriptions (code, title, category, department_id, summary, duties, qualifications, credential_type, physical, flsa, pay_grade, work_days, reports_to, created_by)
    values (upper(trim(p->>'code')), trim(p->>'title'), coalesce(nullif(p->>'category', ''), 'Teaching'), nullif(p->>'department_id', ''), nullif(trim(p->>'summary'), ''),
      trim(p->>'duties'), trim(p->>'qualifications'), nullif(p->>'credential_type', ''), nullif(trim(p->>'physical'), ''), coalesce(nullif(p->>'flsa', ''), 'Exempt'),
      nullif(trim(p->>'pay_grade'), ''), nullif(p->>'work_days', '')::int, nullif(trim(p->>'reports_to'), ''), current_person_id())
    returning id into nid;
  else
    select * into jd from job_descriptions where id = p_id;
    if jd.id is null then return refuse('people.job.manage', 'No such job description.', null); end if;
    update job_descriptions set code = upper(trim(p->>'code')), title = trim(p->>'title'), category = coalesce(nullif(p->>'category', ''), category),
      department_id = nullif(p->>'department_id', ''), summary = nullif(trim(p->>'summary'), ''), duties = trim(p->>'duties'), qualifications = trim(p->>'qualifications'),
      credential_type = nullif(p->>'credential_type', ''), physical = nullif(trim(p->>'physical'), ''), flsa = coalesce(nullif(p->>'flsa', ''), flsa),
      pay_grade = nullif(trim(p->>'pay_grade'), ''), work_days = nullif(p->>'work_days', '')::int, reports_to = nullif(trim(p->>'reports_to'), ''),
      status = 'Draft', version = case when jd.status = 'Approved' then jd.version + 1 else jd.version end, approved_by = null, approved_on = null, updated_at = now()
    where id = p_id;
    nid := p_id;
  end if;
  return a || jsonb_build_object('id', nid, 'note', 'Saved as a draft. A Manager approves it before it is posted.');
exception when unique_violation then
  return refuse('people.job.manage', 'Another job description already uses that code.', null);
end $$;

create or replace function approve_job_description(p_id uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; jd job_descriptions;
begin
  select * into jd from job_descriptions where id = p_id;
  if jd.id is null then return jsonb_build_object('allowed', false, 'reason', 'No such job description.'); end if;
  a := authorize('people.posting.approve', 'human_resources', null, array[jd.created_by]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  update job_descriptions set status = 'Approved', approved_by = current_person_id(), approved_on = current_date, updated_at = now() where id = p_id;
  return a;
end $$;

create or replace function link_job_description(p_position_code text, p_job_description uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb;
begin
  a := authorize('people.job.manage', 'human_resources', null, null);
  if not (a ->> 'allowed')::boolean then return a; end if;
  update positions set job_description = p_job_description where code = p_position_code;
  if not found then return refuse('people.job.manage', 'No position ' || p_position_code || '.', null); end if;
  return a;
end $$;

-- ===========================================================================
-- Postings: HR drafts, a Manager approves (never their own), then it is listed
-- ===========================================================================
create or replace function save_posting(p_id uuid, p jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; pos positions; jd job_descriptions; j job_postings; nid uuid; no text; qs jsonb := coalesce(p->'questions', '[]'); att text[];
begin
  a := authorize('people.job.manage', 'human_resources', null, null);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_id is not null then
    select * into j from job_postings where id = p_id;
    if j.id is null then return refuse('people.job.manage', 'No such posting.', null); end if;
    if j.status not in ('Draft', 'Pending approval', 'Open') then return refuse('people.job.manage', 'This posting is ' || lower(j.status) || '. Copy it to post again.', j.job_no); end if;
  end if;
  -- position control: a posting fills a budgeted vacancy, and one vacancy is posted once
  if nullif(p->>'position_code', '') is not null then
    select * into pos from positions where code = upper(trim(p->>'position_code'));
    if pos.id is null then return refuse('people.job.manage', 'No position ' || (p->>'position_code') || '. Add it in Positions first.', null); end if;
    if pos.status <> 'Vacant' then return refuse('people.job.manage', format('Position %s is %s. Only a vacant, budgeted position can be posted.', pos.code, lower(pos.status)), pos.code); end if;
    if exists (select 1 from job_postings x where x.position = pos.id and x.status in ('Draft', 'Pending approval', 'Open') and x.id is distinct from p_id) then
      return refuse('people.job.manage', format('Position %s is already on an open posting.', pos.code), pos.code);
    end if;
  elsif coalesce(p->>'category', '') not in ('Substitute') and coalesce((p->>'pool')::boolean, false) is not true then
    return refuse('people.job.manage', 'Pick the vacant position this posting fills, or mark it as a pool (substitutes, a hiring pool for next year).', null);
  end if;
  select * into jd from job_descriptions where id = coalesce(nullif(p->>'job_description', '')::uuid, pos.job_description);
  if coalesce(trim(coalesce(nullif(p->>'title', ''), pos.title, jd.title)), '') = '' then return refuse('people.job.manage', 'Give the posting a title.', null); end if;
  if coalesce(p->>'visibility', 'Both') not in ('External', 'Internal', 'Both') or coalesce(p->>'listing', 'Global') not in ('Global', 'Local') then
    return refuse('people.job.manage', 'Pick who can apply (internal, external or both) and where it is listed (global or local).', null);
  end if;
  if nullif(p->>'salary_min', '')::numeric > nullif(p->>'salary_max', '')::numeric then return refuse('people.job.manage', 'The salary range runs low to high.', null); end if;
  if nullif(p->>'closes_on', '')::date < coalesce(nullif(p->>'opens_on', '')::date, current_date) then return refuse('people.job.manage', 'The closing date is before the opening date.', null); end if;
  if jsonb_typeof(qs) <> 'array' then return refuse('people.job.manage', 'Screening questions are a list.', null); end if;
  select coalesce(array_agg(x), '{Resume}') into att from jsonb_array_elements_text(coalesce(p->'attachments', '["Resume"]')) x
   where x in ('Resume', 'Letter of intent', 'Certificate', 'Transcript', 'Other');
  -- give each screening question a stable id
  select coalesce(jsonb_agg(case when x ? 'id' then x else x || jsonb_build_object('id', 'q' || n) end), '[]') into qs
    from jsonb_array_elements(qs) with ordinality t(x, n) where coalesce(trim(x->>'q'), '') <> '';
  if p_id is null then
    no := _hire_no('job');
    insert into job_postings (job_no, position, job_description, title, category, campus, department_id, openings, fte, employment_type, school_year, start_date,
      pay_grade, salary_min, salary_max, salary_note, visibility, listing, opens_on, closes_on, hiring_manager, summary, duties, qualifications, certification,
      attachments, questions, interview_guide, requested_by)
    values (no, pos.id, jd.id, trim(coalesce(nullif(p->>'title', ''), pos.title, jd.title)), coalesce(nullif(p->>'category', ''), jd.category, 'Teaching'),
      coalesce(nullif(p->>'campus', '')::uuid, pos.campus), coalesce(nullif(p->>'department_id', ''), pos.department_id, jd.department_id),
      case when pos.id is null then greatest(coalesce(nullif(p->>'openings', '')::int, 1), 1) else 1 end, coalesce(nullif(p->>'fte', '')::numeric, pos.fte, 1),
      coalesce(nullif(p->>'employment_type', ''), 'Full time'), nullif(p->>'school_year', ''), nullif(p->>'start_date', '')::date,
      coalesce(nullif(p->>'pay_grade', ''), pos.pay_grade, jd.pay_grade), nullif(p->>'salary_min', '')::numeric, nullif(p->>'salary_max', '')::numeric, nullif(trim(p->>'salary_note'), ''),
      coalesce(nullif(p->>'visibility', ''), 'Both'), coalesce(nullif(p->>'listing', ''), 'Global'), coalesce(nullif(p->>'opens_on', '')::date, current_date), nullif(p->>'closes_on', '')::date,
      coalesce(nullif(p->>'hiring_manager', '')::uuid, (select a2.person from position_assignments a2 where a2.position = pos.reports_to and (a2.ends is null or a2.ends >= current_date) limit 1)),
      coalesce(nullif(trim(p->>'summary'), ''), jd.summary), coalesce(nullif(trim(p->>'duties'), ''), jd.duties), coalesce(nullif(trim(p->>'qualifications'), ''), jd.qualifications),
      coalesce(nullif(trim(p->>'certification'), ''), (select name from credential_types where id = coalesce(pos.credential_type, jd.credential_type))),
      att, qs, coalesce(p->'interview_guide', '[]'), current_person_id())
    returning id, job_no into nid, no;
  else
    update job_postings set title = coalesce(nullif(trim(p->>'title'), ''), title), category = coalesce(nullif(p->>'category', ''), category),
      position = coalesce(pos.id, position), job_description = coalesce(jd.id, job_description),
      campus = coalesce(nullif(p->>'campus', '')::uuid, campus), department_id = coalesce(nullif(p->>'department_id', ''), department_id),
      openings = case when position is null then greatest(coalesce(nullif(p->>'openings', '')::int, openings), 1) else 1 end,
      fte = coalesce(nullif(p->>'fte', '')::numeric, fte), employment_type = coalesce(nullif(p->>'employment_type', ''), employment_type),
      school_year = nullif(p->>'school_year', ''), start_date = nullif(p->>'start_date', '')::date, pay_grade = coalesce(nullif(p->>'pay_grade', ''), pay_grade),
      salary_min = nullif(p->>'salary_min', '')::numeric, salary_max = nullif(p->>'salary_max', '')::numeric, salary_note = nullif(trim(p->>'salary_note'), ''),
      visibility = coalesce(nullif(p->>'visibility', ''), visibility), listing = coalesce(nullif(p->>'listing', ''), listing),
      opens_on = coalesce(nullif(p->>'opens_on', '')::date, opens_on), closes_on = nullif(p->>'closes_on', '')::date,
      hiring_manager = coalesce(nullif(p->>'hiring_manager', '')::uuid, hiring_manager), summary = nullif(trim(p->>'summary'), ''), duties = nullif(trim(p->>'duties'), ''),
      qualifications = nullif(trim(p->>'qualifications'), ''), certification = nullif(trim(p->>'certification'), ''), attachments = att, questions = qs,
      interview_guide = coalesce(p->'interview_guide', interview_guide), updated_at = now()
    where id = p_id returning id, job_no into nid, no;
  end if;
  return a || jsonb_build_object('id', nid, 'job_no', no);
end $$;

create or replace function submit_posting(p_id uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; j job_postings;
begin
  a := authorize('people.job.manage', 'human_resources', null, null);
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into j from job_postings where id = p_id;
  if j.id is null or j.status <> 'Draft' then return refuse('people.job.manage', 'Only a draft goes for approval.', null); end if;
  if j.hiring_manager is null then return refuse('people.job.manage', 'Name the hiring manager first; applications go to them for review.', j.job_no); end if;
  if coalesce(trim(j.summary), '') = '' or coalesce(trim(j.qualifications), '') = '' then
    return refuse('people.job.manage', 'Describe the job and its qualifications; candidates read these first.', j.job_no);
  end if;
  update job_postings set status = 'Pending approval', updated_at = now() where id = p_id;
  perform _hire_task('approve:' || p_id, j.job_no || ': approve the posting for ' || j.title,
    'Check the position, pay and description in Human Resources › Hiring, then approve it to post. You can''t approve a posting you requested.',
    current_date + 2, array[(select head_person from org_units where id = 'human_resources'), (select head_person from org_units where id = 'chro')],
    'people.posting.submitted', jsonb_build_object('posting', p_id));
  return a;
end $$;

create or replace function approve_posting(p_id uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; j job_postings;
begin
  select * into j from job_postings where id = p_id;
  if j.id is null or j.status <> 'Pending approval' then return jsonb_build_object('allowed', false, 'reason', 'Only a posting waiting for approval can be approved.'); end if;
  a := authorize('people.posting.approve', 'human_resources', null, array[j.requested_by]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if j.position is not null and (select status from positions where id = j.position) <> 'Vacant' then
    return refuse('people.posting.approve', 'The position is no longer vacant.', j.job_no);
  end if;
  update job_postings set status = 'Open', approved_by = current_person_id(), approved_at = now(), updated_at = now() where id = p_id;
  perform _publish('people.posting.opened', jsonb_build_object('posting', p_id, 'job_no', j.job_no, 'listing', j.listing, 'visibility', j.visibility), null);
  return a || jsonb_build_object('note', case when j.visibility = 'Internal' then 'Posted for current employees.'
    when j.listing = 'Global' then 'Posted on the district page and the K12 Stack job board.' else 'Posted on the district page.' end);
end $$;

create or replace function close_posting(p_id uuid, p_status text, p_note text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; j job_postings; mind int := coalesce(hr_setting_int('hr_posting_min_days', 10), 0);
begin
  a := authorize('people.job.manage', 'human_resources', null, null);
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into j from job_postings where id = p_id;
  if j.id is null then return refuse('people.job.manage', 'No such posting.', null); end if;
  if p_status not in ('Closed', 'Cancelled', 'Filled', 'Open') then return refuse('people.job.manage', 'Close, cancel, reopen or mark it filled.', j.job_no); end if;
  if p_status = 'Closed' and j.status = 'Open' and j.visibility <> 'Internal' and current_date < j.opens_on + mind then
    return refuse('people.job.manage', format('External postings stay up at least %s days (until %s).', mind, to_char(j.opens_on + mind, 'FMMon FMDD')), j.job_no);
  end if;
  if p_status = 'Open' and j.status not in ('Closed') then return refuse('people.job.manage', 'Only a closed posting can be reopened.', j.job_no); end if;
  update job_postings set status = p_status, closed_at = case when p_status = 'Open' then null else now() end,
    closes_on = case when p_status = 'Open' then null else closes_on end, updated_at = now() where id = p_id;
  if p_status in ('Cancelled', 'Filled') then
    update applications set status = 'Not selected', updated_at = now() where posting = p_id and status not in ('Hired', 'Not selected', 'Withdrawn', 'Offer');
  end if;
  return a;
end $$;

-- ===========================================================================
-- Applications: HR screens, the hiring manager reviews, interviews and references, then an offer and the hire
-- ===========================================================================
create or replace function _hire_app(p_id uuid) returns applications language sql stable security definer set search_path = public as $$
  select * from applications where id = p_id
$$;

create or replace function move_application(p_id uuid, p_status text, p_note text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare ap applications := _hire_app(p_id); j job_postings; acc text; a jsonb; refs_ok int; refs_need int; ivw boolean;
begin
  if ap.id is null then return jsonb_build_object('allowed', false, 'reason', 'No such application.'); end if;
  select * into j from job_postings where id = ap.posting;
  acc := hiring_access(p_id);
  if acc is null or acc = 'panel' then return refuse('people.application.screen', 'Only HR or the hiring manager moves an application.', ap.app_no); end if;
  if ap.status in ('Hired', 'Withdrawn') then return refuse('people.application.screen', 'This application is closed.', ap.app_no); end if;
  if p_status not in ('HR screening', 'Manager review', 'Interview', 'References', 'Recommended', 'Not selected', 'Submitted') then
    return refuse('people.application.screen', 'Offers and hires have their own steps.', ap.app_no);
  end if;
  if p_status in ('HR screening', 'Manager review', 'Submitted') and acc <> 'hr' then
    return refuse('people.application.screen', 'HR screens applications and sends them to the hiring manager.', ap.app_no);
  end if;
  if acc = 'hr' then
    a := authorize('people.application.screen', 'human_resources', null, null);
    if not (a ->> 'allowed')::boolean then return a; end if;
  end if;
  if p_status = 'Manager review' then
    if ap.meets_minimum is distinct from true then return refuse('people.application.screen', 'Mark whether the applicant meets the minimum qualifications first.', ap.app_no); end if;
    if exists (select 1 from application_affidavits f where f.application = p_id and f.any_yes and f.reviewed_at is null) then
      return refuse('people.application.screen', 'The affidavit has a yes answer. HR reviews it before the hiring manager sees the application.', ap.app_no);
    end if;
  end if;
  if p_status = 'Recommended' then
    refs_need := least(coalesce(hr_setting_int('hr_min_references', 3), 3), (select count(*) from application_references r where r.application = p_id)::int);
    select count(*) into refs_ok from application_references r where r.application = p_id and r.status = 'Received';
    if refs_ok < refs_need then return refuse('people.application.screen', format('Check references first: %s of %s received.', refs_ok, refs_need), ap.app_no); end if;
    select exists (select 1 from interviews i where i.application = p_id and i.status = 'Completed') into ivw;
    if not ivw then return refuse('people.application.screen', 'Complete an interview before recommending.', ap.app_no); end if;
  end if;
  if p_status = 'Not selected' and coalesce(trim(p_note), '') = '' then return refuse('people.application.screen', 'Say why, for the record (it isn''t shown to the candidate).', ap.app_no); end if;
  update applications set status = p_status, assigned_to = case when p_status = 'Manager review' then coalesce(j.hiring_manager, assigned_to) else assigned_to end,
    decision_note = case when p_status = 'Not selected' then trim(p_note) else decision_note end, updated_at = now() where id = p_id;
  perform _hire_event(p_id, 'Status', p_status || coalesce(': ' || nullif(trim(p_note), ''), ''), false);
  if p_status <> ap.status and _hire_candidate_status(p_status) <> _hire_candidate_status(ap.status) then
    perform _hire_event(p_id, 'Status', 'Status: ' || _hire_candidate_status(p_status) || '.', true);
  end if;
  if p_status = 'Manager review' and j.hiring_manager is not null then
    perform _hire_task('review:' || j.id || ':' || current_date, j.job_no || ': applicants ready for your review',
      'HR checked minimum qualifications and certification. Open Human Resources › My hiring to review, schedule interviews and check references.',
      current_date + 5, array[j.hiring_manager], 'people.application.routed', jsonb_build_object('posting', j.id));
  end if;
  return jsonb_build_object('allowed', true);
end $$;

create or replace function screen_application(p_id uuid, p_meets boolean, p_rating int default null, p_note text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare ap applications := _hire_app(p_id); acc text := hiring_access(p_id);
begin
  if ap.id is null then return jsonb_build_object('allowed', false, 'reason', 'No such application.'); end if;
  if acc not in ('hr', 'manager') then return refuse('people.application.screen', 'Only HR or the hiring manager rates an application.', ap.app_no); end if;
  if p_meets is not null and acc <> 'hr' then return refuse('people.application.screen', 'HR decides minimum qualifications.', ap.app_no); end if;
  if p_rating is not null and p_rating not between 1 and 5 then return refuse('people.application.screen', 'Rate from 1 to 5.', ap.app_no); end if;
  update applications set meets_minimum = coalesce(p_meets, meets_minimum), rating = coalesce(p_rating, rating),
    status = case when status = 'Submitted' and acc = 'hr' then 'HR screening' else status end, updated_at = now() where id = p_id;
  perform _hire_event(p_id, 'Note', concat_ws(' ', case when p_meets then 'Meets minimum qualifications.' when p_meets = false then 'Does not meet minimum qualifications.' end,
    case when p_rating is not null then 'Rated ' || p_rating || ' of 5.' end, nullif(trim(p_note), '')), false);
  return jsonb_build_object('allowed', true);
end $$;

create or replace function add_application_note(p_id uuid, p_body text) returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  if hiring_access(p_id) is null then return jsonb_build_object('allowed', false, 'reason', 'You don''t have this application.'); end if;
  if coalesce(trim(p_body), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'Write the note.'); end if;
  perform _hire_event(p_id, 'Note', trim(p_body), false);
  return jsonb_build_object('allowed', true);
end $$;

create or replace function review_affidavit(p_id uuid, p_note text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb;
begin
  a := authorize('people.application.screen', 'human_resources', null, null);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if not hr_staff() then return refuse('people.application.screen', 'Only HR reviews the affidavit.', null); end if;
  if coalesce(trim(p_note), '') = '' then return refuse('people.application.screen', 'Record what you reviewed and decided.', null); end if;
  update application_affidavits set reviewed_by = current_person_id(), reviewed_at = now() where application = p_id;
  if not found then return refuse('people.application.screen', 'No affidavit on this application.', null); end if;
  perform _hire_event(p_id, 'Note', 'Affidavit reviewed by HR.', false);
  return a;
end $$;

-- References: request by link, or record a phone check
create or replace function request_reference(p_id uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare r application_references;
begin
  select * into r from application_references where id = p_id;
  if r.id is null or hiring_access(r.application) not in ('hr', 'manager') then return jsonb_build_object('allowed', false, 'reason', 'No such reference.'); end if;
  if r.status = 'Received' then return jsonb_build_object('allowed', false, 'reason', 'This reference already answered.'); end if;
  update application_references set status = 'Requested', requested_at = now() where id = p_id;
  perform _hire_event(r.application, 'Reference', 'Reference requested from ' || r.name || '.', false);
  return jsonb_build_object('allowed', true, 'token', r.token, 'email', r.email);
end $$;

create or replace function record_reference(p_id uuid, p_status text, p_rating int, p_notes text, p_misconduct text default 'No') returns jsonb
language plpgsql security definer set search_path = public as $$
declare r application_references;
begin
  select * into r from application_references where id = p_id;
  if r.id is null or hiring_access(r.application) not in ('hr', 'manager') then return jsonb_build_object('allowed', false, 'reason', 'No such reference.'); end if;
  if p_status not in ('Received', 'Declined', 'Unable to reach') then return jsonb_build_object('allowed', false, 'reason', 'Received, declined or unable to reach.'); end if;
  if p_status = 'Received' and (coalesce(trim(p_notes), '') = '' or p_misconduct is null) then
    return jsonb_build_object('allowed', false, 'reason', 'Write what the reference said, and ask the misconduct question.');
  end if;
  update application_references set status = p_status, received_at = now(), rating = p_rating, notes = nullif(trim(p_notes), ''), checked_by = current_person_id(),
    responses = coalesce(responses, '{}') || jsonb_build_object('misconduct', p_misconduct, 'by_phone', true) where id = p_id;
  perform _hire_event(r.application, 'Reference', r.name || ': ' || lower(p_status) || coalesce(' (rated ' || p_rating || ' of 5)', '') || '.'
    || case when p_misconduct = 'Yes' then ' Reported possible misconduct involving a student or minor; HR must review.' else '' end, false);
  return jsonb_build_object('allowed', true);
end $$;

create or replace function add_reference(p_application uuid, p jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare nid uuid;
begin
  if hiring_access(p_application) not in ('hr', 'manager') then return jsonb_build_object('allowed', false, 'reason', 'You don''t have this application.'); end if;
  if coalesce(trim(p->>'name'), '') = '' or (coalesce(trim(p->>'email'), '') = '' and coalesce(trim(p->>'phone'), '') = '') then
    return jsonb_build_object('allowed', false, 'reason', 'A reference needs a name and an email or phone.');
  end if;
  insert into application_references (application, name, title, organization, relationship, email, phone, supervisor)
  values (p_application, trim(p->>'name'), nullif(trim(p->>'title'), ''), nullif(trim(p->>'organization'), ''), nullif(trim(p->>'relationship'), ''),
    nullif(lower(trim(p->>'email')), ''), nullif(trim(p->>'phone'), ''), coalesce((p->>'supervisor')::boolean, false)) returning id into nid;
  perform _hire_event(p_application, 'Reference', 'Reference added: ' || trim(p->>'name') || '.', false);
  return jsonb_build_object('allowed', true, 'id', nid);
end $$;

-- Interviews, a panel, and the same questions for every candidate
create or replace function schedule_interview(p_application uuid, p_starts timestamptz, p_minutes int, p_mode text, p_location text, p_link text, p_panel uuid[])
returns jsonb language plpgsql security definer set search_path = public as $$
declare ap applications := _hire_app(p_application); j job_postings; iid uuid; who uuid;
begin
  if ap.id is null or hiring_access(p_application) not in ('hr', 'manager') then return jsonb_build_object('allowed', false, 'reason', 'Only HR or the hiring manager schedules interviews.'); end if;
  if ap.status in ('Hired', 'Not selected', 'Withdrawn') then return jsonb_build_object('allowed', false, 'reason', 'This application is closed.'); end if;
  if p_starts is null or p_starts < now() - interval '1 day' then return jsonb_build_object('allowed', false, 'reason', 'Pick a date and time.'); end if;
  if p_mode not in ('In person', 'Video', 'Phone') then return jsonb_build_object('allowed', false, 'reason', 'In person, video or phone.'); end if;
  if p_mode = 'In person' and coalesce(trim(p_location), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'Say where the interview is.'); end if;
  if p_mode = 'Video' and coalesce(trim(p_link), '') !~ '^https://' then return jsonb_build_object('allowed', false, 'reason', 'Add the video meeting link (https://...).'); end if;
  if coalesce(array_length(p_panel, 1), 0) = 0 then return jsonb_build_object('allowed', false, 'reason', 'Add at least one interviewer.'); end if;
  if ap.person is not null and ap.person = any(p_panel) then return jsonb_build_object('allowed', false, 'reason', 'The candidate can''t sit on their own panel.'); end if;
  select * into j from job_postings where id = ap.posting;
  insert into interviews (application, starts_at, minutes, mode, location, link, panel, questions, created_by)
  values (p_application, p_starts, coalesce(p_minutes, 30), p_mode, nullif(trim(p_location), ''), nullif(trim(p_link), ''), p_panel, j.interview_guide, current_person_id())
  returning id into iid;
  update applications set status = case when status in ('Submitted', 'HR screening', 'Manager review') then 'Interview' else status end, updated_at = now() where id = p_application;
  perform _hire_event(p_application, 'Interview', format('Interview scheduled: %s, %s%s.', to_char(p_starts at time zone 'America/Chicago', 'FMDay, FMMonth FMDD at FMHH12:MI AM'),
    lower(p_mode), coalesce(', ' || nullif(trim(p_location), ''), '')), true);
  foreach who in array p_panel loop
    perform _hire_task('panel:' || iid || ':' || who, ap.app_no || ': interview for ' || j.title || ' ' || to_char(p_starts at time zone 'America/Chicago', 'FMMon FMDD FMHH12:MI AM'),
      'Use the interview guide in Human Resources › My hiring and submit your scores after the interview. Ask every candidate the same questions.',
      (p_starts at time zone 'America/Chicago')::date, array[who], 'people.interview.scheduled', jsonb_build_object('interview', iid));
  end loop;
  return jsonb_build_object('allowed', true, 'id', iid);
end $$;

create or replace function update_interview(p_id uuid, p_status text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare i interviews;
begin
  select * into i from interviews where id = p_id;
  if i.id is null or hiring_access(i.application) not in ('hr', 'manager') then return jsonb_build_object('allowed', false, 'reason', 'No such interview.'); end if;
  if p_status not in ('Completed', 'Cancelled', 'No show', 'Scheduled') then return jsonb_build_object('allowed', false, 'reason', 'Completed, cancelled or no show.'); end if;
  update interviews set status = p_status where id = p_id;
  perform _hire_event(i.application, 'Interview', 'Interview ' || lower(p_status) || '.', p_status = 'Cancelled');
  return jsonb_build_object('allowed', true);
end $$;

create or replace function score_interview(p_interview uuid, p_scores jsonb, p_recommendation text, p_comments text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare i interviews; me uuid := current_person_id(); tot numeric;
begin
  select * into i from interviews where id = p_interview;
  if i.id is null then return jsonb_build_object('allowed', false, 'reason', 'No such interview.'); end if;
  if not (me = any(i.panel)) then return jsonb_build_object('allowed', false, 'reason', 'Only the interview panel scores it.'); end if;
  if p_recommendation not in ('Strongly recommend', 'Recommend', 'Do not recommend') then return jsonb_build_object('allowed', false, 'reason', 'Give your recommendation.'); end if;
  if exists (select 1 from jsonb_each_text(coalesce(p_scores, '{}')) s where s.value !~ '^[1-5]$') then return jsonb_build_object('allowed', false, 'reason', 'Score each question from 1 to 5.'); end if;
  select avg(value::numeric) into tot from jsonb_each_text(coalesce(p_scores, '{}'));
  insert into interview_scores (interview, panelist, scores, total, recommendation, comments) values (p_interview, me, coalesce(p_scores, '{}'), round(tot, 2), p_recommendation, nullif(trim(p_comments), ''))
  on conflict (interview, panelist) do update set scores = excluded.scores, total = excluded.total, recommendation = excluded.recommendation,
    comments = excluded.comments, submitted_at = now();
  if i.status = 'Scheduled' and i.starts_at <= now() then update interviews set status = 'Completed' where id = p_interview; end if;
  return jsonb_build_object('allowed', true, 'average', round(tot, 2));
end $$;

-- The offer, then the hire. The employee number comes from the district's sequence, never typed.
create or replace function make_offer(p_id uuid, p_salary numeric, p_start date, p_respond_by date, p_note text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare ap applications := _hire_app(p_id); j job_postings; a jsonb; f application_affidavits;
begin
  if ap.id is null then return jsonb_build_object('allowed', false, 'reason', 'No such application.'); end if;
  a := authorize('people.offer.make', 'human_resources', null, null);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if ap.status <> 'Recommended' then return refuse('people.offer.make', 'The hiring manager recommends a finalist first (after interviews and references).', ap.app_no); end if;
  select * into f from application_affidavits where application = p_id;
  if f.application is null then return refuse('people.offer.make', 'No pre-employment affidavit on file (TEC 22A.055).', ap.app_no); end if;
  if f.reviewed_at is null then return refuse('people.offer.make', 'HR reviews the pre-employment affidavit before an offer.', ap.app_no); end if;
  if p_salary is null or p_salary <= 0 or p_start is null or p_respond_by is null then return refuse('people.offer.make', 'Enter the salary, start date and the date to answer by.', ap.app_no); end if;
  select * into j from job_postings where id = ap.posting;
  if j.salary_max is not null and p_salary > j.salary_max then return refuse('people.offer.make', 'The offer is above the posted range. Change the posting or the offer.', ap.app_no); end if;
  update applications set status = 'Offer', offer = jsonb_build_object('salary', p_salary, 'start', p_start, 'respond_by', p_respond_by, 'note', nullif(trim(p_note), ''),
    'made_by', current_person_id(), 'made_at', now()), updated_at = now() where id = p_id;
  perform _hire_event(p_id, 'Offer', format('Offer made: %s a year starting %s. Please answer by %s.', _hire_money(p_salary), to_char(p_start, 'FMMonth FMDD, YYYY'), to_char(p_respond_by, 'FMMonth FMDD')), true);
  return a;
end $$;

create or replace function _next_employee_id() returns text language plpgsql volatile security definer set search_path = public as $$
declare pre text := coalesce((select value #>> '{}' from settings where key = 'hr_employee_number_prefix'), 'E');
  n bigint; cand text;
begin
  select (value #>> '{}')::bigint into n from settings where key = 'hr_employee_number_next' for update;
  n := coalesce(n, 10001);
  loop
    cand := pre || lpad(n::text, 5, '0');
    exit when not exists (select 1 from people where employee_id = cand);
    n := n + 1;
  end loop;
  update settings set value = to_jsonb(n + 1) where key = 'hr_employee_number_next';
  return cand;
end $$;

create or replace function hire_applicant(p_id uuid, p_starts date, p_position_code text default null, p_employment_type text default 'Full time',
  p_pay_type text default 'Salaried', p_flsa text default 'Exempt') returns jsonb
language plpgsql security definer set search_path = public as $$
declare ap applications := _hire_app(p_id); j job_postings; a jsonb; pid uuid; empno text; pos_code text; r jsonb; o organizations;
begin
  if ap.id is null then return jsonb_build_object('allowed', false, 'reason', 'No such application.'); end if;
  a := authorize('people.employee.hire', 'human_resources', null, null);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if ap.status <> 'Offer' or coalesce(ap.offer->>'response', '') <> 'Accepted' then return refuse('people.employee.hire', 'Hire after the candidate accepts the offer.', ap.app_no); end if;
  select * into j from job_postings where id = ap.posting;
  select * into o from organizations where id = current_org();
  pos_code := coalesce(nullif(upper(trim(p_position_code)), ''), (select code from positions where id = j.position));
  if pos_code is null then return refuse('people.employee.hire', 'This was a pool posting. Pick the vacant position the person fills.', ap.app_no); end if;
  -- the person: an internal candidate keeps their record; otherwise create one with the next employee number
  pid := coalesce(ap.hired_person, ap.person);
  if pid is null then
    empno := _next_employee_id();
    insert into people (full_name, title, level, email, employee_id, active, auth_user_id)
    values (ap.snapshot->>'full_name', j.title, 1, ap.snapshot->>'email', empno, true,
      case when o.kind = 'district' and not exists (select 1 from people where auth_user_id = ap.candidate) then ap.candidate end)
    returning id into pid;
    update applications set hired_person = pid where id = p_id;
    perform _hire_event(p_id, 'Note', 'Employee record created: ' || empno || '.', false);
  else
    empno := (select employee_id from people where id = pid);
  end if;
  r := hire_employee(pid, pos_code, p_starts, p_employment_type, p_pay_type, p_flsa);
  if not coalesce((r ->> 'allowed')::boolean, false) then
    return r || jsonb_build_object('employee_id', empno, 'person', pid, 'next', 'The employee record exists. Record the clearance in Clearances, then hire again.');
  end if;
  update applications set status = 'Hired', updated_at = now() where id = p_id;
  if j.position is not null or (select count(*) from applications x where x.posting = j.id and x.status = 'Hired') >= j.openings then
    update job_postings set status = 'Filled', closed_at = now(), updated_at = now() where id = j.id;
    update applications set status = 'Not selected', updated_at = now() where posting = j.id and id <> p_id and status not in ('Hired', 'Not selected', 'Withdrawn');
  end if;
  perform _hire_event(p_id, 'Status', 'Hired. Welcome! HR will send your onboarding steps.', true);
  return r || jsonb_build_object('employee_id', empno, 'person', pid);
end $$;

-- Letters and emails sent from a template are kept on the application; the candidate sees them under My applications
create or replace function log_communication(p_id uuid, p_template text, p_subject text, p_body text, p_to_candidate boolean default true) returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  if hiring_access(p_id) not in ('hr', 'manager') then return jsonb_build_object('allowed', false, 'reason', 'You don''t have this application.'); end if;
  if coalesce(trim(p_body), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'Nothing to send.'); end if;
  perform _hire_event(p_id, case when (select kind from doc_templates where key = p_template) = 'Letter' then 'Letter' else 'Email' end,
    coalesce(nullif(trim(p_subject), '') || E'\n\n', '') || trim(p_body), coalesce(p_to_candidate, true));
  return jsonb_build_object('allowed', true);
end $$;

-- Jobs open to the signed-in employee's own district (internal and both)
create or replace function internal_jobs() returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(_hire_card(j, case when o.kind = 'sandbox' then 'demo' else o.slug end, o.name, o.kind)
    || jsonb_build_object('visibility', j.visibility, 'applied', exists (select 1 from applications a where a.posting = j.id and a.candidate = auth.uid()))
    order by j.opens_on desc), '[]')
  from job_postings j join organizations o on o.id = j.org_id
  where _hire_live(j) and j.visibility in ('Internal', 'Both')
$$;

-- The nightly sweep: close postings past their date, nudge reviews that sit
create or replace function hiring_sweep() returns jsonb
language plpgsql security definer set search_path = public as $$
declare n_closed int := 0; n_nudge int := 0; r record;
begin
  if current_org() is null then return jsonb_build_object('skipped', 'no organization'); end if;
  update job_postings set status = 'Closed', closed_at = now(), updated_at = now() where status = 'Open' and closes_on < current_date;
  get diagnostics n_closed = row_count;
  for r in select j.id, j.job_no, j.title, j.hiring_manager, count(*) n from applications a join job_postings j on j.id = a.posting
            where a.status = 'Manager review' and a.updated_at < now() - interval '5 days' and j.hiring_manager is not null group by 1, 2, 3, 4 loop
    if _hire_task('nudge:' || r.id || ':' || to_char(current_date, 'IYYY-IW'), r.job_no || ': ' || r.n || ' applicant(s) waiting on your review',
      'Candidates go elsewhere when they wait. Review them in Human Resources › My hiring.', current_date + 2, array[r.hiring_manager],
      'people.application.waiting', jsonb_build_object('posting', r.id)) then n_nudge := n_nudge + 1; end if;
  end loop;
  return jsonb_build_object('closed', n_closed, 'nudged', n_nudge);
end $$;

do $$
declare def text;
begin
  select pg_get_functiondef('sweep_all_organizations()'::regprocedure) into def;
  def := replace(def, E'\r', '');
  if def is null or position('hr_relations_sweep()' in def) = 0 then raise exception 'hiring: sweep_all_organizations changed; update this migration'; end if;
  if position('hiring_sweep()' in def) = 0 then
    execute replace(def, 'hr_relations_sweep()', 'hr_relations_sweep(), ''hiring'', hiring_sweep()');
  end if;
end $$;

select _hand_functions_to_app();
grant execute on all functions in schema public to k12_app, service_role;
