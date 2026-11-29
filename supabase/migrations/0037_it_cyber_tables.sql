-- Applied to the dev project on 2026-11-28 as migration 20261128205039_it_cyber_tables.

create table cyber_settings (
  id uuid primary key default gen_random_uuid(),
  coordinator uuid references people(id) deferrable,
  coordinator_designated_on date,
  staff_target_pct int not null default 95 check (staff_target_pct between 1 and 100),
  staff_frequency_months int not null default 12 check (staff_frequency_months between 1 and 36),
  erate boolean not null default true
);
select _org_table('cyber_settings');
create unique index on cyber_settings (org_id);

create table cyber_requirements (
  id uuid primary key default gen_random_uuid(),
  code text not null,
  sort int not null default 0,
  category text not null check (category in ('Governance','Training','Incident response','Student data privacy','Prohibited technology','Internet safety (CIPA)','Technical safeguards')),
  title text not null,
  plain text not null,
  citation text not null,
  source text not null check (source in ('Texas law','Federal law','TEA guidance','Best practice')),
  required boolean not null default true,
  frequency text not null,
  check_key text not null,
  fix text not null,
  owner text,
  evidence_hint text,
  applies boolean not null default true,
  na_reason text
);
select _org_table('cyber_requirements');
create unique index on cyber_requirements (org_id, code);

create table cyber_evidence (
  id uuid primary key default gen_random_uuid(),
  requirement uuid not null references cyber_requirements(id) on delete cascade deferrable,
  title text not null,
  effective_on date not null,
  expires_on date,
  link text,
  note text,
  recorded_by uuid references people(id) deferrable,
  recorded_at timestamptz not null default now()
);
select _org_table('cyber_evidence');
create index on cyber_evidence (requirement, effective_on desc);

create table cyber_training (
  id uuid primary key default gen_random_uuid(),
  person uuid references people(id) deferrable,
  name text not null,
  group_kind text not null check (group_kind in ('Coordinator','Trustee')),
  course_kind text not null check (course_kind in ('Cybersecurity','AI')),
  program text,
  completed_on date
);
select _org_table('cyber_training');

create table cyber_staff_training (
  id uuid primary key default gen_random_uuid(),
  as_of date not null,
  required int not null check (required >= 0),
  completed int not null check (completed >= 0),
  source text
);
select _org_table('cyber_staff_training');

create table cyber_incidents (
  id uuid primary key default gen_random_uuid(),
  ref text not null,
  title text not null,
  kind text not null check (kind in ('Phishing or account takeover','Ransomware','Data exposure','Malware','Denial of service','Vendor breach','Other')),
  summary text,
  detected_at timestamptz not null,
  student_data boolean not null default false,
  texans_affected int not null default 0,
  txcc_reported_at timestamptz,
  tea_reported_at timestamptz,
  recovered_at timestamptz,
  txcc_final_at timestamptz,
  parents_notified_at timestamptz,
  ag_notified_at timestamptz,
  individuals_notified_at timestamptz,
  closed_at timestamptz,
  logged_by uuid references people(id) deferrable,
  created_at timestamptz not null default now()
);
select _org_table('cyber_incidents');

create table cyber_apps (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  vendor text,
  used_by text not null default 'Students' check (used_by in ('Students','Staff','Students and staff')),
  student_data boolean not null default true,
  dpa_signed_on date,
  dpa_expires_on date,
  consent_required boolean not null default true,
  consent_on_file boolean not null default false,
  status text not null default 'Approved' check (status in ('Approved','Pending review','Blocked'))
);
select _org_table('cyber_apps');

create table cyber_prohibited (
  id uuid primary key default gen_random_uuid(),
  app text not null,
  device_count int not null default 1,
  found_on date not null,
  cleared_on date,
  note text
);
select _org_table('cyber_prohibited');

create table cyber_metrics (
  id uuid primary key default gen_random_uuid(),
  key text not null,
  value numeric,
  text_value text,
  as_of date not null default current_date,
  source text
);
select _org_table('cyber_metrics');
create unique index on cyber_metrics (org_id, key);

create table cyber_audit_runs (
  id uuid primary key default gen_random_uuid(),
  run_at timestamptz not null default now(),
  run_by uuid references people(id) deferrable,
  score numeric not null,
  required_met int not null,
  required_total int not null,
  best_met int not null,
  best_total int not null,
  results jsonb not null default '[]'
);
select _org_table('cyber_audit_runs');
create index on cyber_audit_runs (org_id, run_at desc);

insert into capabilities (key, app_id, area, label, description, sensitive, sort) values
 ('technology.cyber.view', 'technology', 'Cybersecurity', 'See cybersecurity compliance', 'The compliance dashboard: requirements, audit results, incidents, training and app privacy agreements.', false, 70),
 ('technology.cyber.manage', 'technology', 'Cybersecurity', 'Manage cybersecurity compliance', 'Run audits, record evidence and training, log incidents and their state reports, and keep the app list.', true, 71)
on conflict (key) do nothing;
