-- 0186 Elevate Stack, phase 2: the stack, the framework engine, cycles and who appraises whom
-- (docs/work-orders/2026-12-09-elevate.md; design in docs/design/elevate.md; sources in
-- docs/knowledge-base/educator-appraisal/). Module `elevate`, department Educator Effectiveness.
--
-- What this is: the district's record of educator appraisal and professional growth, built so that teaching practice,
-- feedback and professional learning connect. It is not a scoring product. A person observes, a person gives
-- feedback, a person rates, and the rating always points at evidence.
--
-- Rules of the stack, set here:
--   * No rubric is in code. A framework is data: domains, dimensions, indicators and levels, with a version.
--   * What the State publishes is the same for every district, so it sits in a global library written only by
--     migrations (CLAUDE.md, global or per-district). A district adopts a copy; the copy is the district's.
--   * A framework decides ratings only after it is approved by someone other than the person who drafted it, with the
--     district's governance record beside it. Picking a name from a list activates nothing.
--   * An approved framework is sealed and never edited. A change is a new version. An appraisal keeps the framework
--     version it started with, so a new version is never applied to an appraisal already under way or finished.
--   * A proposed rule is shown as proposed and enforces nothing. T-TESS 2 is in the library as a pilot: only a
--     district that attests TEA named it a pilot system may approve it, until adopted rules say otherwise.
--   * The library holds the names of domains, dimensions and indicators as the source lists them. It does not hold
--     the State's descriptor text; a district loads that from the published rubric before it approves its copy.
--   * No one appraises themselves. No composite score is computed anywhere.

insert into stacks (id, name) values ('elevate', 'Elevate') on conflict (id) do nothing;
insert into stack_catalog (app_id, name, default_chief, status, sort)
  values ('elevate', 'Elevate Stack', 'cao', 'live', 28) on conflict (app_id) do nothing;
insert into catalog_departments (department_id, app_id, department_name, stack_id, sort)
  values ('educator_effectiveness', 'elevate', 'Educator Effectiveness', 'elevate', 1) on conflict (department_id) do nothing;

-- ------------------------------------------------------------------ authority and settings
insert into authority_rules (action, role_min, level_min, note, org_id)
select x.a, x.r, x.l, x.n, o.id from organizations o, (values
  ('elevate.office.view',       'Clerk', null::int, 'Educator Effectiveness: see cycles, assignments, frameworks and district trends'),
  ('elevate.office.view',       null, 4, 'Chiefs and the superintendent see district trends in Elevate'),
  ('elevate.office.manage',     'Specialist', null, 'Educator Effectiveness Specialist and above: cycles, assignments, appraiser authorizations, instructional priorities'),
  ('elevate.framework.draft',   'Specialist', null, 'Educator Effectiveness Specialist and above draft a framework and its governance record'),
  ('elevate.framework.approve', 'Director', null, 'The Director of Educator Effectiveness approves a framework someone else drafted'),
  ('elevate.appraise',          null, 1, 'Staff record observations, feedback and ratings only for the people they are assigned to appraise'),
  ('elevate.self',              null, 1, 'Staff see and answer their own appraisal')) x(a, r, l, n)
 where not exists (select 1 from authority_rules r where r.org_id = o.id and r.action = x.a and r.role_min is not distinct from x.r and r.level_min is not distinct from x.l);
update authority_rules set department = 'educator_effectiveness' where action like 'elevate.%' and role_min is not null and department is null
   and exists (select 1 from org_units u where u.org_id = authority_rules.org_id and u.id = 'educator_effectiveness');

insert into settings (org_id, key, value, basis, category, label, value_type, owner)
select o.id, v.key, v.value, v.basis, 'Elevate', v.label, v.value_type, 'department:educator_effectiveness'
  from organizations o, (values
  ('elevate_min_group', '5'::jsonb, 'A district choice for privacy. No law sets the number. A group smaller than this is never shown in a trend, so no one''s rating can be read from a total.', 'Smallest group shown in a trend (people)', 'number'),
  ('elevate_formative_in_appraisal', '"no"'::jsonb, 'A district choice, to match its adopted appraisal policy. "no": a walkthrough or coaching visit is never appraisal evidence. "appraiser_marks_each": the appraiser may mark one, with a reason the employee sees. Nothing moves on its own.', 'May a coaching visit be used as appraisal evidence (no, or appraiser_marks_each)', 'text'),
  ('elevate_feedback_target_days', '5'::jsonb, 'A district target, not a statutory date. The conference dates the State sets for T-TESS have not been read into the system: pause and confirm them in the adopted rule.', 'Days the district aims to share feedback within, after a visit', 'number'),
  ('elevate_require_authorization', 'true'::jsonb, 'A district choice. When on, a person is assigned as appraiser only with a current authorization on file for that framework. Who may appraise is set by the adopted rule and district policy: pause and confirm.', 'Assign only appraisers with a current authorization on file', 'boolean')
  ) v(key, value, basis, label, value_type)
 where not exists (select 1 from settings s where s.org_id = o.id and s.key = v.key);

-- ------------------------------------------------------------------ the global library (universal data)
-- What the State publishes: the same for every district, no district may change it, only migrations write it.
create table elv_sources (
  id text primary key, citation text not null, title text not null,
  kind text not null check (kind in ('Statute', 'Adopted rule', 'Proposed rule', 'Agency letter', 'Agency resource')),
  status text not null check (status in ('In effect', 'Proposed', 'Guidance', 'Pilot')),
  applies_to text not null, url text not null,
  read_on date,                 -- the day this build read it at the source; null means it was not read
  read text,                    -- what was read
  says text,                    -- what the system takes from it, in plain words
  sort int not null default 0
);
create table elv_library (
  key text primary key, name text not null, short text not null,
  kind text not null check (kind in ('teacher', 'principal')),
  version text not null,
  status text not null check (status in ('In effect', 'Pilot')),
  source text not null references elv_sources(id),
  adoptable boolean not null,   -- false until everything a rating needs has been read from the source
  gate text check (gate in ('pilot')),
  levels jsonb not null default '[]',      -- [{rank, name}], highest rank is the highest level
  structure jsonb not null,                -- [{code, name, dimensions: [{code, name, guiding, applies_note, indicators: [name]}]}]
  read_on date not null, note text not null
);
do $$
declare t text;
begin
  foreach t in array array['elv_sources', 'elv_library'] loop
    execute format('alter table %I enable row level security', t);
    execute format('create policy %I on %I for select to authenticated using (true)', t || '_read', t);
    execute format('revoke all on %I from public, anon', t);
    execute format('revoke insert, update, delete, truncate on %I from k12_app, authenticated', t);
    execute format('grant select on %I to authenticated, k12_app', t);
  end loop;
end $$;

