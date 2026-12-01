-- Applied to the dev project on 2026-11-28 as migration 20261128230744_hr_hiring_tables.

-- 0023 Human Resource Stack, phase 5: hiring.
-- Job descriptions, position control, postings (internal/external, global/local), one candidate profile across every
-- district, applications with the TEC 22A.055 affidavit, references, interviews, offers and the hire, branded templates.

-- ===========================================================================
-- District-owned: job descriptions, postings, applications and their steps
-- ===========================================================================
create table job_descriptions (
  id uuid primary key default gen_random_uuid(),
  code text not null,
  title text not null,
  category text not null default 'Teaching',
  department_id text,
  summary text,
  duties text,
  qualifications text,
  credential_type text,
  physical text,
  flsa text not null default 'Exempt' check (flsa in ('Exempt', 'Nonexempt')),
  pay_grade text,
  work_days int,
  reports_to text,
  status text not null default 'Draft' check (status in ('Draft', 'Approved', 'Retired')),
  version int not null default 1,
  approved_by uuid references people(id) deferrable,
  approved_on date,
  created_by uuid references people(id) deferrable,
  updated_at timestamptz not null default now(),
  created_at timestamptz not null default now()
);
select _org_table('job_descriptions');
alter table job_descriptions add constraint job_descriptions_code unique (org_id, code);

alter table positions add column if not exists job_description uuid references job_descriptions(id) on delete set null deferrable;

