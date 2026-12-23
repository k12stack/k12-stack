-- 0573: Job descriptions that keep their history (gap review rank 25). Every approved version is kept and can be compared
-- with the one before it; whoever wrote the change doesn't approve it; managers comment before it is approved; and, when the
-- district turns it on, each employee reads and signs the version of their job. Writing and approving stay where they were.
insert into settings (org_id, key, value, basis, category, label, description, value_type, owner)
select o.id, 'hr_job_description_signed', 'false', 'A district choice.', 'Human Resources', 'Employees read and sign their job description', 'When this is on, each person whose position has an approved job description gets a to-do to read it and type their name, again each time a new version is approved. It is under My job, so the Employee Stack has to be on.', 'boolean', 'department:human_resources' from organizations o on conflict do nothing;

alter table job_descriptions add column edited_by uuid references people(id) deferrable, add column editors uuid[] not null default '{}';   -- editors: everyone who wrote on it since the last approval
create table job_description_versions (
  id uuid primary key default gen_random_uuid(), job_description uuid not null references job_descriptions(id) on delete cascade deferrable, version int not null, said jsonb not null, edited_by uuid references people(id) deferrable, approved_by uuid references people(id) deferrable, approved_on date, kept_at timestamptz not null default now(), unique (job_description, version)
);
select _org_table('job_description_versions');
create table job_description_comments (id uuid primary key default gen_random_uuid(), job_description uuid not null references job_descriptions(id) on delete cascade deferrable, version int not null, person uuid not null references people(id) deferrable, body text not null check (length(trim(body)) between 1 and 4000), at timestamptz not null default now());
select _org_table('job_description_comments');
create index job_description_comments_one on job_description_comments (job_description, at);
create table job_description_signatures (
  id uuid primary key default gen_random_uuid(), person uuid not null references people(id) on delete cascade deferrable, job_description uuid not null references job_descriptions(id) on delete cascade deferrable, version int not null, typed_name text not null, sha256 text not null, signed_at timestamptz not null default now(), unique (person, job_description, version)
);
select _org_table('job_description_signatures');
create index job_description_signatures_jd on job_description_signatures (job_description, version);
select _legal_hold_guard_on('job_description_signatures');
create index positions_job_description on positions (job_description) where job_description is not null;

create function _jd_said(d job_descriptions) returns jsonb language sql immutable set search_path = public as $$
  select jsonb_strip_nulls(jsonb_build_object('Title', d.title, 'Kind of job', d.category, 'Reports to', d.reports_to, 'Pay grade', d.pay_grade, 'Days a year', d.work_days::text, 'Overtime', case d.flsa when 'Exempt' then 'Not paid overtime' else 'Paid overtime' end, 'About the job', d.summary, 'Essential duties', d.duties, 'Qualifications', d.qualifications, 'Certificate', d.credential_type, 'Physical demands', d.physical)) $$;
-- Whoever started it wrote part of the first version, and of any draft that was here before the list of writers was kept
create function _jd_writers(d job_descriptions) returns uuid[] language sql immutable set search_path = public as $$ select array_remove(d.editors || case when d.version = 1 or d.editors = '{}' then d.created_by end, null) $$;
create function _jd_kept() returns trigger language plpgsql security definer set search_path = public as $$
begin
  if new.status = 'Approved' and old.status is distinct from 'Approved' then
    insert into job_description_versions (org_id, job_description, version, said, edited_by, approved_by, approved_on) values (new.org_id, new.id, new.version, _jd_said(new), coalesce(new.edited_by, new.created_by), new.approved_by, new.approved_on)
      on conflict (job_description, version) do update set said = excluded.said, edited_by = excluded.edited_by, approved_by = excluded.approved_by, approved_on = excluded.approved_on;
  end if;
  return new;
end $$;
create trigger job_descriptions_kept after update of status on job_descriptions for each row execute function _jd_kept();
create function _jd_kept_first() returns trigger language plpgsql security definer set search_path = public as $$
begin
  if new.status = 'Approved' and coalesce(current_setting('k12.cloning', true), '') <> 'on' then insert into job_description_versions (org_id, job_description, version, said, edited_by, approved_by, approved_on) values (new.org_id, new.id, new.version, _jd_said(new), new.created_by, new.approved_by, new.approved_on) on conflict do nothing; end if;
  return new;
end $$;
create trigger job_descriptions_kept_first after insert on job_descriptions for each row execute function _jd_kept_first();
insert into job_description_versions (org_id, job_description, version, said, edited_by, approved_by, approved_on) select org_id, id, version, _jd_said(d), created_by, approved_by, approved_on from job_descriptions d where status = 'Approved';