insert into elv_sources (id, citation, title, kind, status, applies_to, url, read_on, read, says, sort) values
 ('tec-21.351', 'Educ. Code § 21.351', 'Recommended appraisal process and performance criteria', 'Statute', 'In effect', 'Teachers',
  'https://statutes.capitol.texas.gov/Docs/ED/htm/ED.21.htm', null, null,
  'TEA names it as the basis of the commissioner''s recommended teacher appraisal system. The section itself was not read in this build. Pause and confirm.', 10),
 ('tec-21.352', 'Educ. Code § 21.352', 'Local role in the appraisal process', 'Statute', 'In effect', 'Teachers',
  'https://statutes.capitol.texas.gov/Docs/ED/htm/ED.21.htm', null, null,
  '19 TAC 150.1001 says a district that uses a local system follows this section. The section itself was not read in this build. Pause and confirm.', 11),
 ('tec-21.354', 'Educ. Code § 21.354', 'Appraisal of certain administrators', 'Statute', 'In effect', 'Principals and other administrators',
  'https://statutes.capitol.texas.gov/Docs/ED/htm/ED.21.htm', null, null,
  'TEA names it as the basis of administrator appraisal. The section itself was not read in this build. Pause and confirm.', 12),
 ('tec-21.3541', 'Educ. Code § 21.3541', 'Appraisal and professional development system for principals', 'Statute', 'In effect', 'Principals',
  'https://statutes.capitol.texas.gov/Docs/ED/htm/ED.21.htm', null, null, 'Not read in this build. Pause and confirm.', 13),
 ('tac-150-aa', '19 TAC ch. 150, subch. AA', 'Teacher Appraisal, sections 150.1001 to 150.1008', 'Adopted rule', 'In effect', 'Teachers appraised under T-TESS; 150.1007 for local systems',
  'https://tea.texas.gov/laws-and-rules/texas-administrative-code/19-tac-chapter-150', date '2026-12-09', 'The list of sections and their titles on TEA''s chapter page. The text of each section was not read.',
  'Eight sections: general provisions, assessment of performance, appraisals and conferences, response and appeals, appraiser qualifications, orientation, alternatives, submissions. No date or count from them is in the system.', 20),
 ('tac-150-1001-g', '19 TAC § 150.1001(g)', 'Pilot activities for developing or revising T-TESS', 'Adopted rule', 'In effect', 'Districts and charters TEA identifies as pilot systems',
  'https://www.sos.state.tx.us/texreg/archive/September252026/Adopted%20Rules/19.EDUCATION.html', date '2026-12-09', 'The adoption notice in the September 25, 2026 Texas Register (proposed at 51 TexReg 4327).',
  'The commissioner may identify districts and charters to take part in pilot activities. Elevate lets only a district that attests it is one approve a pilot framework.', 21),
 ('tac-150-bb', '19 TAC ch. 150, subch. BB', 'Administrator Appraisal, sections 150.1021 to 150.1028', 'Adopted rule', 'In effect', 'Principals; 150.1028 for campus administrators other than principals',
  'https://tea.texas.gov/laws-and-rules/texas-administrative-code/19-tac-chapter-150', date '2026-12-09', 'The list of sections and their titles on TEA''s chapter page. The text of each section was not read.',
  'Section 150.1028 treats campus administrators other than principals separately, so a principal framework is never applied to an assistant principal on its own.', 22),
 ('tac-150-cc', '19 TAC ch. 150, subch. CC', 'Superintendent Appraisal, section 150.1031', 'Adopted rule', 'In effect', 'Superintendents',
  'https://tea.texas.gov/laws-and-rules/texas-administrative-code/19-tac-chapter-150', date '2026-12-09', 'The section title on TEA''s chapter page.', 'Not built. Listed so the matrix is whole.', 23),
 ('tac-150-dd', '19 TAC ch. 150, subch. DD', 'Teacher Incentive Allotment, sections 150.1041 to 150.1043', 'Adopted rule', 'In effect', 'Districts with a local teacher designation system',
  'https://tea.texas.gov/laws-and-rules/texas-administrative-code/19-tac-chapter-150', date '2026-12-09', 'The list of sections and their titles on TEA''s chapter page. The text of each section was not read.',
  'Not built. A designation system is separate from the appraisal framework; no designation is predicted or awarded here.', 24),
 ('texreg-2026-12-04', '51 TexReg (Dec. 4, 2026), 19 TAC §§ 150.1001-150.1005, 150.1007', 'Proposed amendments for T-TESS 2', 'Proposed rule', 'Proposed', 'Teachers appraised under T-TESS',
  'https://www.sos.texas.gov/texas-register/html/current-issues', date '2026-12-09', 'The contents of the December 4, 2026 issue, which lists the proposal. The proposed text was not read; what it would change is known here only from news reports.',
  'Proposed, not adopted. Comments were reported open to January 4, 2027. Nothing in Elevate is counted, required or changed because of it.', 30),
 ('taa-2026-11-12', 'TEA, To the Administrator Addressed, Nov. 12, 2026', 'T-TESS 2 Update and Implementation Survey', 'Agency letter', 'Guidance', 'Districts using T-TESS',
  'https://tea.texas.gov/taa-letters/t-tess-2-update-and-implementation-survey', date '2026-12-09', 'The whole letter page.',
  '2026-27 is the pilot and preparation year (15 school systems). 2027-28 is the recommended implementation year. 2028-29 is the full statewide transition. The training model in the letter is labelled proposed and may change. The pilot rubric is still being refined.', 31),
 ('ttess-rubric', 'Teach for Texas', 'T-TESS rubric: domains, dimensions and performance levels', 'Agency resource', 'In effect', 'Teachers appraised under T-TESS',
  'https://www.teachfortexas.org/', date '2026-12-09', 'The names of the four domains, sixteen dimensions and five levels.', 'Loaded into the library as T-TESS. Descriptor text is not copied; read it in the published rubric.', 40),
 ('ttess2-pilot-rubric', 'Teach for Texas', 'T-TESS 2 Pilot Rubric', 'Agency resource', 'Pilot', 'Pilot systems in 2026-27',
  'https://teachfortexas.org/Resource_Files/Evaluation_Process/T-TESS_2_Pilot_Rubric.pdf', date '2026-12-09', 'The names of the four domains, their dimensions and indicators, and five levels. Eleven dimensions were found in the document as read.',
  'Loaded into the library as a pilot, as read. Other descriptions of T-TESS 2 count twelve dimensions; eleven were found in the pilot rubric. Pause and confirm against the rubric itself. TEA says it is still being refined, so the final rubric may differ.', 41),
 ('tpess-standards', 'T-PESS', 'Texas Principal Standards and indicators', 'Agency resource', 'In effect', 'Principals appraised under T-PESS',
  'https://tpess.org/principal/standards', date '2026-12-09', 'The names of the five standards and their indicators. The performance levels and the yearly process were not read.',
  'Loaded into the library for reading. It cannot be adopted until its performance levels are read from the published rubric.', 42);

insert into elv_library (key, name, short, kind, version, status, source, adoptable, gate, levels, structure, read_on, note) values
('ttess', 'Texas Teacher Evaluation and Support System', 'T-TESS', 'teacher', '2016', 'In effect', 'ttess-rubric', true, null,
 '[{"rank":5,"name":"Distinguished"},{"rank":4,"name":"Accomplished"},{"rank":3,"name":"Proficient"},{"rank":2,"name":"Developing"},{"rank":1,"name":"Improvement Needed"}]',
 '[{"code":"1","name":"Planning","dimensions":[{"code":"1.1","name":"Standards and Alignment"},{"code":"1.2","name":"Data and Assessment"},{"code":"1.3","name":"Knowledge of Students"},{"code":"1.4","name":"Activities"}]},
   {"code":"2","name":"Instruction","dimensions":[{"code":"2.1","name":"Achieving Expectations"},{"code":"2.2","name":"Content Knowledge and Expertise"},{"code":"2.3","name":"Communication"},{"code":"2.4","name":"Differentiation"},{"code":"2.5","name":"Monitor and Adjust"}]},
   {"code":"3","name":"Learning Environment","dimensions":[{"code":"3.1","name":"Classroom Environment, Routines and Procedures"},{"code":"3.2","name":"Managing Student Behavior"},{"code":"3.3","name":"Classroom Culture"}]},
   {"code":"4","name":"Professional Practices and Responsibilities","dimensions":[{"code":"4.1","name":"Professional Demeanor and Ethics"},{"code":"4.2","name":"Goal Setting"},{"code":"4.3","name":"Professional Development"},{"code":"4.4","name":"School Community Involvement"}]}]',
 date '2026-12-09', 'The version label is Elevate''s own, for the rubric in use since the 2016-17 school year. Dimension numbers follow the usual numbering; the source page lists the names in this order without numbers.'),
