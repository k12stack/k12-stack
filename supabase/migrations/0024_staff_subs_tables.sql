-- Staff self-service, absences with sub coverage, the substitute system, and the integrations registry.
-- Pay stubs, TRS service and training come from the district's payroll system (ERP) by import or sync until a district
-- runs payroll here. Every table is a district table (org_id + org_wall).

-- 1. Pay and service, from payroll
alter table hr_employees add column if not exists trs_service_years numeric(5, 2);
alter table hr_employees add column if not exists phone text;

create table if not exists pay_stubs (
  id uuid primary key default gen_random_uuid(),
  person uuid not null references people(id) on delete cascade,
  pay_date date not null,
  period_start date, period_end date,
  gross numeric(12, 2) not null,
  net numeric(12, 2) not null,
  hours numeric(8, 2),
  earnings jsonb not null default '[]',      -- [{code, name, hours, amount}]
  deductions jsonb not null default '[]',    -- [{code, name, amount, pretax, employer}]
  ytd jsonb,                                 -- {gross, net, trs, fed}
  source text not null default 'K12 Stack',  -- or the payroll system it came from
  external_id text,
  loaded_at timestamptz not null default now(),
  unique (person, pay_date, external_id)
);
create index if not exists pay_stubs_person on pay_stubs (person, pay_date desc);