create table job_postings (
  id uuid primary key default gen_random_uuid(),
  job_no text not null,
  position uuid references positions(id) on delete set null deferrable,
  job_description uuid references job_descriptions(id) on delete set null deferrable,
  title text not null,
  category text not null default 'Teaching' check (category in ('Teaching', 'Special education', 'Campus leadership', 'Central office',
    'Professional support', 'Paraprofessional', 'Auxiliary', 'Transportation', 'Substitute', 'Athletics and coaching', 'Other')),
  campus uuid references records(id) on delete set null deferrable,
  department_id text,
  openings int not null default 1 check (openings between 1 and 500),
  fte numeric(4,2) not null default 1,
  employment_type text not null default 'Full time' check (employment_type in ('Full time', 'Part time', 'Substitute', 'Seasonal', 'Stipend')),
  school_year text,
  start_date date,
  pay_grade text,
  salary_min numeric(12,2),
  salary_max numeric(12,2),
  salary_note text,
  visibility text not null default 'Both' check (visibility in ('External', 'Internal', 'Both')),
  listing text not null default 'Global' check (listing in ('Global', 'Local')),
  opens_on date not null default current_date,
  closes_on date,
  status text not null default 'Draft' check (status in ('Draft', 'Pending approval', 'Open', 'Closed', 'Filled', 'Cancelled')),
  hiring_manager uuid references people(id) deferrable,
  summary text,
  duties text,
  qualifications text,
  certification text,
  attachments text[] not null default '{Resume}',
  questions jsonb not null default '[]',
  interview_guide jsonb not null default '[]',
  requested_by uuid references people(id) deferrable,
  approved_by uuid references people(id) deferrable,
  approved_at timestamptz,
  closed_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
select _org_table('job_postings');
alter table job_postings add constraint job_postings_no unique (org_id, job_no);
create index job_postings_status on job_postings (status, opens_on);

create table applications (
  id uuid primary key default gen_random_uuid(),
  app_no text not null,
  posting uuid not null references job_postings(id) on delete cascade deferrable,
  candidate uuid references auth.users(id) on delete set null,
  internal boolean not null default false,
  person uuid references people(id) on delete set null deferrable,
  snapshot jsonb not null default '{}',
  answers jsonb not null default '{}',
  files jsonb not null default '[]',
  letter text,
  knockout boolean not null default false,
  status text not null default 'Submitted' check (status in ('Submitted', 'HR screening', 'Manager review', 'Interview', 'References',
    'Recommended', 'Offer', 'Hired', 'Not selected', 'Withdrawn')),
  assigned_to uuid references people(id) deferrable,
  meets_minimum boolean,
  rating int check (rating between 1 and 5),
  decision_note text,
  offer jsonb,
  hired_person uuid references people(id) on delete set null deferrable,
  submitted_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
select _org_table('applications');
alter table applications add constraint applications_no unique (org_id, app_no);
create unique index applications_one_per_candidate on applications (posting, candidate) where candidate is not null;
create index applications_posting on applications (posting, status);

create table application_events (
  id uuid primary key default gen_random_uuid(),
  application uuid not null references applications(id) on delete cascade deferrable,
  kind text not null check (kind in ('Status', 'Note', 'Email', 'Letter', 'Interview', 'Reference', 'Offer', 'Candidate')),
  body text not null,
  visible_to_candidate boolean not null default false,
  entered_by uuid references people(id) deferrable,
  entered_at timestamptz not null default now()
);
select _org_table('application_events');
create index application_events_app on application_events (application, entered_at);

-- The pre-employment affidavit (TEC 22A.055). HR only: processed separately and not shared with the hiring manager.
create table application_affidavits (
  application uuid primary key references applications(id) on delete cascade deferrable,
  answers jsonb not null,
  any_yes boolean not null default false,
  facts text,
  signed_name text not null,
  signed_at timestamptz not null default now(),
  reviewed_by uuid references people(id) deferrable,
  reviewed_at timestamptz
);
select _org_table('application_affidavits');

create table application_references (
  id uuid primary key default gen_random_uuid(),
  application uuid not null references applications(id) on delete cascade deferrable,
  name text not null,
  title text,
  organization text,
  relationship text,
  email text,
  phone text,
  supervisor boolean not null default false,
  token uuid not null default gen_random_uuid(),
  status text not null default 'Not requested' check (status in ('Not requested', 'Requested', 'Received', 'Declined', 'Unable to reach')),
  requested_at timestamptz,
  received_at timestamptz,
  responses jsonb,
  rating int check (rating between 1 and 5),
  notes text,
  checked_by uuid references people(id) deferrable
);
select _org_table('application_references');
create unique index application_references_token on application_references (token);
create index application_references_app on application_references (application);

create table interviews (
  id uuid primary key default gen_random_uuid(),
  application uuid not null references applications(id) on delete cascade deferrable,
  starts_at timestamptz not null,
  minutes int not null default 30 check (minutes between 5 and 480),
  mode text not null default 'In person' check (mode in ('In person', 'Video', 'Phone')),
  location text,
  link text,
  panel uuid[] not null default '{}',
  questions jsonb not null default '[]',
  status text not null default 'Scheduled' check (status in ('Scheduled', 'Completed', 'Cancelled', 'No show')),
  created_by uuid references people(id) deferrable,
  created_at timestamptz not null default now()
);
select _org_table('interviews');
create index interviews_app on interviews (application, starts_at);

create table interview_scores (
  id uuid primary key default gen_random_uuid(),
  interview uuid not null references interviews(id) on delete cascade deferrable,
  panelist uuid not null references people(id) deferrable,
  scores jsonb not null default '{}',
  total numeric(6,2),
  recommendation text check (recommendation in ('Strongly recommend', 'Recommend', 'Do not recommend')),
  comments text,
  submitted_at timestamptz not null default now()
);
select _org_table('interview_scores');
alter table interview_scores add constraint interview_scores_one unique (interview, panelist);

-- Where each candidate applied, so one sign-in sees every district's applications. Not walled by district.
create table application_index (
  application uuid primary key,
  candidate uuid not null references auth.users(id) on delete cascade,
  org_id uuid not null references organizations(id) on delete cascade,
  created_at timestamptz not null default now()
);
create index application_index_candidate on application_index (candidate);
alter table application_index enable row level security;
create policy own_rows on application_index for select to authenticated using (candidate = (select auth.uid()));
create policy app_all on application_index for all to k12_app using (true) with check (true);
grant select, insert, update, delete on application_index to k12_app;
grant select on application_index to authenticated;

create table hire_alerts (key text not null, task uuid, created_at timestamptz not null default now());
select _org_table('hire_alerts');
alter table hire_alerts add primary key (org_id, key);

-- ===========================================================================
-- Brand and templates. The Communications Stack will own these; HR edits them until it ships.
-- ===========================================================================
create table brand_kits (
  id uuid primary key default gen_random_uuid(),
  display_name text,
  tagline text,
  about text,
  logo text,
  primary_color text not null default '#1F4E79' check (primary_color ~ '^#[0-9A-Fa-f]{6}$'),
  accent_color text not null default '#C8102E' check (accent_color ~ '^#[0-9A-Fa-f]{6}$'),
  city text,
  state text not null default 'TX',
  region text,
  website text,
  phone text,
  address text,
  signer_name text,
  signer_title text,
  email_signature text,
  updated_by uuid references people(id) deferrable,
  updated_at timestamptz not null default now()
);
select _org_table('brand_kits');
alter table brand_kits add constraint brand_kits_one unique (org_id);
alter table brand_kits add constraint brand_kits_logo_size check (logo is null or length(logo) <= 300000);

create table doc_templates (
  id uuid primary key default gen_random_uuid(),
  key text not null,
  stack text not null default 'hr',
  name text not null,
  kind text not null default 'Email' check (kind in ('Email', 'Letter')),
  subject text,
  body text not null,
  active boolean not null default true,
  updated_by uuid references people(id) deferrable,
  updated_at timestamptz not null default now()
);
select _org_table('doc_templates');
alter table doc_templates add constraint doc_templates_key unique (org_id, key);

-- ===========================================================================
-- Candidates: one profile across every district on K12 Stack. Owned by the candidate, not by a district.
-- ===========================================================================
create table candidates (
  auth_user_id uuid primary key references auth.users(id) on delete cascade,
  full_name text,
  email text,
  phone text,
  city text,
  state text,
  zip text,
  headline text,
  summary text,
  years_experience int check (years_experience between 0 and 70),
  certifications text,
  education jsonb not null default '[]',
  experience jsonb not null default '[]',
  refs jsonb not null default '[]',
  preferences jsonb not null default '{}',
  work_authorized boolean,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table candidates enable row level security;
create policy own_row on candidates for select to authenticated using (auth_user_id = (select auth.uid()));
create policy app_all on candidates for all to k12_app using (true) with check (true);
grant select on candidates to authenticated;
grant select, insert, update, delete on candidates to k12_app;

create table candidate_files (
  id uuid primary key default gen_random_uuid(),
  auth_user_id uuid not null references auth.users(id) on delete cascade,
  kind text not null check (kind in ('Resume', 'Letter of intent', 'Certificate', 'Transcript', 'Other')),
  file_name text not null,
  mime text,
  size_bytes int,
  storage_path text not null unique,
  uploaded_at timestamptz not null default now()
);
create index candidate_files_owner on candidate_files (auth_user_id);
alter table candidate_files enable row level security;
create policy own_rows on candidate_files for select to authenticated using (auth_user_id = (select auth.uid()));
create policy app_all on candidate_files for all to k12_app using (true) with check (true);
grant select on candidate_files to authenticated;
grant select, insert, update, delete on candidate_files to k12_app;

-- ===========================================================================
-- Who sees what
-- ===========================================================================
-- 'hr' (HR staff, the chief over HR, the Superintendent), 'manager' (the hiring manager or the person the application
-- is assigned to), 'panel' (on an interview panel for it), or null
create or replace function hiring_access(p_application uuid) returns text
language sql stable security definer set search_path = public as $$
  select case
    when hr_staff() then 'hr'
    when exists (select 1 from applications a join job_postings j on j.id = a.posting
                  where a.id = p_application and (a.assigned_to = current_person_id() or j.hiring_manager = current_person_id())) then 'manager'
    when exists (select 1 from interviews i where i.application = p_application and current_person_id() = any(i.panel)) then 'panel'
  end
$$;

create policy hire_read on job_descriptions for select to authenticated using (true);
create policy hire_read on job_postings for select to authenticated using (
  (select hr_staff()) or status in ('Open', 'Closed', 'Filled')
  or hiring_manager = (select current_person_id()) or requested_by = (select current_person_id()));
create policy hire_read on applications for select to authenticated using (hiring_access(id) is not null);
create policy hire_read on application_events for select to authenticated using (hiring_access(application) is not null);
create policy hire_read on application_references for select to authenticated using (hiring_access(application) in ('hr', 'manager'));
create policy hire_read on application_affidavits for select to authenticated using ((select hr_staff()));
create policy hire_read on interviews for select to authenticated using (hiring_access(application) is not null);
create policy hire_read on interview_scores for select to authenticated using (
  panelist = (select current_person_id())
  or exists (select 1 from interviews i where i.id = interview and hiring_access(i.application) in ('hr', 'manager')));
create policy hire_read on hire_alerts for select to authenticated using ((select hr_staff()));
create policy hire_read on brand_kits for select to authenticated using (true);
create policy hire_read on doc_templates for select to authenticated using (true);
grant select on job_descriptions, job_postings, applications, application_events, application_references, application_affidavits,
  interviews, interview_scores, hire_alerts, brand_kits, doc_templates to authenticated;

-- ===========================================================================
-- Files: a private bucket. Candidates upload into their own folder; a district reads only files on its applications.
-- ===========================================================================
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('candidate-files', 'candidate-files', false, 5242880,
  array['application/pdf', 'application/msword', 'application/vnd.openxmlformats-officedocument.wordprocessingml.document', 'image/png', 'image/jpeg'])
on conflict (id) do nothing;

create or replace function can_read_candidate_file(p_path text) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from applications a
                  where a.files @> jsonb_build_array(jsonb_build_object('path', p_path))
                    and hiring_access(a.id) is not null)
$$;

-- Dropped first so this migration can be applied to an empty public schema again. These three live in
-- storage.objects, which is outside public and survives a rebuild that drops the application schema, so a plain
-- `create policy` fails the second time with "policy already exists". (The bucket above is already idempotent.)
drop policy if exists candidate_files_insert on storage.objects;
drop policy if exists candidate_files_read on storage.objects;
drop policy if exists candidate_files_delete on storage.objects;
create policy candidate_files_insert on storage.objects for insert to authenticated
  with check (bucket_id = 'candidate-files' and (storage.foldername(name))[1] = (select auth.uid())::text);
create policy candidate_files_read on storage.objects for select to authenticated
  using (bucket_id = 'candidate-files' and ((storage.foldername(name))[1] = (select auth.uid())::text or public.can_read_candidate_file(name)));
create policy candidate_files_delete on storage.objects for delete to authenticated
  using (bucket_id = 'candidate-files' and (storage.foldername(name))[1] = (select auth.uid())::text);

-- ===========================================================================
-- Settings and who approves what
-- ===========================================================================
insert into settings (org_id, key, value, basis, category, label, value_type, owner, min_value, max_value)
select o.id, s.key, s.value::jsonb, s.basis, 'Human Resources', s.label, s.vt, 'department:human_resources', s.mn, s.mx
from organizations o cross join (values
  ('hr_employee_number_next', '10001', 'number', 'District practice: employee numbers are assigned in order at hire and never reused or typed by hand.', 'Next employee number', 1::numeric, 99999999::numeric),
  ('hr_min_references', '3', 'number', 'District practice; TEC 22A.055 requires consent to contact former school employers.', 'References required on an application', 1, 6),
  ('hr_posting_min_days', '10', 'number', 'District practice: calendar days an external posting stays open before it can close.', 'Minimum days a job is posted', 0, 60)
) as s(key, value, vt, basis, label, mn, mx)
on conflict do nothing;
insert into settings (org_id, key, value, basis, category, label, value_type, owner)
select o.id, 'hr_employee_number_prefix', to_jsonb(case when o.kind in ('demo', 'sandbox') then 'DEMO-' else 'E' end),
  'District practice: the letters in front of every employee number.', 'Human Resources', 'Employee number prefix', 'text', 'department:human_resources'
from organizations o on conflict do nothing;

insert into authority_rules (org_id, action, role_min, note)
select o.id, r.action, r.role_min, r.note
from organizations o cross join (values
  ('people.job.manage', 'Specialist', 'Write job descriptions and draft postings'),
  ('people.posting.approve', 'Manager', 'Approve and post a job; no one approves their own request'),
  ('people.application.screen', 'Specialist', 'Screen applications and route them to the hiring manager'),
  ('people.offer.make', 'Manager', 'Make a job offer'),
  ('people.brand.manage', 'Manager', 'Edit the district brand and hiring templates until the Communications Stack owns them')
) as r(action, role_min, note)
where not exists (select 1 from authority_rules x where x.org_id = o.id and x.action = r.action);