('ttess2-pilot', 'Texas Teacher Evaluation and Support System 2 (pilot rubric)', 'T-TESS 2 pilot', 'teacher', '2026-27 pilot', 'Pilot', 'ttess2-pilot-rubric', true, 'pilot',
 '[{"rank":5,"name":"Distinguished"},{"rank":4,"name":"Accomplished"},{"rank":3,"name":"Proficient"},{"rank":2,"name":"Developing"},{"rank":1,"name":"Improvement Needed"}]',
 '[{"code":"D1","name":"Instructional Preparation","dimensions":[
     {"code":"D1.A","name":"Lesson Design","applies_note":"The pilot rubric applies this dimension only to teachers not using State Board-approved high-quality instructional materials.","indicators":["TEKS and ELPS Aligned Lessons","Research Based Activities","Connection to Prior Knowledge (Schema)","Student Practice and Metacognition","Curriculum Evaluation and Selection"]},
     {"code":"D1.B","name":"Instructional Internalization","indicators":["Lesson Internalization","Scope and Sequence Pacing","Adjustments while Maintaining Rigor"]},
     {"code":"D1.C","name":"Supporting All Learners","indicators":["Planned Differentiation","Evidence Based Support","Adjusting Instruction with Colleagues"]}]},
   {"code":"D2","name":"Instructional Delivery","dimensions":[
     {"code":"D2.A","name":"Instructional Alignment","indicators":["Alignment to Objective","Pacing and Structure","Questions and Tasks","Instructional and Individualized Supports"]},
     {"code":"D2.B","name":"Instructional Content","indicators":["Content Knowledge and Academic Language","Prior Knowledge","Clarity of Instruction","Student Practice and Cognitive Work"]},
     {"code":"D2.C","name":"Monitoring and Responding to Student Learning","indicators":["Student Progress","Checks for Understanding","Monitoring and Responding"]}]},
   {"code":"D3","name":"Learning Environment","dimensions":[
     {"code":"D3.A","name":"Efficient Routines","indicators":["Classroom Management","Classroom Environment","Routines and Maximizing Instructional Time"]},
     {"code":"D3.B","name":"Student Persistence","indicators":["Expectations for Behavior and Learning","Student Engagement"]}]},
   {"code":"D4","name":"Professional Practices and Responsibilities","dimensions":[
     {"code":"D4.A","name":"Professional Behavior","indicators":["Laws and Policies","Safe, Ethical, and Legal Practices with Technology","Accurate Records","Campus and District Systems","Instructional Collaboration"]},
     {"code":"D4.B","name":"Goal Setting, Self-Reflection, and Professional Development","indicators":["Professional Goal Setting","Professional Development","Professional Learning Collaboration"]},
     {"code":"D4.C","name":"Communication and Partnership","indicators":["Instructional Engagement","Campus Engagement"]}]}]',
 date '2026-12-09', 'A pilot. Eleven dimensions were found in the pilot rubric as read on December 9, 2026; other descriptions of T-TESS 2 count twelve, so pause and confirm against the rubric itself before approving. TEA says the rubric is still being refined. Only a district TEA named as a pilot system approves it (19 TAC 150.1001(g)); the rules that would open it to every district were proposed on December 4, 2026 and are not adopted.'),
('tpess', 'Texas Principal Evaluation and Support System', 'T-PESS', 'principal', 'As published', 'In effect', 'tpess-standards', false, null, '[]',
 '[{"code":"1","name":"Instructional Leadership","dimensions":[{"code":"1a","name":"Rigorous and aligned curriculum and assessment"},{"code":"1b","name":"Effective instructional practices"},{"code":"1c","name":"Data-driven instruction and interventions"},{"code":"1d","name":"Maximize learning for all students"}]},
   {"code":"2","name":"Human Capital","dimensions":[{"code":"2a","name":"Targeted selection, placement, and retention"},{"code":"2b","name":"Tailored development, feedback, and coaching"},{"code":"2c","name":"Staff collaboration and leadership"},{"code":"2d","name":"Systematic evaluation and supervision"}]},
   {"code":"3","name":"Executive Leadership","dimensions":[{"code":"3a","name":"Resiliency and change management"},{"code":"3b","name":"Commitment to ongoing learning"},{"code":"3c","name":"Communication and interpersonal skills"},{"code":"3d","name":"Ethical behavior"}]},
   {"code":"4","name":"School Culture","dimensions":[{"code":"4a","name":"Shared vision of high achievement"},{"code":"4b","name":"Culture of high expectations"},{"code":"4c","name":"Intentional family and community engagement"},{"code":"4d","name":"Safe school environment"},{"code":"4e","name":"Discipline"}]},
   {"code":"5","name":"Strategic Operations","dimensions":[{"code":"5a","name":"Strategic planning"},{"code":"5b","name":"Maximized learning time"},{"code":"5c","name":"Tactical resource management"},{"code":"5d","name":"Policy implementation and advocacy"}]}]',
 date '2026-12-09', 'The five standards and their indicators are loaded. The performance levels were not read from the published rubric, so nothing can be rated with it yet: pause and confirm. A district that needs it now builds a local copy and enters the levels from the rubric itself.');

-- ------------------------------------------------------------------ a district's frameworks
create table elv_frameworks (
  id uuid primary key default gen_random_uuid(),
  name text not null check (length(trim(name)) >= 3), short text not null,
  kind text not null check (kind in ('Teacher', 'Principal', 'Campus administrator', 'Other employee group')),
  origin text not null check (origin in ('State library', 'Local')),
  library_key text references elv_library(key),
  version text not null,
  status text not null default 'Draft' check (status in ('Draft', 'Active', 'Retired')),
  effective_from date, effective_to date,
  -- the governance record: what the district did to adopt it, in the district's words, and the board's document
  governance jsonb not null default '{}', board_document uuid references documents(id),
  structure_sha256 text,                     -- the seal, set once at approval
  drafted_by uuid references people(id), approved_by uuid references people(id), approved_at timestamptz, retired_at timestamptz,
  replaces uuid references elv_frameworks(id),
  sample boolean not null default false, created_at timestamptz not null default now(),
  check ((origin = 'State library') = (library_key is not null)),
  check (effective_to is null or effective_from is null or effective_from <= effective_to)
);
create table elv_framework_levels (
  framework uuid not null references elv_frameworks(id), rank int not null check (rank between 1 and 9), name text not null,
  primary key (framework, rank)
);
create table elv_framework_items (
  id uuid primary key default gen_random_uuid(),
  framework uuid not null references elv_frameworks(id),
  kind text not null check (kind in ('domain', 'dimension', 'indicator')),
  code text not null, parent text, name text not null, guiding text, applies_note text,
  descriptors jsonb not null default '{}',   -- {"<rank>": "text"}: the district loads these from the published rubric
  sort int not null default 0,
  unique (framework, code), check ((kind = 'domain') = (parent is null))
);
select _org_table(t) from unnest(array['elv_frameworks', 'elv_framework_levels', 'elv_framework_items']::regclass[]) t;
select _legal_hold_guard_on('elv_frameworks'::regclass);
create unique index elv_frameworks_version on elv_frameworks (org_id, short, version);
create index on elv_framework_items (framework, kind, sort);
revoke select on elv_frameworks, elv_framework_levels, elv_framework_items from authenticated;

-- An approved framework is never edited: not its parts, not its levels, not its own identity.
create or replace function _elv_framework_sealed() returns trigger language plpgsql set search_path = public as $$
declare f uuid := case when tg_op = 'DELETE' then old.framework else new.framework end; st text;
begin
  if current_setting('k12.cloning', true) = 'on' then return coalesce(new, old); end if;   -- a demo sandbox being copied (0180)
  -- When a whole organization is deleted (only a sandbox can be) the rows go with it, as with the legal hold guard (0070, 0183).
  if tg_op = 'DELETE' and not exists (select 1 from organizations where id = old.org_id) then return old; end if;
  select status into st from elv_frameworks where id = f;
  if st is distinct from 'Draft' then
    raise exception 'An approved framework is never edited. Start a new version.' using errcode = 'check_violation';
  end if;
  return case when tg_op = 'DELETE' then old else new end;