-- 2. Annual required training (TEC 38.0041, 21.451, 37.0812; Gov't Code 2054.5191; and local)
create table if not exists training_requirements (
  org_id uuid not null default current_org() references organizations(id) on delete cascade,
  id text not null,
  title text not null,
  basis text,                     -- the law or policy
  audience text not null default 'All staff',   -- All staff | Campus staff | Teachers | Hourly
  due_month int check (due_month between 1 and 12),
  due_day int check (due_day between 1 and 31),
  renews text not null default 'Yearly',        -- Yearly | Once | Every 2 years
  active boolean not null default true,
  sort int not null default 100,
  primary key (org_id, id)
);
create table if not exists training_records (
  id uuid primary key default gen_random_uuid(),
  person uuid not null references people(id) on delete cascade,
  requirement text not null,
  completed_on date not null,
  source text not null default 'K12 Stack',
  external_id text,
  entered_by uuid default current_person_id(),
  entered_at timestamptz not null default now()
);
create index if not exists training_records_person on training_records (person, requirement, completed_on desc);

-- 3. Absences get sub coverage
alter table absences add column if not exists portion text not null default 'Full day';   -- Full day | Morning | Afternoon
alter table absences add column if not exists needs_sub boolean not null default false;
alter table absences add column if not exists sub_notes text;
alter table absences add column if not exists prearranged_sub uuid references people(id);
alter table absences add column if not exists campus uuid;

-- What kind of sub a position needs (any position can need one)
alter table positions add column if not exists sub_kind text;
update positions set sub_kind = case
  when title ~* 'special education' then 'Special education teacher'
  when title ~* 'teacher' then 'Teacher'
  when title ~* 'aide|paraprofessional' then 'Instructional aide'
  when title ~* 'custodian' then 'Custodian'
  when title ~* 'cafeteria|nutrition|cook' then 'Cafeteria'
  when title ~* 'secretary|clerk|assistant|registrar|receptionist' then 'Office'
  when title ~* 'nurse' then 'Nurse'
  when title ~* 'bus|driver' then 'Bus driver'
  else null end
where sub_kind is null;

-- 4. Substitutes
create table if not exists sub_profiles (
  person uuid primary key references people(id) on delete cascade,
  phone text,
  email text,
  sms_ok boolean not null default true,
  email_ok boolean not null default true,
  kinds text[] not null default '{Teacher}',       -- jobs they can take
  certified boolean not null default false,        -- holds a Texas teaching certificate
  weekdays int[] not null default '{1,2,3,4,5}',   -- ISO weekdays they work
  campuses uuid[] not null default '{}',           -- only these campuses; empty = any
  blocked_campuses uuid[] not null default '{}',   -- campuses that asked not to use them
  status text not null default 'Active' check (status in ('Active', 'Inactive', 'Do not use')),
  status_note text,
  cleared_on date,                                 -- fingerprint clearance (TEC 22.0834)
  rating numeric(3, 2),
  source text not null default 'K12 Stack',
  external_id text,
  created_at timestamptz not null default now()
);
create table if not exists sub_unavailable (
  org_id uuid not null default current_org() references organizations(id) on delete cascade,
  person uuid not null references people(id) on delete cascade,
  day date not null,
  note text,
  primary key (org_id, person, day)
);
create table if not exists sub_favorites (
  id uuid primary key default gen_random_uuid(),
  sub uuid not null references people(id) on delete cascade,
  owner_person uuid references people(id) on delete cascade,  -- a teacher's own list
  campus uuid,                                                -- or a campus list
  added_by uuid default current_person_id(),
  added_at timestamptz not null default now(),
  check (owner_person is not null or campus is not null)
);
create table if not exists sub_jobs (
  id uuid primary key default gen_random_uuid(),
  job_no text,
  absence uuid references absences(id) on delete set null,
  absent_person uuid references people(id),
  position uuid references positions(id),
  campus uuid,
  kind text not null default 'Teacher',
  title text not null,
  starts date not null,
  ends date not null,
  start_time time not null default '07:30',
  end_time time not null default '15:30',
  portion text not null default 'Full day',
  pay_rate numeric(8, 2),
  notes text,                       -- for the sub: plans, room, duties
  reason text not null default 'Absence',   -- Absence | Vacancy | Duty coverage
  status text not null default 'Open' check (status in ('Open', 'Filled', 'Unfilled', 'Cancelled', 'No sub needed')),
  stage text not null default 'Everyone' check (stage in ('Favorites', 'Everyone')),
  favorites_until timestamptz,
  assigned_sub uuid references people(id),
  assigned_at timestamptz,
  assigned_via text,                -- Link | App | Office | Prearranged
  confirm_code text,
  history jsonb not null default '[]',
  posted_by uuid default current_person_id(),
  posted_at timestamptz not null default now(),
  source text not null default 'K12 Stack',
  external_id text,
  check (ends >= starts)
);
create index if not exists sub_jobs_open on sub_jobs (status, starts);
create index if not exists sub_jobs_sub on sub_jobs (assigned_sub, starts);
create table if not exists sub_offers (
  id uuid primary key default gen_random_uuid(),
  job uuid not null references sub_jobs(id) on delete cascade,
  sub uuid not null references people(id) on delete cascade,
  token_hash text not null,
  stage text not null,
  send_at timestamptz not null default now(),
  channels text[] not null default '{}',
  opened_at timestamptz,
  response text check (response in ('Accepted', 'Declined', 'Taken', 'Cancelled')),
  responded_at timestamptz,
  created_at timestamptz not null default now(),
  unique (job, sub)
);
create index if not exists sub_offers_token on sub_offers (token_hash);

-- 5. Text messages, sent like email (demo districts log but never send)
create table if not exists sms_outbox (
  id uuid primary key default gen_random_uuid(),
  kind text not null,
  to_phone text not null,
  body text not null,
  status text not null default 'Queued',
  attempts int not null default 0,
  next_try_at timestamptz not null default now(),
  provider_id text,
  error text,
  created_by uuid default current_person_id(),
  created_at timestamptz not null default now(),
  sent_at timestamptz
);
create index if not exists sms_outbox_queue on sms_outbox (status, next_try_at);

-- 6. Integrations: K12 Stack as the record, or as a front end for the district's existing systems
create table if not exists integration_connectors (
  id text primary key,
  name text not null,
  vendor text,
  kind text not null,              -- ERP | SIS | Absence | HCM | Standard | File
  domains text[] not null,         -- what it can hold
  methods text[] not null,         -- api | sftp_csv | ed_fi | oneroster | manual_csv
  note text,
  sort int not null default 100
);
create table if not exists org_integrations (
  org_id uuid not null default current_org() references organizations(id) on delete cascade,
  domain text not null,
  connector text references integration_connectors(id),
  mode text not null default 'native' check (mode in ('native', 'read', 'two_way')),
  schedule text not null default 'nightly' check (schedule in ('manual', 'hourly', 'nightly', 'weekly')),
  config jsonb not null default '{}',          -- never secrets
  secret_name text,                            -- name of the server-side secret holding the credential
  status text not null default 'Not connected',
  last_run timestamptz,
  set_by uuid default current_person_id(),
  set_at timestamptz not null default now(),
  primary key (org_id, domain)
);
create table if not exists sync_runs (
  id uuid primary key default gen_random_uuid(),
  domain text not null,
  connector text,
  direction text not null default 'in' check (direction in ('in', 'out')),
  started_at timestamptz not null default now(),
  finished_at timestamptz,
  rows_in int not null default 0,
  rows_out int not null default 0,
  errors int not null default 0,
  status text not null default 'Running',
  detail jsonb,
  triggered_by uuid default current_person_id()
);

insert into integration_connectors (id, name, vendor, kind, domains, methods, note, sort) values
 ('skyward_finance', 'Skyward Finance (Qmlativ / SMS 2.0)', 'Skyward', 'ERP', '{staff,positions,pay,leave,purchasing,gl,vendors}', '{api,sftp_csv}', 'Common in Texas districts.', 10),
 ('ascender', 'Ascender Business (TCC)', 'Texas Computer Cooperative', 'ERP', '{staff,positions,pay,leave,purchasing,gl,vendors}', '{sftp_csv}', 'Regional service center ERP used by many Texas districts.', 11),
 ('munis', 'Tyler Munis', 'Tyler Technologies', 'ERP', '{staff,positions,pay,leave,purchasing,gl,vendors}', '{api,sftp_csv}', null, 12),
 ('frontline_erp', 'Frontline ERP (formerly Prologic / TEAMS)', 'Frontline Education', 'ERP', '{staff,positions,pay,leave,purchasing,gl}', '{sftp_csv}', null, 13),
 ('oracle_peoplesoft', 'Oracle PeopleSoft', 'Oracle', 'ERP', '{staff,positions,pay,leave,gl,vendors}', '{api,sftp_csv}', null, 14),
 ('workday', 'Workday', 'Workday', 'HCM', '{staff,positions,pay,leave,time}', '{api}', null, 15),
 ('frontline_absence', 'Frontline Absence and Time (Aesop)', 'Frontline Education', 'Absence', '{absences,substitutes,time}', '{api,sftp_csv}', null, 20),
 ('red_rover', 'Red Rover', 'Red Rover', 'Absence', '{absences,substitutes,time}', '{api}', null, 21),
 ('readysub', 'Tyler Absence and Substitute (ReadySub)', 'Tyler Technologies', 'Absence', '{absences,substitutes}', '{sftp_csv}', null, 22),
 ('powerschool', 'PowerSchool SIS', 'PowerSchool', 'SIS', '{students,discipline,attendance}', '{api,oneroster}', null, 30),
 ('skyward_sis', 'Skyward Student', 'Skyward', 'SIS', '{students,discipline,attendance}', '{api,oneroster,sftp_csv}', null, 31),
 ('ascender_sis', 'Ascender Student (TCC)', 'Texas Computer Cooperative', 'SIS', '{students,discipline,attendance}', '{sftp_csv}', null, 32),
 ('infinite_campus', 'Infinite Campus', 'Infinite Campus', 'SIS', '{students,discipline,attendance}', '{api,oneroster}', null, 33),
 ('ed_fi', 'Ed-Fi ODS (Texas TSDS)', 'Ed-Fi Alliance', 'Standard', '{students,staff,discipline,attendance}', '{ed_fi}', 'The data standard behind Texas TSDS and PEIMS.', 40),
 ('oneroster', 'OneRoster 1.2', '1EdTech', 'Standard', '{students,staff}', '{oneroster}', 'Rosters from almost any SIS.', 41),
 ('csv', 'Spreadsheet or SFTP file drop', null, 'File', '{staff,positions,pay,leave,absences,substitutes,students,discipline,training,purchasing,gl,vendors}', '{manual_csv,sftp_csv}', 'Works with any system that can export a file.', 90)
on conflict (id) do nothing;

do $$ declare t text; begin
  foreach t in array array['pay_stubs', 'training_requirements', 'training_records', 'sub_profiles', 'sub_unavailable', 'sub_favorites',
                           'sub_jobs', 'sub_offers', 'sms_outbox', 'org_integrations', 'sync_runs'] loop
    perform _org_table(t::regclass);
  end loop;
end $$;
grant select on integration_connectors to k12_app, authenticated, anon;
alter table integration_connectors enable row level security;
drop policy if exists connectors_read on integration_connectors;
create policy connectors_read on integration_connectors for select using (true);

-- Job numbers like SUB-1001, per district
create or replace function _sub_job_no() returns trigger language plpgsql security definer set search_path to 'public' as $$
begin
  if new.job_no is null then
    new.job_no := 'SUB-' || (1000 + coalesce((select count(*) from sub_jobs where org_id = new.org_id), 0) + 1);
  end if;
  return new;
end $$;
drop trigger if exists sub_job_no on sub_jobs;
create trigger sub_job_no before insert on sub_jobs for each row execute function _sub_job_no();

-- 7. Settings for absences and subs (owned by HR)
insert into settings (org_id, key, value, basis, category, label, value_type, owner, min_value, max_value)
select o.id, s.key, s.value::jsonb, s.basis, 'Human Resources', s.label, s.vt, 'department:human_resources', s.mn, s.mx
from organizations o cross join (values
  ('subs_post_when', '"request"', 'text', 'District practice. "request" posts the sub job as soon as the absence is asked for, so subs can plan; it is cancelled if the absence is denied. "approval" waits for approval.', 'Post sub jobs when', null::numeric, null::numeric),
  ('subs_favorites_minutes', '30', 'number', 'District practice. Minutes a job is offered only to the teacher''s and campus''s favorite subs before it goes to every eligible sub. 0 skips favorites.', 'Favorites get first look for (minutes)', 0, 1440),
  ('subs_quiet_start', '"21:00"', 'text', 'District practice. No texts or emails to subs after this time, except for jobs starting today.', 'Quiet hours start', null, null),
  ('subs_quiet_end', '"05:30"', 'text', 'District practice. Held messages go out at this time.', 'Quiet hours end', null, null),
  ('subs_cancel_hours', '12', 'number', 'District practice. A sub can drop a job online up to this many hours before it starts; after that they call the campus.', 'Subs can cancel online until (hours before)', 0, 72),
  ('subs_teacher_needs_cert', 'false', 'boolean', 'District policy. Require a teaching certificate for teacher jobs. Texas lets districts set their own sub requirements.', 'Teacher jobs need a certified sub', null, null),
  ('subs_pay_rates', '{"Teacher": 110, "Teacher (certified)": 130, "Special education teacher": 125, "Instructional aide": 95, "Custodian": 100, "Cafeteria": 90, "Office": 95, "Nurse": 160, "Bus driver": 120}', 'object', 'District pay schedule for substitutes, per full day. Half days pay half. Adopted by the board with the compensation plan.', 'Sub pay per day', null, null),
  ('subs_job_hours', '{"Full day": ["07:30", "15:30"], "Morning": ["07:30", "11:30"], "Afternoon": ["11:30", "15:30"]}', 'object', 'District practice: the hours a sub job covers.', 'Sub job hours', null, null),
  ('time_clock_required', '"Hourly"', 'text', 'Who must clock in and out: "Hourly" (nonexempt staff, 29 CFR 516.2), "Everyone", or "No one".', 'Staff who clock in', null, null)
) as s(key, value, vt, basis, label, mn, mx)
on conflict do nothing;

select _hand_functions_to_app();