create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception 'job descriptions: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;
select pg_temp.swap('save_job_description(uuid,jsonb)', $x$approved_by = null, approved_on = null, updated_at = now()$x$, $x$approved_by = null, approved_on = null, edited_by = current_person_id(), editors = case when jd.status = 'Draft' then array_remove(jd.editors, current_person_id()) else '{}' end || current_person_id(), updated_at = now()$x$);
select pg_temp.swap('approve_job_description(uuid)', $x$array[jd.created_by]$x$, $x$_jd_writers(jd)$x$);   -- everyone who wrote this version, not whoever wrote the first one
select pg_temp.swap('approve_job_description(uuid)', $x$  update job_descriptions set status = 'Approved'$x$, $x$  if jd.status <> 'Draft' then return refuse('people.posting.approve', 'Only a draft is approved.', jd.code); end if;
  update job_descriptions set status = 'Approved'$x$);

create function comment_job_description(p_id uuid, p_body text) returns jsonb language plpgsql security definer set search_path = public as $$
declare d job_descriptions; me uuid := current_person_id();
begin
  select * into d from job_descriptions where id = p_id;
  if d.id is null or me is null or not (hr_staff() or exists (select 1 from position_assignments x join positions p on p.id = x.position join positions q on q.reports_to = p.id where x.person = me and x.ends is null and q.job_description = p_id)) then return jsonb_build_object('allowed', false, 'reason', 'Human Resources, and people who supervise this job, comment on it.'); end if;
  if nullif(trim(p_body), '') is null or length(p_body) > 4000 then return jsonb_build_object('allowed', false, 'reason', 'Write up to 4,000 letters.'); end if;
  insert into job_description_comments (job_description, version, person, body) values (p_id, d.version, me, trim(p_body));
  return jsonb_build_object('allowed', true);