end $$;
create trigger elv_items_sealed before insert or update or delete on elv_framework_items for each row execute function _elv_framework_sealed();
create trigger elv_levels_sealed before insert or update or delete on elv_framework_levels for each row execute function _elv_framework_sealed();
create or replace function _elv_framework_keep() returns trigger language plpgsql set search_path = public as $$
begin
  if current_setting('k12.cloning', true) = 'on' then return coalesce(new, old); end if;   -- a demo sandbox being copied (0180)
  if old.status <> 'Draft' and (new.name, new.short, new.kind, new.origin, new.library_key, new.version, new.structure_sha256, new.effective_from, new.governance, new.board_document, new.drafted_by, new.approved_by)
       is distinct from (old.name, old.short, old.kind, old.origin, old.library_key, old.version, old.structure_sha256, old.effective_from, old.governance, old.board_document, old.drafted_by, old.approved_by) then
    raise exception 'An approved framework is never edited. Start a new version.' using errcode = 'check_violation';
  end if;
  if old.status = 'Retired' and new.status <> 'Retired' then raise exception 'A retired framework stays retired.' using errcode = 'check_violation'; end if;
  return new;
end $$;
create trigger elv_framework_keep before update on elv_frameworks for each row execute function _elv_framework_keep();

-- ------------------------------------------------------------------ cycles, appraisers, appraisals
create table elv_cycles (
  id uuid primary key default gen_random_uuid(), name text not null check (length(trim(name)) >= 3),
  starts date not null, ends date not null, status text not null default 'Open' check (status in ('Planned', 'Open', 'Closed')),
  created_by uuid references people(id), created_at timestamptz not null default now(), check (starts < ends)
);
-- A person's authorization to appraise under a framework: the certificate or training the district has on file.
create table elv_appraisers (
  id uuid primary key default gen_random_uuid(), person uuid not null references people(id),
  framework_short text not null,               -- the framework it is for, by its short name ("T-TESS")
  credential text not null check (length(trim(credential)) >= 3), certified_on date not null, expires_on date,
  document uuid references documents(id), recorded_by uuid references people(id), created_at timestamptz not null default now(),
  check (expires_on is null or certified_on <= expires_on)
);
create table elv_evaluations (
  id uuid primary key default gen_random_uuid(),
  cycle uuid not null references elv_cycles(id), employee uuid not null references people(id), appraiser uuid not null references people(id),
  framework uuid not null references elv_frameworks(id),
  campus text, role_label text,   -- an org unit of kind campus (Core)
  status text not null default 'Assigned' check (status in ('Assigned', 'In progress', 'Summative shared', 'Acknowledged', 'Closed')),
  summative_shared_at timestamptz, acknowledged_at timestamptz, closed_at timestamptz, closed_by uuid references people(id),
  assigned_by uuid references people(id), sample boolean not null default false, created_at timestamptz not null default now(),
  check (employee <> appraiser)
);
create table elv_events (
  id bigserial primary key, evaluation uuid not null references elv_evaluations(id),
  kind text not null, detail text not null, data jsonb not null default '{}', by uuid references people(id), at timestamptz not null default now()
);
select _org_table(t) from unnest(array['elv_cycles', 'elv_appraisers', 'elv_evaluations', 'elv_events']::regclass[]) t;
select _legal_hold_guard_on(t) from unnest(array['elv_evaluations', 'elv_events']::regclass[]) t;
create unique index elv_cycles_name on elv_cycles (org_id, name);
create unique index elv_evaluations_one on elv_evaluations (cycle, employee, framework);
create index on elv_evaluations (appraiser, status);
create index on elv_evaluations (employee);
create index on elv_events (evaluation, at);
create index on elv_appraisers (person);
revoke select on elv_cycles, elv_appraisers, elv_evaluations, elv_events from authenticated;

-- An appraisal keeps its framework version, its employee and its cycle. A closed appraisal does not change.
create or replace function _elv_evaluation_keep() returns trigger language plpgsql set search_path = public as $$
begin
  if current_setting('k12.cloning', true) = 'on' then return coalesce(new, old); end if;   -- a demo sandbox being copied (0180)
  if (new.framework, new.employee, new.cycle) is distinct from (old.framework, old.employee, old.cycle) then
    raise exception 'An appraisal keeps the framework version, the employee and the cycle it started with.' using errcode = 'check_violation';
  end if;
  if old.status = 'Closed' then raise exception 'A closed appraisal is not changed.' using errcode = 'check_violation'; end if;
  return new;
end $$;
create trigger elv_evaluation_keep before update on elv_evaluations for each row execute function _elv_evaluation_keep();
create or replace function _elv_history_only_grows() returns trigger language plpgsql set search_path = public as $$
begin
  -- When a whole organization is deleted (only a sandbox can be) the rows go with it, as with the legal hold guard (0070, 0183).
  if tg_op = 'DELETE' and not exists (select 1 from organizations where id = old.org_id) then return old; end if;
  raise exception 'The history of an appraisal is never edited or removed.' using errcode = 'check_violation';
end $$;
create trigger elv_history_only_grows before update or delete on elv_events for each row execute function _elv_history_only_grows();

-- ------------------------------------------------------------------ helpers
create or replace function _elv_can(p_action text) returns boolean language sql stable security definer set search_path = public as $$
  select check_authority(current_person_id(), p_action, 'educator_effectiveness') is null
$$;
create or replace function _elv_today() returns date language sql stable security definer set search_path = public as $$
  select (now() at time zone coalesce(nullif(_setting('district_timezone') #>> '{}', ''), 'America/Chicago'))::date
$$;
create or replace function _elv_log(p_evaluation uuid, p_kind text, p_detail text, p_data jsonb default '{}') returns void language sql security definer set search_path = public as $$
  insert into elv_events (evaluation, kind, detail, data, by) values (p_evaluation, p_kind, p_detail, coalesce(p_data, '{}'), current_person_id())
$$;
-- The campus a person works at, from the org chart (Core). Null when they hold no campus role.
create or replace function _elv_campus_of(p_person uuid) returns text language sql stable security definer set search_path = public as $$
  select u.id from role_assignments ra join org_units u on u.id = ra.department_id
   where ra.person_id = p_person and u.kind = 'campus' and assignment_active(ra) order by ra.starts nulls last, u.id limit 1
$$;
-- Who leads a person's work, apart from the appraiser: the head of their campus, or the chief over it.
create or replace function _elv_leads(p_campus text) returns boolean language sql stable security definer set search_path = public as $$
  select p_campus is not null and (exists (select 1 from org_units u where u.id = p_campus and u.head_person = current_person_id()) or chief_over(current_person_id(), p_campus))
$$;
-- A framework's parts as one tree, for a screen and for the seal.
create or replace function _elv_tree(p_framework uuid) returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('code', d.code, 'name', d.name,
      'dimensions', (select coalesce(jsonb_agg(jsonb_build_object('code', m.code, 'name', m.name, 'guiding', m.guiding, 'applies_note', m.applies_note, 'descriptors', m.descriptors,
          'indicators', (select coalesce(jsonb_agg(jsonb_build_object('code', i.code, 'name', i.name) order by i.sort, i.code), '[]') from elv_framework_items i where i.framework = p_framework and i.kind = 'indicator' and i.parent = m.code))
          order by m.sort, m.code), '[]') from elv_framework_items m where m.framework = p_framework and m.kind = 'dimension' and m.parent = d.code)) order by d.sort, d.code), '[]')
    from elv_framework_items d where d.framework = p_framework and d.kind = 'domain'
$$;
create or replace function _elv_levels(p_framework uuid) returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('rank', rank, 'name', name) order by rank desc), '[]') from elv_framework_levels where framework = p_framework
$$;
revoke all on function _elv_can(text), _elv_today(), _elv_log(uuid, text, text, jsonb), _elv_campus_of(uuid), _elv_leads(text), _elv_tree(uuid), _elv_levels(uuid) from public, anon, authenticated;

-- ------------------------------------------------------------------ frameworks
-- Copy what the State publishes into a draft of the district's own. Nothing is rated with a draft.
create or replace function elevate_framework_adopt(p_library text) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('elevate.framework.draft', 'educator_effectiveness'); l elv_library; fid uuid; d jsonb; m jsonb; i text; n int := 0; k int; j int;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into l from elv_library where key = p_library;
  if not found then return refuse('elevate.framework.draft', 'No such framework in the library.'); end if;
  if not l.adoptable then return refuse('elevate.framework.draft', format('Pause and confirm. %s', l.note)); end if;
  if exists (select 1 from elv_frameworks where library_key = l.key and version = l.version and status <> 'Retired') then
    return refuse('elevate.framework.draft', format('The district already has %s, version %s.', l.short, l.version)); end if;
  insert into elv_frameworks (name, short, kind, origin, library_key, version, drafted_by)
    values (l.name, l.short, case l.kind when 'teacher' then 'Teacher' else 'Principal' end, 'State library', l.key, l.version, current_person_id()) returning id into fid;
  insert into elv_framework_levels (framework, rank, name) select fid, (x ->> 'rank')::int, x ->> 'name' from jsonb_array_elements(l.levels) x;
  for d in select * from jsonb_array_elements(l.structure) loop
    n := n + 1; k := 0;
    insert into elv_framework_items (framework, kind, code, name, sort) values (fid, 'domain', d ->> 'code', d ->> 'name', n);
    for m in select * from jsonb_array_elements(d -> 'dimensions') loop
      k := k + 1; j := 0;
      insert into elv_framework_items (framework, kind, code, parent, name, guiding, applies_note, sort)
        values (fid, 'dimension', m ->> 'code', d ->> 'code', m ->> 'name', m ->> 'guiding', m ->> 'applies_note', k);
      for i in select * from jsonb_array_elements_text(coalesce(m -> 'indicators', '[]')) loop
        j := j + 1;
        insert into elv_framework_items (framework, kind, code, parent, name, sort) values (fid, 'indicator', (m ->> 'code') || '.' || j, m ->> 'code', i, j);
      end loop;
    end loop;
  end loop;
  return a || jsonb_build_object('id', fid);
end $$;