end $$;
-- Which positions it describes: one by its number, or every position with these words in its title
create function link_job_description(p_id uuid, p_find text, p_off boolean default false) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('people.job.manage', 'human_resources'); n int; f text := lower(trim(coalesce(p_find, '')));
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if length(f) < 3 or not exists (select 1 from job_descriptions where id = p_id) then return refuse('people.job.manage', 'Enter a position number, or at least three letters of its title.', p_find); end if;
  if p_off then update positions set job_description = null where org_id = current_org() and job_description = p_id and (lower(code) = f or lower(title) like '%' || replace(replace(replace(f, '\', '\\'), '%', '\%'), '_', '\_') || '%');
  else update positions set job_description = p_id where org_id = current_org() and job_description is distinct from p_id and status <> 'Closed' and case when exists (select 1 from positions where org_id = current_org() and lower(code) = f) then lower(code) = f else lower(title) like '%' || replace(replace(replace(f, '\', '\\'), '%', '\%'), '_', '\_') || '%' end; end if;
  get diagnostics n = row_count;
  if n = 0 then return refuse('people.job.manage', 'No position matches that.', p_find); end if;
  return a || jsonb_build_object('done', n, 'say', _n_words(n, 'position', 'positions') || ' changed.');
end $$;
-- The job description a person works under now
create function _my_jd(p_person uuid) returns job_description_versions language sql stable security definer set search_path = public as $$
  select v.* from position_assignments x join positions p on p.id = x.position join job_description_versions v on v.job_description = p.job_description where x.person = p_person and x.starts <= _gov_today() and (x.ends is null or x.ends >= _gov_today()) order by x.starts desc, v.version desc limit 1 $$;
create function sign_my_job_description(p_version uuid, p_name text) returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); v job_description_versions;
begin
  v := _my_jd(me);
  if me is null or v.id is null or v.id is distinct from p_version then return jsonb_build_object('allowed', false, 'reason', 'Your job description changed. Open it again.'); end if;
  if lower(regexp_replace(trim(coalesce(p_name, '')), '\s+', ' ', 'g')) <> lower(trim(regexp_replace((select full_name from people where id = me), '\s*\((synthetic|demo)\)', '', 'g'))) then return jsonb_build_object('allowed', false, 'reason', 'Type your full name.'); end if;
  insert into job_description_signatures (person, job_description, version, typed_name, sha256) values (me, v.job_description, v.version, trim(p_name), encode(sha256(convert_to(v.said::text, 'UTF8')), 'hex')) on conflict do nothing;
  return jsonb_build_object('allowed', true);
end $$;
create function _jd_blocks(p_said jsonb) returns jsonb language sql immutable set search_path = public as $$
  select coalesce(jsonb_agg(b order by o, n), '[]') from (select o, n, x b from (values (1, 'Reports to'), (2, 'Pay grade'), (3, 'Days a year'), (4, 'Overtime'), (5, 'Certificate')) z(o, k) cross join lateral (select 1 n, jsonb_build_object('k', 'p', 'x', k || ': ' || (p_said ->> k)) x where p_said ? k) y
    union all select 10 + o, n, x from (values (1, 'About the job'), (2, 'Essential duties'), (3, 'Qualifications'), (4, 'Physical demands')) z(o, k) cross join lateral (select 0 n, jsonb_build_object('k', 'h2', 'x', k) x where p_said ? k union all select w.n::int, jsonb_build_object('k', 'p', 'x', trim(w.t)) from regexp_split_to_table(p_said ->> k, '\n+') with ordinality w(t, n) where p_said ? k and trim(w.t) <> '') y) q $$;
create function job_description_paper(p_version uuid) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare v job_description_versions;
begin
  select * into v from job_description_versions where id = p_version;
  if v.id is null or current_person_id() is null then return jsonb_build_object('allowed', false, 'reason', 'No such job description.'); end if;
  return jsonb_build_object('allowed', true, 'title', v.said ->> 'Title', 'made_at', now(), 'blocks', _paper('h1', v.said ->> 'Title') || _jd_blocks(v.said), 'foot', format('Version %s, approved %s.', v.version, coalesce(_gc_day(v.approved_on), 'before versions were kept')));
end $$;
-- What changed, in the order a reader wants it: each part that differs, as it was and as it is
create function _jd_changes(p_was jsonb, p_now jsonb) returns jsonb language sql immutable set search_path = public as $$
  select jsonb_agg(jsonb_build_object('title', k, 'detail', 'Was: ' || coalesce(p_was ->> k, 'nothing') || E'\nNow: ' || coalesce(p_now ->> k, 'nothing')) order by o)
    from unnest(array['Title', 'Kind of job', 'Reports to', 'Pay grade', 'Days a year', 'Overtime', 'About the job', 'Essential duties', 'Qualifications', 'Certificate', 'Physical demands']) with ordinality z(k, o) where p_was ->> k is distinct from p_now ->> k $$;

create function _jd_fields(d job_descriptions) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_array(_gc_f('code', 'Code', 'text', true, d.code, '{"arg":"p.code"}'), _gc_f('title', 'Title', 'text', true, d.title, '{"arg":"p.title"}'), _gc_f('category', 'Kind of job', 'choice', false, coalesce(d.category, 'Teaching'), jsonb_build_object('arg', 'p.category', 'options', _gc_words(array['Teaching', 'Special education', 'Campus leadership', 'Central office', 'Professional support', 'Paraprofessional', 'Auxiliary', 'Transportation', 'Substitute', 'Athletics and coaching', 'Other']))),
    _gc_f('summary', 'About the job', 'long', false, d.summary, '{"arg":"p.summary"}'), _gc_f('duties', 'Essential duties', 'long', true, d.duties, '{"arg":"p.duties"}'), _gc_f('qualifications', 'Qualifications', 'long', true, d.qualifications, '{"arg":"p.qualifications"}'), _gc_f('credential_type', 'Certificate', 'choice', false, d.credential_type, jsonb_build_object('arg', 'p.credential_type', 'options', (select coalesce(jsonb_agg(jsonb_build_object('value', id, 'label', name) order by name), '[]') from credential_types where org_id = current_org()))),
    _gc_f('physical', 'Physical demands', 'long', false, d.physical, '{"arg":"p.physical"}'), _gc_f('flsa', 'Overtime', 'choice', false, coalesce(d.flsa, 'Exempt'), '{"arg":"p.flsa","options":[{"value":"Exempt","label":"Not paid overtime"},{"value":"Nonexempt","label":"Paid overtime"}]}'), _gc_f('pay_grade', 'Pay grade', 'text', false, d.pay_grade, '{"arg":"p.pay_grade"}'), _gc_f('work_days', 'Days a year', 'number', false, d.work_days::text, '{"arg":"p.work_days","as":"int"}'), _gc_f('reports_to', 'Reports to', 'text', false, d.reports_to, '{"arg":"p.reports_to"}')) $$;
create function people_job_descriptions_screen(p_args jsonb) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare d job_descriptions; none_ job_descriptions; w boolean := _hr_at_least(2); me uuid := current_person_id(); q text := lower(trim(coalesce(p_args ->> 'q', ''))); signs boolean := hr_setting_bool('hr_job_description_signed', false); holders int; signed int; last_ job_description_versions; own boolean;
begin
  if not _hr_sees() then return null; end if;
  if p_args ->> 'ref' is not null then
    select * into d from job_descriptions where id::text = p_args ->> 'ref' and org_id = current_org();
    if d.id is null then return null; end if;
    select * into last_ from job_description_versions where job_description = d.id order by version desc limit 1;
    select count(*), count(*) filter (where exists (select 1 from job_description_signatures s where s.person = x.person and s.job_description = d.id and s.version = last_.version)) into holders, signed from position_assignments x join positions p on p.id = x.position where p.job_description = d.id and x.starts <= _gov_today() and (x.ends is null or x.ends >= _gov_today());
    own := check_authority(me, 'people.posting.approve', 'human_resources', null, _jd_writers(d)) is null;
    return jsonb_build_object('title', d.title, 'intro', concat_ws(' · ', d.code, 'Version ' || d.version, lower(d.status)), 'back', jsonb_build_object('screen', 'Job descriptions', 'label', 'All job descriptions'),
      'tiles', jsonb_build_array(_gc_tile('People in this job', holders::text), _gc_tile('Signed this version', case when signs then signed::text else 'Off' end, case when signs and signed < holders then 'warn' end), _gc_tile('Approved', coalesce(_gc_day(last_.approved_on), 'Not yet'), null, case when last_.id is not null then 'Version ' || last_.version end)),
      'actions', case when last_.id is not null then jsonb_build_array(_gc_print('Print version ' || last_.version, 'job_description_paper', jsonb_build_object('p_version', last_.id))) else '[]'::jsonb end
        || case when d.status = 'Draft' and own then jsonb_build_array(_gc_a('ok', 'Approve it', 'approve_job_description', jsonb_build_object('p_id', d.id), '[]', jsonb_build_object('confirm', case when signs then 'Approve this version? Everyone in this job is asked to read and sign it.' else 'Approve this version?' end, 'done', 'Approved.', 'style', 'primary'))) else '[]'::jsonb end
        || case when w then jsonb_build_array(_gc_a('edit', 'Change it', 'save_job_description', jsonb_build_object('p_id', d.id), _jd_fields(d), jsonb_build_object('intro', case when d.status = 'Approved' then 'This starts version ' || (d.version + 1) || '. Someone else approves it.' end, 'done', 'Saved as a draft.')),
             _gc_a('use', 'Positions that use it', 'link_job_description', jsonb_build_object('p_id', d.id), jsonb_build_array(_gc_f('p_find', 'Position number, or words in its title', 'text', true), _gc_f('p_off', 'Take it off them instead?', 'yesno', false, 'No', '{"as":"bool"}')), '{"done":"{say}"}')) else '[]'::jsonb end
        || jsonb_build_array(_gc_a('say', 'Add a comment', 'comment_job_description', jsonb_build_object('p_id', d.id), jsonb_build_array(_gc_f('p_body', 'Comment', 'long', true)), '{"done":"Added."}')),
      'sections', jsonb_build_array(_gc_sec(case when d.status = 'Draft' then 'The draft' else 'What it says' end, (select jsonb_agg(_gc_row(jsonb_build_object('id', k, 'title', k, 'body', _jd_said(d) ->> k)) order by o) from unnest(array['About the job', 'Essential duties', 'Qualifications', 'Certificate', 'Physical demands', 'Reports to', 'Pay grade', 'Days a year', 'Overtime']) with ordinality z(k, o) where _jd_said(d) ? k), null, '{"read":true}'))
        || case when d.status = 'Draft' and last_.id is not null then jsonb_build_array(_gc_sec('Changed since version ' || last_.version, (select jsonb_agg(_gc_row(jsonb_build_object('id', x ->> 'title', 'title', x ->> 'title', 'body', x ->> 'detail')) order by o) from jsonb_array_elements(_jd_changes(last_.said, _jd_said(d))) with ordinality y(x, o)), 'Nothing has changed.', '{"read":true}')) else '[]'::jsonb end
        || jsonb_build_array(_gc_sec('Comments', (select jsonb_agg(_gc_row(jsonb_build_object('id', c.id, 'title', _time_name(c.person), 'detail', concat_ws(' · ', _gc_when(c.at), 'Version ' || c.version), 'body', c.body)) order by c.at desc) from job_description_comments c where c.job_description = d.id), 'No comments yet.', '{"read":true}'),
          _gc_sec('Versions', (select jsonb_agg(_gc_row(jsonb_build_object('id', v.id, 'title', 'Version ' || v.version, 'detail', concat_ws(' · ', 'Approved ' || _gc_day(v.approved_on), _time_name(v.approved_by), 'Written by ' || _time_name(v.edited_by)), 'lines', case when b.said is not null then _jd_changes(b.said, v.said) end, 'actions', jsonb_build_array(_gc_print('Print it', 'job_description_paper', jsonb_build_object('p_version', v.id))))) order by v.version desc) from job_description_versions v left join lateral (select said from job_description_versions o where o.job_description = v.job_description and o.version < v.version order by o.version desc limit 1) b on true where v.job_description = d.id), 'Nothing approved yet.')));
  end if;
  return jsonb_build_object('intro', 'What each job is, every version that was approved, and who has read theirs.', 'search', jsonb_build_object('prompt', 'Find a job by title or code', 'q', p_args ->> 'q'), 'note', case when not signs then 'Employees aren''t asked to sign. A manager can turn that on in Settings.' end,
    'actions', case when w then jsonb_build_array(_gc_a('new', 'Write one', 'save_job_description', '{"p_id":null}', _jd_fields(none_), '{"done":"Saved as a draft.","style":"primary"}')) else '[]'::jsonb end,
    'tiles', (select jsonb_build_array(_gc_tile('Job descriptions', _sc_int(count(*))), _gc_tile('Drafts to approve', _sc_int(count(*) filter (where status = 'Draft')), case when count(*) filter (where status = 'Draft') > 0 then 'warn' end)) from job_descriptions where org_id = current_org())
      || (select jsonb_build_array(_gc_tile('Positions without one', _sc_int(count(*)), case when count(*) > 0 then 'warn' end)) from positions where org_id = current_org() and status <> 'Closed' and job_description is null),
    'sections', jsonb_build_array(_gc_sec('Jobs', (select jsonb_agg(_gc_row(jsonb_build_object('id', x.id, 'title', x.title, 'detail', concat_ws(' · ', x.code, x.category, 'Version ' || x.version), 'value', _n_words(x.n, 'position', 'positions'), 'status', x.status, 'tone', case x.status when 'Approved' then 'ok' when 'Draft' then 'warn' end, 'open', jsonb_build_object('screen', 'Job descriptions', 'ref', x.id))) order by x.status = 'Retired', x.title)
        from (select j.*, (select count(*) from positions p where p.job_description = j.id) n from job_descriptions j where j.org_id = current_org() and (q = '' or lower(j.title) like '%' || replace(replace(replace(q, '\', '\\'), '%', '\%'), '_', '\_') || '%' or lower(j.code) = q) order by j.status = 'Retired', j.title limit 200) x), case when q <> '' then 'No job matches that.' else 'None yet. Write one, or load them from a file.' end)));
end $$;
create function people_job_description_row(p_args jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare r jsonb; id_ uuid := (select id from job_descriptions where org_id = current_org() and code = upper(_cell(p_args, 'code')));
begin
  r := save_job_description(id_, coalesce((select to_jsonb(d) from job_descriptions d where d.id = id_), '{}') || jsonb_strip_nulls(jsonb_build_object('code', _cell(p_args, 'code'), 'title', _cell(p_args, 'title'), 'category', _cell(p_args, 'category'), 'summary', _cell(p_args, 'summary'), 'duties', _cell(p_args, 'duties'), 'qualifications', _cell(p_args, 'qualifications'), 'physical', _cell(p_args, 'physical'), 'flsa', _cell(p_args, 'overtime'), 'pay_grade', _cell(p_args, 'pay_grade'), 'work_days', _cell(p_args, 'work_days'), 'reports_to', _cell(p_args, 'reports_to'), 'credential_type', _cell(p_args, 'credential_type'))));
  return case when (r ->> 'allowed')::boolean then r || jsonb_build_object('said', _cell(p_args, 'code') || ', saved as a draft') else r end;
end $$;
select _register_provider('screen', 'people.job_descriptions', 'people', 'people_job_descriptions_screen(jsonb)', 'hr/Job descriptions');
select _register_provider('import_row', 'people.job_descriptions', 'people', 'people_job_description_row(jsonb)', 'job_descriptions');
revoke all on function _jd_said(job_descriptions), _jd_writers(job_descriptions), _jd_kept(), _jd_kept_first(), _my_jd(uuid), _jd_blocks(jsonb), _jd_changes(jsonb, jsonb), _jd_fields(job_descriptions), people_job_descriptions_screen(jsonb), people_job_description_row(jsonb) from public, anon, authenticated;
select _hand_functions_to_app();