-- A local framework's header, or the governance record of any draft. p_id null starts a local framework.
create or replace function elevate_framework_save(p_id uuid, p_fields jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('elevate.framework.draft', 'educator_effectiveness'); f jsonb := coalesce(p_fields, '{}'); r elv_frameworks; fid uuid := p_id; g jsonb;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_id is null then
    if length(coalesce(trim(f ->> 'name'), '')) < 3 or length(coalesce(trim(f ->> 'short'), '')) < 2 or length(coalesce(trim(f ->> 'version'), '')) < 1 then
      return refuse('elevate.framework.draft', 'Give the framework a name, a short name and a version.'); end if;
    if coalesce(f ->> 'kind', '') not in ('Teacher', 'Principal', 'Campus administrator', 'Other employee group') then return refuse('elevate.framework.draft', 'Say who it is for: teachers, principals, campus administrators or another employee group.'); end if;
    if trim(f ->> 'short') ~* '^t-?[tp]ess' then return refuse('elevate.framework.draft', 'A local framework is not named T-TESS or T-PESS. Those names belong to the State''s systems; adopt them from the library.'); end if;
    if exists (select 1 from elv_frameworks where short = trim(f ->> 'short') and version = trim(f ->> 'version')) then return refuse('elevate.framework.draft', 'That short name and version are already used.'); end if;
    insert into elv_frameworks (name, short, kind, origin, version, drafted_by)
      values (trim(f ->> 'name'), trim(f ->> 'short'), f ->> 'kind', 'Local', trim(f ->> 'version'), current_person_id()) returning id into fid;
  end if;
  select * into r from elv_frameworks where id = fid;
  if not found then return refuse('elevate.framework.draft', 'No such framework.'); end if;
  if r.status <> 'Draft' then return refuse('elevate.framework.draft', 'An approved framework is never edited. Start a new version.'); end if;
  if nullif(f ->> 'board_document', '') is not null and not exists (select 1 from documents where id = (f ->> 'board_document')::uuid) then return refuse('elevate.framework.draft', 'No such document.'); end if;
  -- the governance record: only these keys, each in the district's own words
  g := r.governance || (select coalesce(jsonb_object_agg(k, nullif(trim(f ->> k), '')), '{}') from unnest(array['policy_reference', 'board_action', 'district_committee', 'campus_committees',
        'superintendent_recommendation', 'criteria_statement', 'esc_submission', 'pilot_participant']) k where f ? k);
  update elv_frameworks set governance = jsonb_strip_nulls(g),
      effective_from = case when f ? 'effective_from' then nullif(f ->> 'effective_from', '')::date else effective_from end,
      board_document = case when f ? 'board_document' then nullif(f ->> 'board_document', '')::uuid else board_document end where id = fid;
  return a || jsonb_build_object('id', fid);
end $$;

-- One part of a draft: a domain, a dimension or an indicator. In a copy of a State framework only the descriptor
-- text can be entered, from the published rubric; its names and codes are the State's.
create or replace function elevate_framework_item(p_framework uuid, p_fields jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('elevate.framework.draft', 'educator_effectiveness'); f jsonb := coalesce(p_fields, '{}'); r elv_frameworks; c text := trim(f ->> 'code'); ex elv_framework_items; pk text;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into r from elv_frameworks where id = p_framework;
  if not found then return refuse('elevate.framework.draft', 'No such framework.'); end if;
  if r.status <> 'Draft' then return refuse('elevate.framework.draft', 'An approved framework is never edited. Start a new version.'); end if;
  if coalesce(c, '') = '' then return refuse('elevate.framework.draft', 'Give the part a code, such as 2.3.'); end if;
  select * into ex from elv_framework_items where framework = p_framework and code = c;
  if f ? 'descriptors' and (jsonb_typeof(f -> 'descriptors') <> 'object' or exists (select 1 from jsonb_object_keys(f -> 'descriptors') k where not exists (select 1 from elv_framework_levels l where l.framework = p_framework and l.rank::text = k))) then
    return refuse('elevate.framework.draft', 'Descriptors are entered one per performance level of this framework.'); end if;
  if r.origin = 'State library' then
    if ex.id is null or f ?| array['name', 'kind', 'parent'] then return refuse('elevate.framework.draft', 'The names and codes of a State framework are the State''s. Only its descriptor text is entered here, from the published rubric.'); end if;
    update elv_framework_items set descriptors = coalesce(f -> 'descriptors', descriptors) where id = ex.id;
    return a;
  end if;
  if coalesce(f ->> 'kind', ex.kind, '') not in ('domain', 'dimension', 'indicator') then return refuse('elevate.framework.draft', 'A part is a domain, a dimension or an indicator.'); end if;
  if length(coalesce(trim(f ->> 'name'), ex.name, '')) < 2 then return refuse('elevate.framework.draft', 'Give the part a name.'); end if;
  pk := case when coalesce(f ->> 'kind', ex.kind) = 'domain' then null else coalesce(nullif(trim(f ->> 'parent'), ''), ex.parent) end;
  if coalesce(f ->> 'kind', ex.kind) <> 'domain' and not exists (select 1 from elv_framework_items p where p.framework = p_framework and p.code = pk
       and p.kind = case coalesce(f ->> 'kind', ex.kind) when 'dimension' then 'domain' else 'dimension' end) then
    return refuse('elevate.framework.draft', 'A dimension sits in a domain, and an indicator in a dimension. Add the one above it first.'); end if;
  insert into elv_framework_items (framework, kind, code, parent, name, guiding, applies_note, descriptors, sort)
    values (p_framework, f ->> 'kind', c, pk, trim(f ->> 'name'), nullif(trim(f ->> 'guiding'), ''), nullif(trim(f ->> 'applies_note'), ''), coalesce(f -> 'descriptors', '{}'), coalesce((f ->> 'sort')::int, 0))
  on conflict (framework, code) do update set name = coalesce(nullif(trim(f ->> 'name'), ''), elv_framework_items.name), guiding = case when f ? 'guiding' then nullif(trim(f ->> 'guiding'), '') else elv_framework_items.guiding end,
      applies_note = case when f ? 'applies_note' then nullif(trim(f ->> 'applies_note'), '') else elv_framework_items.applies_note end,
      descriptors = coalesce(f -> 'descriptors', elv_framework_items.descriptors), sort = coalesce((f ->> 'sort')::int, elv_framework_items.sort);
  return a;
end $$;

-- A local framework's performance levels, lowest first. Replaces the draft's list.
create or replace function elevate_framework_levels(p_framework uuid, p_names text[]) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('elevate.framework.draft', 'educator_effectiveness'); r elv_frameworks;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into r from elv_frameworks where id = p_framework;
  if not found then return refuse('elevate.framework.draft', 'No such framework.'); end if;
  if r.status <> 'Draft' then return refuse('elevate.framework.draft', 'An approved framework is never edited. Start a new version.'); end if;
  if r.origin = 'State library' then return refuse('elevate.framework.draft', 'The performance levels of a State framework are the State''s.'); end if;
  if coalesce(cardinality(p_names), 0) not between 2 and 9 or exists (select 1 from unnest(p_names) n where length(coalesce(trim(n), '')) < 2) then
    return refuse('elevate.framework.draft', 'List between two and nine performance levels, lowest first.'); end if;
  delete from elv_framework_levels where framework = p_framework;
  insert into elv_framework_levels (framework, rank, name) select p_framework, o::int, trim(n) from unnest(p_names) with ordinality x(n, o);
  return a;
end $$;

-- What stands between a draft and approval. The same list is shown on the screen and enforced at approval.
create or replace function _elv_framework_gaps(p_framework uuid) returns text[] language plpgsql stable security definer set search_path = public as $$
declare r elv_frameworks; g jsonb; out text[] := '{}'; l elv_library;
begin
  select * into r from elv_frameworks where id = p_framework; g := r.governance;
  if (select count(*) from elv_framework_levels where framework = p_framework) < 2 then out := out || 'It has no performance levels.'::text; end if;
  if not exists (select 1 from elv_framework_items where framework = p_framework and kind = 'dimension') then out := out || 'It has no dimensions.'::text; end if;
  if exists (select 1 from elv_framework_items d where d.framework = p_framework and d.kind = 'domain' and not exists (select 1 from elv_framework_items m where m.framework = p_framework and m.parent = d.code)) then
    out := out || 'A domain has no dimensions.'::text; end if;
  if r.effective_from is null then out := out || 'The date it takes effect is not entered.'::text; end if;
  if g ->> 'policy_reference' is null then out := out || 'The adopted policy that names this appraisal system is not entered (for example DNA(LOCAL)).'::text; end if;
  if g ->> 'board_action' is null then out := out || 'The board action is not entered (meeting date and item).'::text; end if;
  if r.origin = 'Local' then
    if g ->> 'district_committee' is null then out := out || 'How the district-level planning and decision-making committee took part is not recorded.'::text; end if;
    if g ->> 'campus_committees' is null then out := out || 'How the campus-level planning and decision-making committees took part is not recorded.'::text; end if;
    if g ->> 'criteria_statement' is null then out := out || 'The statement of what the criteria cover is not recorded (for a teacher system: discipline management and the performance of the teacher''s students).'::text; end if;
    if r.board_document is null then out := out || 'The board''s adopted document is not attached.'::text; end if;
  else
    select * into l from elv_library where key = r.library_key;
    if l.gate = 'pilot' and g ->> 'pilot_participant' is null then
      out := out || 'This is a pilot framework. Record how TEA named the district a pilot system (19 TAC 150.1001(g)). The rules that would open it to every district are proposed, not adopted.'::text; end if;
  end if;
  return out;
end $$;
revoke all on function _elv_framework_gaps(uuid) from public, anon, authenticated;

-- Approval: by the Director, never by the person who drafted it. The structure is sealed with a fingerprint.
create or replace function elevate_framework_approve(p_id uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare r elv_frameworks; a jsonb; gaps text[]; seal text;
begin
  select * into r from elv_frameworks where id = p_id;
  if not found then return refuse('elevate.framework.approve', 'No such framework.'); end if;
  a := authorize('elevate.framework.approve', 'educator_effectiveness', null, array[r.drafted_by]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if r.status <> 'Draft' then return refuse('elevate.framework.approve', 'Only a draft is approved.'); end if;
  gaps := _elv_framework_gaps(p_id);
  if cardinality(gaps) > 0 then return refuse('elevate.framework.approve', 'Not ready to approve. ' || array_to_string(gaps, ' ')); end if;
  seal := encode(sha256(convert_to(jsonb_build_object('name', r.name, 'short', r.short, 'version', r.version, 'levels', _elv_levels(p_id), 'structure', _elv_tree(p_id))::text, 'UTF8')), 'hex');
  update elv_frameworks set status = 'Active', structure_sha256 = seal, approved_by = current_person_id(), approved_at = now() where id = p_id;
  perform write_audit('elevate.framework.approve', 'Allowed', format('%s, version %s, sealed %s', r.short, r.version, left(seal, 12)));
  perform _publish('elevate.framework.approved', jsonb_build_object('framework', p_id, 'short', r.short, 'version', r.version, 'effective_from', r.effective_from), null);
  return a || jsonb_build_object('fingerprint', seal);
end $$;

-- Retiring ends new assignments on a date. Appraisals already under it finish under it.
create or replace function elevate_framework_retire(p_id uuid, p_on date) returns jsonb language plpgsql security definer set search_path = public as $$
declare r elv_frameworks; a jsonb := authorize('elevate.framework.approve', 'educator_effectiveness');
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into r from elv_frameworks where id = p_id;
  if not found or r.status <> 'Active' then return refuse('elevate.framework.approve', 'Only an approved framework is retired.'); end if;
  if p_on is null or p_on < r.effective_from then return refuse('elevate.framework.approve', 'Give the last day it is used for new appraisals.'); end if;
  update elv_frameworks set effective_to = p_on, status = case when p_on < _elv_today() then 'Retired' else status end, retired_at = case when p_on < _elv_today() then now() end where id = p_id;
  return a;
end $$;

-- A new version starts as a draft copy. The approved one is untouched.
create or replace function elevate_framework_new_version(p_id uuid, p_version text) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('elevate.framework.draft', 'educator_effectiveness'); r elv_frameworks; fid uuid;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into r from elv_frameworks where id = p_id;
  if not found or r.status = 'Draft' then return refuse('elevate.framework.draft', 'A new version is started from an approved framework.'); end if;
  if r.origin = 'State library' then return refuse('elevate.framework.draft', 'A State framework changes only when the State publishes a new one. Adopt the new one from the library.'); end if;
  if length(coalesce(trim(p_version), '')) < 1 or exists (select 1 from elv_frameworks where short = r.short and version = trim(p_version)) then return refuse('elevate.framework.draft', 'Give the new version a label that is not already used.'); end if;
  insert into elv_frameworks (name, short, kind, origin, version, drafted_by, replaces) values (r.name, r.short, r.kind, 'Local', trim(p_version), current_person_id(), r.id) returning id into fid;
  insert into elv_framework_levels (framework, rank, name) select fid, rank, name from elv_framework_levels where framework = p_id;
  insert into elv_framework_items (framework, kind, code, parent, name, guiding, applies_note, descriptors, sort)
    select fid, kind, code, parent, name, guiding, applies_note, descriptors, sort from elv_framework_items where framework = p_id;
  return a || jsonb_build_object('id', fid);
end $$;

-- ------------------------------------------------------------------ cycles, appraisers, assignment
create or replace function elevate_cycle_save(p_id uuid, p_fields jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('elevate.office.manage', 'educator_effectiveness'); f jsonb := coalesce(p_fields, '{}'); cid uuid := p_id;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_id is null then
    if length(coalesce(trim(f ->> 'name'), '')) < 3 or nullif(f ->> 'starts', '') is null or nullif(f ->> 'ends', '') is null or (f ->> 'starts')::date >= (f ->> 'ends')::date then
      return refuse('elevate.office.manage', 'A cycle needs a name, a first day and a later last day.'); end if;
    if exists (select 1 from elv_cycles where name = trim(f ->> 'name')) then return refuse('elevate.office.manage', 'A cycle with that name exists.'); end if;
    insert into elv_cycles (name, starts, ends, status, created_by) values (trim(f ->> 'name'), (f ->> 'starts')::date, (f ->> 'ends')::date, coalesce(nullif(f ->> 'status', ''), 'Open'), current_person_id()) returning id into cid;
  else
    if coalesce(f ->> 'status', 'Open') not in ('Planned', 'Open', 'Closed') then return refuse('elevate.office.manage', 'A cycle is planned, open or closed.'); end if;
    if f ->> 'status' = 'Closed' and exists (select 1 from elv_evaluations where cycle = p_id and status <> 'Closed') then
      return refuse('elevate.office.manage', 'Appraisals in this cycle are still open. Close each one first.'); end if;
    update elv_cycles set status = coalesce(nullif(f ->> 'status', ''), status) where id = p_id;
    if not found then return refuse('elevate.office.manage', 'No such cycle.'); end if;
  end if;
  return a || jsonb_build_object('id', cid);
end $$;

create or replace function elevate_appraiser_save(p_fields jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('elevate.office.manage', 'educator_effectiveness'); f jsonb := coalesce(p_fields, '{}'); aid uuid;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if not exists (select 1 from people where id = nullif(f ->> 'person', '')::uuid and active and level between 1 and 5) then return refuse('elevate.office.manage', 'No such person.'); end if;
  if not exists (select 1 from elv_frameworks where short = f ->> 'framework_short') then return refuse('elevate.office.manage', 'Name one of the district''s frameworks.'); end if;
  if length(coalesce(trim(f ->> 'credential'), '')) < 3 or nullif(f ->> 'certified_on', '') is null then return refuse('elevate.office.manage', 'Enter the certificate or training on file and the date it was earned.'); end if;
  if (f ->> 'certified_on')::date > _elv_today() then return refuse('elevate.office.manage', 'The date earned cannot be in the future.'); end if;
  if nullif(f ->> 'expires_on', '') is not null and (f ->> 'expires_on')::date < (f ->> 'certified_on')::date then return refuse('elevate.office.manage', 'It expires before it was earned.'); end if;
  insert into elv_appraisers (person, framework_short, credential, certified_on, expires_on, document, recorded_by)
    values ((f ->> 'person')::uuid, f ->> 'framework_short', trim(f ->> 'credential'), (f ->> 'certified_on')::date, nullif(f ->> 'expires_on', '')::date, nullif(f ->> 'document', '')::uuid, current_person_id()) returning id into aid;
  return a || jsonb_build_object('id', aid);
end $$;

create or replace function _elv_authorized(p_person uuid, p_short text) returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from elv_appraisers x where x.person = p_person and x.framework_short = p_short and x.certified_on <= _elv_today() and (x.expires_on is null or x.expires_on >= _elv_today()))
$$;
revoke all on function _elv_authorized(uuid, text) from public, anon, authenticated;

-- Who appraises whom, under which approved framework. p_evaluation set means a new appraiser on an open appraisal.
create or replace function elevate_assign(p_cycle uuid, p_employee uuid, p_appraiser uuid, p_framework uuid, p_evaluation uuid default null, p_reason text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('elevate.office.manage', 'educator_effectiveness'); c elv_cycles; fw elv_frameworks; e elv_evaluations; eid uuid; pn text; an text;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select full_name into an from people where id = p_appraiser and active and level between 1 and 5;
  if an is null then return refuse('elevate.office.manage', 'No such appraiser.'); end if;
  if p_evaluation is not null then
    select * into e from elv_evaluations where id = p_evaluation;
    if not found or e.status = 'Closed' then return refuse('elevate.office.manage', 'No such open appraisal.'); end if;
    if e.employee = p_appraiser then return refuse('elevate.office.manage', 'No one appraises themselves.'); end if;
    if length(coalesce(trim(p_reason), '')) < 5 then return refuse('elevate.office.manage', 'Say why the appraiser is changing. The reason is kept in the history.'); end if;
    select * into fw from elv_frameworks where id = e.framework;
    if (_setting('elevate_require_authorization') #>> '{}')::boolean and not _elv_authorized(p_appraiser, fw.short) then
      return refuse('elevate.office.manage', format('%s has no current authorization on file to appraise under %s.', an, fw.short)); end if;
    update elv_evaluations set appraiser = p_appraiser where id = p_evaluation;
    perform _elv_log(p_evaluation, 'Appraiser changed', format('%s is now the appraiser. %s', an, trim(p_reason)), jsonb_build_object('was', e.appraiser, 'to', p_appraiser));
    return a || jsonb_build_object('id', p_evaluation);
  end if;
  select * into c from elv_cycles where id = p_cycle;
  if not found or c.status = 'Closed' then return refuse('elevate.office.manage', 'No such open cycle.'); end if;
  select full_name into pn from people where id = p_employee and active and level between 1 and 5;
  if pn is null then return refuse('elevate.office.manage', 'No such employee.'); end if;
  if p_employee = p_appraiser then return refuse('elevate.office.manage', 'No one appraises themselves.'); end if;
  select * into fw from elv_frameworks where id = p_framework;
  if not found or fw.status <> 'Active' then return refuse('elevate.office.manage', 'An appraisal is assigned only under an approved framework.'); end if;
  if fw.effective_from > c.ends or (fw.effective_to is not null and fw.effective_to < c.starts) then
    return refuse('elevate.office.manage', format('%s, version %s, is not in effect during %s. A framework is never applied to a year it was not in effect for.', fw.short, fw.version, c.name)); end if;
  if exists (select 1 from elv_evaluations where cycle = p_cycle and employee = p_employee and framework = p_framework) then return refuse('elevate.office.manage', format('%s already has this appraisal in %s.', pn, c.name)); end if;
  if (_setting('elevate_require_authorization') #>> '{}')::boolean and not _elv_authorized(p_appraiser, fw.short) then
    return refuse('elevate.office.manage', format('%s has no current authorization on file to appraise under %s.', an, fw.short)); end if;
  insert into elv_evaluations (cycle, employee, appraiser, framework, campus, role_label, assigned_by)
    values (p_cycle, p_employee, p_appraiser, p_framework, _elv_campus_of(p_employee), (select title from people where id = p_employee), current_person_id()) returning id into eid;
  perform _elv_log(eid, 'Assigned', format('%s appraises %s in %s under %s, version %s.', an, pn, c.name, fw.short, fw.version), jsonb_build_object('framework', p_framework, 'version', fw.version, 'fingerprint', fw.structure_sha256));
  perform _publish('elevate.evaluation.assigned', jsonb_build_object('evaluation', eid, 'employee', p_employee, 'appraiser', p_appraiser, 'cycle', c.name, 'framework', fw.short, 'version', fw.version), null);
  return a || jsonb_build_object('id', eid);
end $$;

-- ------------------------------------------------------------------ the screens
create or replace function elevate_frameworks() returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('allowed', true, 'can_draft', _elv_can('elevate.framework.draft'), 'can_approve', _elv_can('elevate.framework.approve'), 'today', _elv_today(),
    'says', 'A framework decides ratings only after it is approved by someone other than the person who drafted it, with the district''s governance record. Approving it here is the district''s own record; it is not a legal certification.',
    'frameworks', (select coalesce(jsonb_agg(jsonb_build_object('id', f.id, 'name', f.name, 'short', f.short, 'kind', f.kind, 'origin', f.origin, 'version', f.version, 'status', f.status,
        'effective_from', f.effective_from, 'effective_to', f.effective_to, 'fingerprint', f.structure_sha256, 'drafted_by', dp.full_name, 'approved_by', ap.full_name, 'approved_at', f.approved_at, 'sample', f.sample,
        'domains', (select count(*) from elv_framework_items i where i.framework = f.id and i.kind = 'domain'), 'dimensions', (select count(*) from elv_framework_items i where i.framework = f.id and i.kind = 'dimension'),
        'indicators', (select count(*) from elv_framework_items i where i.framework = f.id and i.kind = 'indicator'),
        'appraisals', (select count(*) from elv_evaluations e where e.framework = f.id), 'gaps', case when f.status = 'Draft' then to_jsonb(_elv_framework_gaps(f.id)) else '[]'::jsonb end)
        order by (f.status = 'Retired'), f.kind, f.short, f.created_at), '[]') from elv_frameworks f left join people dp on dp.id = f.drafted_by left join people ap on ap.id = f.approved_by),
    'library', (select coalesce(jsonb_agg(jsonb_build_object('key', l.key, 'name', l.name, 'short', l.short, 'kind', l.kind, 'version', l.version, 'status', l.status, 'adoptable', l.adoptable, 'gate', l.gate, 'note', l.note,
        'read_on', l.read_on, 'source', s.title, 'url', s.url, 'levels', l.levels, 'structure', l.structure,
        'adopted', exists (select 1 from elv_frameworks f where f.library_key = l.key and f.version = l.version and f.status <> 'Retired')) order by l.kind desc, l.key), '[]') from elv_library l join elv_sources s on s.id = l.source))
   where _elv_can('elevate.office.view')
$$;

create or replace function elevate_framework(p_id uuid) returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce((select jsonb_build_object('allowed', true, 'can_draft', _elv_can('elevate.framework.draft'), 'can_approve', _elv_can('elevate.framework.approve') and f.drafted_by is distinct from current_person_id(),
      'id', f.id, 'name', f.name, 'short', f.short, 'kind', f.kind, 'origin', f.origin, 'version', f.version, 'status', f.status, 'effective_from', f.effective_from, 'effective_to', f.effective_to,
      'governance', f.governance, 'board_document', (select jsonb_build_object('id', d.id, 'title', d.title) from documents d where d.id = f.board_document),
      'fingerprint', f.structure_sha256, 'drafted_by', dp.full_name, 'approved_by', ap.full_name, 'approved_at', f.approved_at, 'sample', f.sample,
      'levels', _elv_levels(f.id), 'structure', _elv_tree(f.id), 'gaps', case when f.status = 'Draft' then to_jsonb(_elv_framework_gaps(f.id)) else '[]'::jsonb end,
      'library', (select jsonb_build_object('status', l.status, 'note', l.note, 'url', s.url, 'source', s.title) from elv_library l join elv_sources s on s.id = l.source where l.key = f.library_key),
      'appraisals', (select count(*) from elv_evaluations e where e.framework = f.id))
    from elv_frameworks f left join people dp on dp.id = f.drafted_by left join people ap on ap.id = f.approved_by where f.id = p_id),
    jsonb_build_object('allowed', false, 'reason', 'No such framework.'))
   where _elv_can('elevate.office.view')
$$;

-- The sources behind the stack: what is in effect, what is only proposed, and what was actually read. Any signed-in
-- staff member may read it; it holds no district data.
create or replace function elevate_rules() returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('allowed', true,
    'says', 'This list says where each rule comes from and whether it is in effect. A proposed rule requires nothing. Where a source was not read, the system counts nothing from it and says "Pause and confirm". It is not legal advice.',
    'sources', (select coalesce(jsonb_agg(to_jsonb(s) order by s.sort), '[]') from elv_sources s),
    'timeline', jsonb_build_array(
      jsonb_build_object('year', '2026-27', 'what', 'Pilot implementation, planning and statewide preparation', 'status', 'Under way'),
      jsonb_build_object('year', '2027-28', 'what', 'Recommended implementation year for systems adopting T-TESS 2', 'status', 'TEA''s recommendation. The rule that would allow it is proposed.'),
      jsonb_build_object('year', '2028-29', 'what', 'Full statewide transition to T-TESS 2', 'status', 'TEA''s plan. The rule that would require it is proposed.')),
    'timeline_source', 'TEA, To the Administrator Addressed, November 12, 2026')
   where current_person_id() is not null
$$;

create or replace function elevate_office() returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('allowed', true, 'can_manage', _elv_can('elevate.office.manage'), 'today', _elv_today(),
    'require_authorization', (_setting('elevate_require_authorization') #>> '{}')::boolean,
    'cycles', (select coalesce(jsonb_agg(jsonb_build_object('id', c.id, 'name', c.name, 'starts', c.starts, 'ends', c.ends, 'status', c.status,
        'appraisals', (select count(*) from elv_evaluations e where e.cycle = c.id), 'closed', (select count(*) from elv_evaluations e where e.cycle = c.id and e.status = 'Closed')) order by c.starts desc), '[]') from elv_cycles c),
    'frameworks', (select coalesce(jsonb_agg(jsonb_build_object('id', f.id, 'label', f.short || ', version ' || f.version, 'short', f.short, 'status', f.status) order by f.short, f.version), '[]') from elv_frameworks f where f.status <> 'Retired'),
    'people', (select coalesce(jsonb_agg(jsonb_build_object('id', p.id, 'name', p.full_name, 'title', p.title, 'campus', (select u.name from org_units u where u.id = _elv_campus_of(p.id))) order by p.full_name), '[]')
                 from people p where p.active and p.level between 1 and 5),
    'appraisers', (select coalesce(jsonb_agg(jsonb_build_object('id', x.id, 'person', p.full_name, 'framework', x.framework_short, 'credential', x.credential, 'certified_on', x.certified_on, 'expires_on', x.expires_on,
        'current', x.expires_on is null or x.expires_on >= _elv_today(), 'assigned', (select count(*) from elv_evaluations e where e.appraiser = x.person and e.status <> 'Closed')) order by p.full_name, x.certified_on desc), '[]')
                 from elv_appraisers x join people p on p.id = x.person),
    'appraisals', (select coalesce(jsonb_agg(jsonb_build_object('id', e.id, 'employee', ep.full_name, 'role', e.role_label, 'appraiser', ap.full_name, 'campus', u.name, 'cycle', c.name,
        'framework', f.short || ', version ' || f.version, 'status', e.status, 'sample', e.sample) order by (e.status = 'Closed'), u.name nulls last, ep.full_name), '[]')
                 from elv_evaluations e join people ep on ep.id = e.employee join people ap on ap.id = e.appraiser join elv_cycles c on c.id = e.cycle join elv_frameworks f on f.id = e.framework left join org_units u on u.id = e.campus))
   where _elv_can('elevate.office.view') and exists (select 1 from role_assignments ra where ra.person_id = current_person_id() and ra.department_id = 'educator_effectiveness' and assignment_active(ra))
$$;

grant execute on function elevate_framework_adopt(text), elevate_framework_save(uuid, jsonb), elevate_framework_item(uuid, jsonb), elevate_framework_levels(uuid, text[]),
  elevate_framework_approve(uuid), elevate_framework_retire(uuid, date), elevate_framework_new_version(uuid, text), elevate_cycle_save(uuid, jsonb), elevate_appraiser_save(jsonb),
  elevate_assign(uuid, uuid, uuid, uuid, uuid, text), elevate_frameworks(), elevate_framework(uuid), elevate_rules(), elevate_office() to authenticated;
select _hand_functions_to_app();
