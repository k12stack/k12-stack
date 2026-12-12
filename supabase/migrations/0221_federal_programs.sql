-- 0221 Planning and Funding Stack, phase 5: grants and compliance (docs/work-orders/2026-12-11-planning-funding.md;
-- sources in docs/knowledge-base/planning-funding/, the federal read of 2026-12-12). Module `federal_programs`,
-- department Federal Programs.
--
-- The model is the requirement, not the folder. A requirement is a row with a responsible person, a campus, a due
-- date, the evidence filed against it and its review history. A folder view is only a way of listing the rows.
--
-- Rules of the module, set here:
--   * The library is data. fp_library is universal: each compliance item with its program, topic, the citation as
--     the source prints it, the source it came from, that source's standing (law or agency guidance) and version.
--     Its first template is the TEA Program Compliance Self-Check Guide, V 8.2 (March 2026), Title I, Part A, read
--     from the agency's PDF on 2026-12-12. It is guidance: the guide calls its items a selection and says the agency
--     or audit staff decide whether documentation is enough. A newer version is added as new rows; nothing is
--     overwritten, and a district's requirement keeps the library row it was made from.
--   * A district changes its own assignments, dates and added requirements. It cannot change the library.
--   * A document is filed once (Core documents, one file per SHA-256) and linked to as many requirements as it
--     answers. Evidence is never deleted; a newer file is added beside the older one.
--   * Review is by someone other than the person who submitted. Returning a requirement needs a reason. Every change
--     of status is kept (fp_history).
--   * "Accepted" means a reviewer in this district accepted the documentation. It is administrative completion. No
--     screen says a grant, a campus or the district is compliant: that is the agency's or an auditor's finding.
--   * The award's money stays in Business and Finance (0137). The amounts kept here are what a person entered for the
--     compliance record, labelled as entered, with the finance grant's id beside them when there is one.
--   * No student is named in a requirement, a note or a file title. The screens say so; files are the district's own.

-- ------------------------------------------------------------------ sources and the library (universal data)
insert into pf_sources (id, citation, title, kind, url, read_on, read, says, sort) values
 ('usc-20-6312', '20 U.S.C. 6312 (ESEA section 1112)', 'Local educational agency plans', 'Statute', 'https://uscode.house.gov/us/usc/t20/s6312/', date '2026-12-12',
  'The whole section on the official U.S. Code site, in a browser.', 'The plan a district files for Title I, Part A, how it is developed and reviewed, and the notices parents are owed, with their time limits.', 50),
 ('usc-20-6313', '20 U.S.C. 6313 (ESEA section 1113)', 'Eligible school attendance areas', 'Statute', 'https://uscode.house.gov/us/usc/t20/s6313/', date '2026-12-12',
  'The whole section on the official U.S. Code site, in a browser.', 'How campuses are ranked and funded, and the reservations taken first. The guide applies the under-1,000-students exception to its allocation items; the section writes that exception for subsection (a) only. Pause and confirm.', 51),
 ('usc-20-6314', '20 U.S.C. 6314 (ESEA section 1114)', 'Schoolwide programs', 'Statute', 'https://uscode.house.gov/us/usc/t20/s6314/', date '2026-12-12',
  'The whole section on the official U.S. Code site, in a browser.', 'The schoolwide plan: the needs assessment of the whole school, who it is developed with, and that it is available to parents and the public.', 52),
 ('usc-20-6315', '20 U.S.C. 6315 (ESEA section 1115)', 'Targeted assistance schools', 'Statute', 'https://uscode.house.gov/us/usc/t20/s6315/', date '2026-12-12',
  'The whole section on the official U.S. Code site, in a browser.', 'Which children a targeted assistance program serves and how.', 53),
 ('usc-20-6318', '20 U.S.C. 6318 (ESEA section 1116)', 'Parent and family engagement', 'Statute', 'https://uscode.house.gov/us/usc/t20/s6318/', date '2026-12-12',
  'The whole section on the official U.S. Code site, in a browser.', 'The district and school engagement policies, the annual meeting, the school-parent compact and building capacity.', 54),
 ('usc-20-6321', '20 U.S.C. 6321 (ESEA section 1118)', 'Fiscal requirements', 'Statute', 'https://uscode.house.gov/us/usc/t20/s6321/', date '2026-12-12',
  'The whole section on the official U.S. Code site, in a browser.', 'Maintenance of effort, supplement not supplant, and comparability. The maintenance-of-effort test itself is in another section that was not read.', 55),
 ('cfr-2-200', '2 CFR part 200', 'Uniform administrative requirements, cost principles and audit requirements for federal awards', 'Regulation', 'https://www.ecfr.gov/current/title-2/part-200', date '2026-12-12',
  'Six sections on the eCFR site, in a browser: 200.302, 200.303, 200.313, 200.334, 200.403 and 200.430. The rest of the part was not read.',
  'Nothing in this stack is counted from it yet. It is here so a district can point a requirement of its own at it.', 60)
on conflict (id) do nothing;
update pf_sources set read_on = date '2026-12-12', read = 'The agency''s PDF in a browser, pages 1 to 25 of 53: the cover, the change history, the introduction and all of Title I, Part A.',
       says = 'Guidance, not law. It calls its items a selection and not an all-inclusive list, and says the agency or audit staff decide whether documentation is enough. Its Title I, Part A items are the first compliance template. The cover says this version is in effect beginning with the 2025-2026 school year.'
 where id = 'tea-self-check-8.2';

create table fp_library (
  id text primary key,                         -- 'TEA-SC-8.2:T1A:PFE:4'
  template text not null,                      -- the set a district turns on together
  template_name text not null, version text not null,
  source text not null references pf_sources(id), standing text not null check (standing in ('Statute', 'Regulation', 'Agency guidance')),
  program text not null, topic text not null, item text not null,
  name text not null, asks text not null,      -- the system's own short name, and a faithful paraphrase of the item
  citation text,                               -- as the source prints it
  law_source text references pf_sources(id),   -- the statute or regulation the citation points to, when this build read it
  evidence text[] not null default '{}',       -- the documentation the source lists
  not_applicable text,                         -- the only reason the source accepts for "not applicable", when it prints one
  note text,                                   -- where the source adds to, or differs from, the law as read
  level text not null check (level in ('District', 'Campus')),
  sort int not null
);
alter table fp_library enable row level security;
create policy fp_library_read on fp_library for select to authenticated using (true);
revoke all on fp_library from public, anon;
revoke insert, update, delete, truncate on fp_library from k12_app, authenticated;
grant select on fp_library to authenticated, k12_app;

insert into fp_library (id, template, template_name, version, source, standing, program, topic, item, name, asks, citation, law_source, evidence, not_applicable, note, level, sort)
select 'TEA-SC-8.2:T1A:' || x.t || ':' || x.i, 'tea-self-check-8.2-title-i-a', 'TEA Program Compliance Self-Check Guide: Title I, Part A', 'V 8.2 (March 2026)', 'tea-self-check-8.2', 'Agency guidance',
       'Title I, Part A', x.topic, 'CI.' || x.i, x.name, x.asks, x.cite, x.law, x.ev, x.na, x.note, x.lvl, row_number() over ()
from (values
 ('PLAN', 1, 'LEA Program Plan', 'Plan developed in consultation', 'The district''s Title I, Part A plan is developed with timely and meaningful consultation with the groups the law names, and dissenting parent comments are sent to the State with the plan.',
   'Section 1112(a)(1)(A); Section 1116(b)(4)', 'usc-20-6312', array['A copy of the plan', 'Agendas, minutes and attendance of consultation meetings', 'Other records of consultation'], null, null, 'District'),
 ('PLAN', 2, 'LEA Program Plan', 'Plan includes the required descriptions', 'The plan includes the descriptions the law requires.', 'Section 1112(b)(1-13)', 'usc-20-6312', array['A copy of the plan'], null, null, 'District'),
 ('PLAN', 3, 'LEA Program Plan', 'Plan reviewed and revised', 'The district periodically reviews the plan and revises it as necessary.', 'Section 1112(a)(5)', 'usc-20-6312', array['A copy of the plan', 'Agendas, minutes and attendance of review meetings'], null,
   'The guide''s documentation speaks of an annual review. The statute as read says periodically.', 'District'),
 ('PFE', 1, 'Parent and Family Engagement', 'Written district engagement policy', 'A written district parent and family engagement policy, made part of the district plan, that sets expectations and objectives.', 'Section 1116(a)(2)', 'usc-20-6318', array['A copy of the policy'], null, null, 'District'),
 ('PFE', 2, 'Parent and Family Engagement', 'Annual evaluation of the policy', 'An annual evaluation of the policy''s content and effectiveness, with meaningful involvement of parents and family members.', 'Section 1116(a)(2)(D)', 'usc-20-6318', array['Records of parent participation', 'A copy of the evaluation'], null, null, 'District'),
 ('PFE', 3, 'Parent and Family Engagement', 'Campus engagement policy', 'A campus policy jointly developed with and agreed on by parents, distributed to them in an understandable format, made available to the community and updated periodically.',
   'Section 1116(b)(1); Section 1116(b)(2); Section 1116(b)(3)', 'usc-20-6318', array['The campus policy, showing how and in what languages it was distributed', 'Records of joint development and consultation', 'Evidence it was distributed and made available'], null, null, 'Campus'),
 ('PFE', 4, 'Parent and Family Engagement', 'Annual Title I meeting', 'An annual meeting at a convenient time, to which all parents are invited, about the campus''s Title I program and their right to be involved.', 'Section 1116(c)(1)', 'usc-20-6318',
   array['Invitations', 'Agendas', 'Minutes', 'Attendance'], null, 'The guide adds that the agency requires the meeting to be offered on more than one day and at more than one time. That is the agency''s requirement, stated in guidance; the statute as read does not say it.', 'Campus'),
 ('PFE', 5, 'Parent and Family Engagement', 'School-parent compact', 'A school-parent compact, jointly developed as part of the campus policy, with the responsibilities and the ways of communicating the law lists.', 'Section 1116(d)', 'usc-20-6318',
   array['The policy pages that include the compact', 'A copy of the compact', 'Records of joint development and consultation'], null, null, 'Campus'),
 ('PFE', 6, 'Parent and Family Engagement', 'Help parents understand standards and assessments', 'Help for parents in understanding the state standards, the assessments, the program''s requirements and how to monitor a child''s progress.', 'Section 1116(e)(1)', 'usc-20-6318', array['Training agendas, minutes and attendance'], null, null, 'District'),
 ('PFE', 7, 'Parent and Family Engagement', 'Materials and training for parents', 'Materials and training to help parents work with their children, including on the harms of copyright piracy.', 'Section 1116(e)(2)', 'usc-20-6318', array['Training agendas, minutes and attendance'], null, null, 'District'),
 ('PFE', 8, 'Parent and Family Engagement', 'Staff trained to work with parents', 'Staff are educated, with the help of parents, in the value of parents'' contributions and in how to work with them as equal partners.', 'Section 1116(e)(3)', 'usc-20-6318', array['Training records', 'Staff attendance', 'Evidence of parents'' help'], null, null, 'District'),
 ('PFE', 9, 'Parent and Family Engagement', 'Coordination with other programs', 'Engagement programs are coordinated and integrated with other programs, including public preschool.', 'Section 1116(e)(4)', 'usc-20-6318', array['Records of joint meetings and programs'], null, null, 'District'),
 ('PFE', 10, 'Parent and Family Engagement', 'Information parents can understand', 'Information about school and parent programs, meetings and activities is sent in a format and, as far as practicable, a language parents understand.', 'Section 1116(e)(5)', 'usc-20-6318', array['The policy statement on translation', 'Evidence of distribution'], null, null, 'District'),
 ('PFE', 11, 'Parent and Family Engagement', 'Other support parents ask for', 'Other reasonable support for engagement activities that parents request.', 'Section 1116(e)(14)', 'usc-20-6318', array['The policy statement', 'Evidence the support was given'], null, null, 'District'),
 ('RTK', 1, 'Parents'' Right to Know', 'Notice: teacher qualifications', 'At the beginning of each school year, parents are told they may ask for the professional qualifications of their child''s teachers.', 'Section 1112(e)(1)(A); Section 1112(e)(4)', 'usc-20-6312',
   array['Correspondence, newsletter, website or handbook that can be audited'], null, 'The guide adds "or upon enrollment, if later" to the timing. The statute as read does not say it.', 'District'),
 ('RTK', 2, 'Parents'' Right to Know', 'Student achievement on state assessments', 'Each campus gives each parent the child''s level of achievement and growth on the state assessments.', 'Section 1112(e)(1)(B)(i); Section 1112(e)(4)', 'usc-20-6312', array['Correspondence or conference records'], null, null, 'Campus'),
 ('RTK', 3, 'Parents'' Right to Know', 'Notice: teacher not meeting certification', 'Timely notice when a child is assigned to, or taught for 4 or more consecutive weeks by, a teacher who does not meet state certification or licensure for the grade and subject.',
   'Section 1112(e)(1)(B)(ii); Section 1112(e)(4)', 'usc-20-6312', array['Correspondence that can be audited'], null, 'The statute as read says timely and gives no number of days.', 'Campus'),
 ('RTK', 4, 'Parents'' Right to Know', 'Notice: assessment participation policy', 'At the beginning of each school year, parents are told they may ask for the policy on student participation in required assessments, including any right to opt out.',
   'Section 1112(e)(2)(A); Section 1112(e)(4)', 'usc-20-6312', array['Correspondence that can be audited'], null,
   'The guide prints no fixed "not applicable" reason and points to the Title I, Part A Program Guide, which was not read. It also adds "or upon enrollment, if later", and notes that state law has no opt-out for state-required assessments.', 'District'),
 ('RTK', 5, 'Parents'' Right to Know', 'Assessment information posted', 'Information on each required assessment is posted publicly, or made available another way where there is no website.', 'Section 1112(e)(2)(B); Section 1112(e)(2)(C); Section 1112(e)(4)', 'usc-20-6312',
   array['Evidence of the web posting, or of distribution another way'], null, null, 'District'),
 ('RTK', 6, 'Parents'' Right to Know', 'English learner program notices', 'Parents of English learners in a language instruction program are notified not later than 30 days after the school year begins, or during the first 2 weeks of placement for a child identified during the year.',
   'Section 1112(e)(3)(A); Section 1112(e)(3)(B); Section 1112(e)(4)', 'usc-20-6312', array['A copy of the notification'], 'The district did not use Title I, Part A funds to implement or supplement such a program.',
   'The guide frames this for Title I, Part A funds. The statute as read covers Part A or subchapter III funds.', 'District'),
 ('RTK', 7, 'Parents'' Right to Know', 'English learner parent outreach', 'Outreach to parents of English learners, with regular meetings, and no child admitted to or excluded from a program on the basis of a surname or language-minority status.',
   'Section 1112(e)(3)(C); Section 1112(e)(3)(D); Section 1112(e)(4)', 'usc-20-6312', array['Evidence of outreach'], 'The district did not use Title I, Part A funds to implement or supplement such a program.', null, 'District'),
 ('SW', 1, 'Schoolwide Programs', 'Comprehensive needs assessment', 'The schoolwide program is based on a comprehensive needs assessment of the entire school.', 'Section 1114(b)(6)', 'usc-20-6314',
   array['A description of the assessment with its dates and data sources', 'A list of stakeholders by name and role', 'Meeting records', 'The plan pages showing the results', 'Prior-year program evaluations'], 'The district only operates Targeted Assistance campuses.', null, 'Campus'),
 ('SW', 2, 'Schoolwide Programs', 'Coordination with other programs', 'The plan is developed in coordination and integration with other federal, state and local services, resources and programs.', 'Section 1114(b)(5)', 'usc-20-6314',
   array['The plan pages showing coordination', 'Records of planning meetings'], 'The district only operates Targeted Assistance campuses.', 'The statute as read says "if appropriate and applicable". The guide states the duty without that.', 'Campus'),
 ('SW', 3, 'Schoolwide Programs', 'Plan developed with stakeholders', 'The plan is developed with the involvement of parents, other community members and the people who will carry it out.', 'Section 1114(b)(2)', 'usc-20-6314',
   array['A list of stakeholders by name and role', 'Meeting records'], 'The district only operates Targeted Assistance campuses.', 'How the statute''s list of people groups is punctuated leaves a question. Pause and confirm.', 'Campus'),
 ('SW', 4, 'Schoolwide Programs', 'Plan available to parents and the public', 'The plan is available to the district, parents and the public, in an understandable format and, as far as practicable, a language parents understand.', 'Section 1114(b)(4)', 'usc-20-6314',
   array['Evidence the plan is available', 'Other languages, if applicable'], 'The district only operates Targeted Assistance campuses.', null, 'Campus'),
 ('SW', 5, 'Schoolwide Programs', 'External providers have expertise', 'Where services are delivered by an external provider, the provider has expertise in evidence-based or other effective strategies.', 'Section 1114 (d)', 'usc-20-6314',
   array['Evidence of the provider''s expertise'], 'The district only operates Targeted Assistance campuses, or no schoolwide program uses an external provider.', null, 'District'),
 ('SNS', 1, 'Supplement, Not Supplant', 'Methodology for state and local funds', 'A formal methodology for distributing state and local funds to campuses without regard to Title I status, or a formal Statement of Exemption.', 'Section 1118(b)', 'usc-20-6321',
   array['The methodology, with general ledger summary pages showing each campus''s total budget', 'Or the Statement of Exemption'], null, '"Statement of Exemption" is the agency''s term. It does not appear in the statute as read.', 'District'),
 ('TA', 1, 'Targeted Assistance Programs', 'Eligible children identified', 'The district identifies the children eligible for a targeted assistance program.', 'Section 1115(c)(1)(A)', 'usc-20-6315',
   array['The selection criteria', 'Each campus''s additions to them'], 'The district only operates Schoolwide campuses.', 'The guide''s documentation examples for preschool to grade 2 use wording that was removed from the statute in 2015. Pause and confirm.', 'District'),
 ('TA', 2, 'Targeted Assistance Programs', 'Services for identified students', 'Each campus serves the identified students with Title I resources and methods that strengthen the academic program.', 'Section 1115(b)(2)', 'usc-20-6315',
   array['The campus plan pages on programs and methods'], 'The district only operates Schoolwide campuses.', null, 'Campus'),
 ('TA', 3, 'Targeted Assistance Programs', 'Staff time on other duties', 'Staff paid with Title I funds spend no more of their time on limited other duties than similar staff who are not.', 'Section 1115(d)(2)', 'usc-20-6315',
   array['Job descriptions', 'Time and effort records'], 'The district only operates Schoolwide campuses, or no staff at targeted assistance campuses are paid with Title I, Part A funds.', null, 'District'),
 ('TA', 4, 'Targeted Assistance Programs', 'Comprehensive services as a last resort', 'Comprehensive services are paid for only after a needs assessment and when funds are not reasonably available from other sources.', 'Section 1115(e)(2)', 'usc-20-6315',
   array['The needs assessment pages', 'Time and effort records'], 'The district only operates Schoolwide campuses, or Part A funds are not used for comprehensive services.', 'The statute as read has more conditions than the guide repeats.', 'District'),
 ('TA', 5, 'Targeted Assistance Programs', 'External providers have expertise', 'Where services are delivered by an external provider, the provider has the relevant expertise.', 'Section 1115(h)', 'usc-20-6315',
   array['Evidence of the provider''s expertise'], 'The district only operates Schoolwide campuses, or no targeted assistance program uses an external provider.', null, 'District'),
 ('ALLOC', 1, 'Campus Allocations', 'Campuses funded in rank order', 'Funds are allocated to eligible attendance areas or campuses in rank order, by the number of children from low-income families.', 'Section 1113(c)(1)', 'usc-20-6313',
   array['The allocation spreadsheet', 'General ledger pages'], 'Districts with fewer than 1,000 students, or with only one campus.', 'The guide says campus figures should match the SC5000 schedule of the grant application.', 'District'),
 ('ALLOC', 2, 'Campus Allocations', 'The 125 percent rule', 'If the district serves any campus below 35 percent poverty, the amount per low-income child is at least 125 percent of the per-pupil amount.', 'Section 1113(c)(2)(A)', 'usc-20-6313',
   array['The calculation worksheet', 'The campus allocation spreadsheet', 'General ledger pages'], 'Districts that only serve campuses at 35 percent poverty or above, and districts with total enrollment under 1,000 students.', null, 'District'),
 ('RES', 1, 'LEA Reservations', 'Reservation for homeless children and youths', 'Necessary funds are reserved for homeless children and youths, determined on the total allocation before any spending or transfers.', null, 'usc-20-6313',
   array['A worksheet showing how the amount was determined'], null, 'The guide prints no ESEA section for this item; its text cites the McKinney-Vento Act, which was not read.', 'District'),
 ('HS', 1, 'Coordination with Head Start and other early childhood agencies', 'Agreements with Head Start', 'Agreements with Head Start agencies and, if feasible, other early childhood programs, and the coordination activities the law lists.', 'ESEA section 1119(b)', null,
   array['A copy of the agreement or agreements'], 'No Head Start agency or other early childhood program serves children who will attend the district''s schools.', 'ESEA section 1119 was not read.', 'District')
) x(t, i, topic, name, asks, cite, law, ev, na, note, lvl);

-- ------------------------------------------------------------------ authority and settings
insert into authority_rules (action, role_min, level_min, note, org_id, department)
select x.a, x.r, x.l, x.n, o.id, case when x.r is not null then (select u.id from org_units u where u.org_id = o.id and u.id = 'federal_programs') end
  from organizations o, (values
  ('federal.view',               'Clerk', null::int, 'Federal Programs: see every grant, requirement and file'),
  ('federal.view',               null, 4, 'Chiefs and the superintendent see every grant and requirement'),
  ('federal.grant.manage',       'Manager', null, 'Federal Programs Manager and above keep the grants and turn on compliance templates'),
  ('federal.requirement.assign', 'Specialist', null, 'Federal Programs Specialist and above assign requirements and set their dates'),
  ('federal.evidence.review',    'Specialist', null, 'Federal Programs Specialist and above accept or return documentation someone else submitted'),
  ('federal.contribute',         null, 1, 'Staff file and submit documentation only for a requirement assigned to them, or for the campus they lead')) x(a, r, l, n)
 where not exists (select 1 from authority_rules r where r.org_id = o.id and r.action = x.a and r.role_min is not distinct from x.r and r.level_min is not distinct from x.l);

insert into settings (org_id, key, value, basis, category, label, value_type, owner)
select o.id, 'federal_due_soon_days', '14'::jsonb, 'A district choice. No law sets the number. A requirement due within this many days is listed as due soon.',
       'Planning and Funding', 'Days before a due date that a requirement is listed as due soon', 'number', 'department:federal_programs'
  from organizations o where not exists (select 1 from settings s where s.org_id = o.id and s.key = 'federal_due_soon_days');

insert into notification_topics (topic, module, label, required, default_channels, subject, body, link) values
  ('federal_programs.assigned', 'federal_programs', 'A compliance requirement was assigned to you', false, '{inapp}', 'Assigned to you: {title}', '{grant}: {title}. Due {due}.', '#/planning_funding/evidence'),
  ('federal_programs.decided', 'federal_programs', 'Documentation you submitted was accepted or returned', false, '{inapp}', '{title}: {decision}', '{title} was {decision}. {reason}', '#/planning_funding/evidence')
on conflict (topic) do nothing;

-- ------------------------------------------------------------------ the district's own records
create table fp_grants (
  id uuid primary key default gen_random_uuid(),
  name text not null check (length(trim(name)) >= 3), program text not null check (length(trim(program)) >= 2),
  agency text, identifier text,                -- the award or application number, as the district writes it
  grant_ref text,                              -- the grant's id in Business and Finance, when there is one
  school_year text not null check (school_year ~ '^[0-9]{4}-[0-9]{2}$'),
  period_start date, period_end date, award numeric(14,2) check (award is null or award >= 0),   -- as entered here; the award of record is in Business and Finance
  restrictions text, director uuid references people(id),
  status text not null default 'Active' check (status in ('Active', 'Closed')),
  sample boolean not null default false, created_by uuid references people(id), created_at timestamptz not null default now(),
  check (period_end is null or period_start is null or period_end >= period_start)
);
create table fp_amendments (
  id uuid primary key default gen_random_uuid(), grant_id uuid not null references fp_grants(id),
  on_date date not null, change numeric(14,2) not null, note text, entered_by uuid references people(id), created_at timestamptz not null default now()
);
create table fp_allocations (
  id uuid primary key default gen_random_uuid(), grant_id uuid not null references fp_grants(id),
  unit text not null, amount numeric(14,2) not null check (amount >= 0), note text,
  entered_by uuid references people(id), created_at timestamptz not null default now()
);
create table fp_requirements (
  id uuid primary key default gen_random_uuid(), grant_id uuid not null references fp_grants(id),
  library text references fp_library(id),      -- the library item it was made from; null for a requirement the district added
  topic text not null, name text not null check (length(trim(name)) >= 3), asks text, citation text,
  unit text,                                   -- the campus (an org unit id); null for the district
  responsible uuid references people(id), due_on date,
  status text not null default 'Assigned' check (status in ('Assigned', 'In progress', 'Submitted', 'Under review', 'Accepted', 'Returned', 'Resubmitted', 'Not applicable', 'Archived')),
  not_applicable_reason text,
  submitted_by uuid references people(id), submitted_at timestamptz, reviewed_by uuid references people(id), reviewed_at timestamptz,
  objective uuid references pf_objectives(id), strategy uuid references pf_strategies(id),   -- the improvement plan it supports, when a person links it
  created_by uuid references people(id), created_at timestamptz not null default now()
);
create table fp_evidence (
  id uuid primary key default gen_random_uuid(), requirement uuid not null references fp_requirements(id),
  document uuid not null references documents(id),   -- a Core document: one file, linked wherever it answers a requirement
  title text not null check (length(trim(title)) >= 2), note text, dated_on date,
  added_by uuid references people(id), added_at timestamptz not null default now(),
  unique (requirement, document)
);
create table fp_history (
  id uuid primary key default gen_random_uuid(), requirement uuid not null references fp_requirements(id),
  at timestamptz not null default clock_timestamp(), by uuid references people(id), was text, became text not null, note text
);
select _org_table(t) from unnest(array['fp_grants', 'fp_amendments', 'fp_allocations', 'fp_requirements', 'fp_evidence', 'fp_history']::regclass[]) t;
select _legal_hold_guard_on(t) from unnest(array['fp_grants', 'fp_amendments', 'fp_allocations', 'fp_requirements', 'fp_evidence', 'fp_history']::regclass[]) t;
create unique index fp_grants_one on fp_grants (org_id, lower(name), school_year);
create unique index fp_allocations_one on fp_allocations (org_id, grant_id, unit);
create unique index fp_requirements_one on fp_requirements (org_id, grant_id, library, coalesce(unit, '')) where library is not null;
create index on fp_requirements (grant_id); create index on fp_requirements (responsible, status); create index on fp_evidence (requirement); create index on fp_evidence (document); create index on fp_history (requirement);
revoke select on fp_grants, fp_amendments, fp_allocations, fp_requirements, fp_evidence, fp_history from authenticated;

-- ------------------------------------------------------------------ helpers
create or replace function _fp_can(p_action text) returns boolean language sql stable security definer set search_path = public as $$
  select check_authority(current_person_id(), p_action, 'federal_programs') is null
$$;
-- Who may read a requirement: the office and chiefs, its responsible person, whoever submitted it, and whoever leads its campus.
create or replace function _fp_sees(r fp_requirements) returns boolean language sql stable security definer set search_path = public as $$
  select _fp_can('federal.view') or current_person_id() in (r.responsible, r.submitted_by) or _pf_leads(r.unit)
$$;
-- Who may file and submit: the responsible person, whoever leads the campus, or the office.
create or replace function _fp_works(r fp_requirements) returns boolean language sql stable security definer set search_path = public as $$
  select r.responsible = current_person_id() or _pf_leads(r.unit) or _fp_can('federal.requirement.assign')
$$;
create or replace function _fp_move(p_req uuid, p_to text, p_note text default null) returns void language plpgsql security definer set search_path = public as $$
declare was_ text;
begin
  select status into was_ from fp_requirements where id = p_req;
  update fp_requirements set status = p_to where id = p_req;
  insert into fp_history (requirement, by, was, became, note) values (p_req, current_person_id(), was_, p_to, nullif(trim(p_note), ''));
end $$;
-- Where a requirement stands for a list: its status plus what the calendar adds.
create or replace function _fp_flag(r fp_requirements) returns text language sql stable security definer set search_path = public as $$
  select case when r.status in ('Accepted', 'Not applicable', 'Archived', 'Submitted', 'Resubmitted', 'Under review') then null
              when r.due_on is null then 'No due date'
              when r.due_on < _pf_today() then 'Overdue'
              when r.due_on <= _pf_today() + coalesce(setting_num('federal_due_soon_days'), 14)::int then 'Due soon' end
$$;
revoke all on function _fp_sees(fp_requirements), _fp_works(fp_requirements), _fp_move(uuid, text, text), _fp_flag(fp_requirements) from public, anon, authenticated;

-- ------------------------------------------------------------------ writes
create or replace function fp_save_grant(p_id uuid, p_fields jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('federal.grant.manage', 'federal_programs'); f jsonb := coalesce(p_fields, '{}'); id_ uuid; dir uuid := nullif(f ->> 'director', '')::uuid;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if length(trim(coalesce(f ->> 'name', ''))) < 3 then return refuse('federal.grant.manage', 'Give the grant a name.'); end if;
  if length(trim(coalesce(f ->> 'program', ''))) < 2 then return refuse('federal.grant.manage', 'Name the program, for example Title I, Part A.'); end if;
  if coalesce(f ->> 'school_year', '') !~ '^[0-9]{4}-[0-9]{2}$' then return refuse('federal.grant.manage', 'Write the school year like 2026-27.'); end if;
  if dir is not null and not exists (select 1 from people where id = dir and active) then return refuse('federal.grant.manage', 'Choose a current staff member as the responsible administrator.'); end if;
  if nullif(f ->> 'period_end', '')::date < nullif(f ->> 'period_start', '')::date then return refuse('federal.grant.manage', 'The grant period ends after it starts.'); end if;
  if exists (select 1 from fp_grants where lower(name) = lower(trim(f ->> 'name')) and school_year = f ->> 'school_year' and id is distinct from p_id) then
    return refuse('federal.grant.manage', 'There is already a grant with that name for ' || (f ->> 'school_year') || '.'); end if;
  if p_id is null then
    insert into fp_grants (name, program, agency, identifier, grant_ref, school_year, period_start, period_end, award, restrictions, director, created_by)
      values (trim(f ->> 'name'), trim(f ->> 'program'), nullif(trim(f ->> 'agency'), ''), nullif(trim(f ->> 'identifier'), ''), nullif(trim(f ->> 'grant_ref'), ''), f ->> 'school_year',
              nullif(f ->> 'period_start', '')::date, nullif(f ->> 'period_end', '')::date, nullif(f ->> 'award', '')::numeric, nullif(trim(f ->> 'restrictions'), ''), dir, current_person_id())
      returning id into id_;
  else
    update fp_grants set name = trim(f ->> 'name'), program = trim(f ->> 'program'), agency = nullif(trim(f ->> 'agency'), ''), identifier = nullif(trim(f ->> 'identifier'), ''),
           grant_ref = nullif(trim(f ->> 'grant_ref'), ''), school_year = f ->> 'school_year', period_start = nullif(f ->> 'period_start', '')::date, period_end = nullif(f ->> 'period_end', '')::date,
           award = nullif(f ->> 'award', '')::numeric, restrictions = nullif(trim(f ->> 'restrictions'), ''), director = dir
     where id = p_id and status = 'Active' returning id into id_;
    if id_ is null then return refuse('federal.grant.manage', 'No such grant, or it is closed.'); end if;
  end if;
  return a || jsonb_build_object('id', id_);
exception when invalid_text_representation or invalid_datetime_format or datetime_field_overflow or check_violation then
  return refuse('federal.grant.manage', 'The award is a number of zero or more, and the dates are dates.');
end $$;

create or replace function fp_add_amendment(p_grant uuid, p_on date, p_change numeric, p_note text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('federal.grant.manage', 'federal_programs');
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if not exists (select 1 from fp_grants where id = p_grant and status = 'Active') then return refuse('federal.grant.manage', 'No such grant, or it is closed.'); end if;
  if p_on is null or p_change is null or p_change = 0 then return refuse('federal.grant.manage', 'Give the date and the amount the award changed by.'); end if;
  insert into fp_amendments (grant_id, on_date, change, note, entered_by) values (p_grant, p_on, round(p_change, 2), nullif(trim(p_note), ''), current_person_id());
  return a || jsonb_build_object('id', p_grant);
end $$;

create or replace function fp_set_allocation(p_grant uuid, p_unit text, p_amount numeric, p_note text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('federal.grant.manage', 'federal_programs');
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if not exists (select 1 from fp_grants where id = p_grant and status = 'Active') then return refuse('federal.grant.manage', 'No such grant, or it is closed.'); end if;
  if not exists (select 1 from org_units where id = p_unit and kind = 'campus') then return refuse('federal.grant.manage', 'Choose a campus.'); end if;
  if p_amount is null or p_amount < 0 then return refuse('federal.grant.manage', 'The allocation is zero or more.'); end if;
  insert into fp_allocations (grant_id, unit, amount, note, entered_by) values (p_grant, p_unit, round(p_amount, 2), nullif(trim(p_note), ''), current_person_id())
    on conflict (org_id, grant_id, unit) do update set amount = excluded.amount, note = excluded.note, entered_by = excluded.entered_by, created_at = now();
  return a || jsonb_build_object('id', p_grant);
end $$;

-- Turning on a template: one requirement per district-level item, and one per campus for each campus-level item.
create or replace function fp_activate_template(p_grant uuid, p_template text, p_units text[], p_due_on date default null, p_responsible uuid default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('federal.grant.manage', 'federal_programs'); g fp_grants; made int := 0; l fp_library; u text; rid uuid;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into g from fp_grants where id = p_grant and status = 'Active';
  if not found then return refuse('federal.grant.manage', 'No such grant, or it is closed.'); end if;
  if not exists (select 1 from fp_library where template = p_template) then return refuse('federal.grant.manage', 'No such template.'); end if;
  if exists (select 1 from unnest(coalesce(p_units, '{}')) x where not exists (select 1 from org_units o where o.id = x and o.kind = 'campus')) then
    return refuse('federal.grant.manage', 'One of the campuses chosen is not a campus.'); end if;
  for l in select * from fp_library where template = p_template order by sort loop
    foreach u in array case when l.level = 'Campus' then coalesce(p_units, '{}') else array[null::text] end loop
      if exists (select 1 from fp_requirements where grant_id = p_grant and library = l.id and unit is not distinct from u) then continue; end if;
      insert into fp_requirements (grant_id, library, topic, name, asks, citation, unit, responsible, due_on, created_by)
        values (p_grant, l.id, l.topic, l.name, l.asks, l.citation, u,
                coalesce(case when u is not null then (select head_person from org_units where id = u) end, p_responsible, g.director), p_due_on, current_person_id())
        returning id into rid;
      insert into fp_history (requirement, by, was, became, note) values (rid, current_person_id(), null, 'Assigned', 'Made from ' || l.template_name || ', ' || l.version);
      made := made + 1;
    end loop;
  end loop;
  perform _publish('federal_programs.template.activated', jsonb_build_object('grant', p_grant, 'template', p_template, 'requirements', made), null);
  return a || jsonb_build_object('id', p_grant, 'made', made);
end $$;

-- A requirement the district adds itself, or a change to one's own assignment and date. The library is never changed.
create or replace function fp_save_requirement(p_grant uuid, p_id uuid, p_fields jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('federal.requirement.assign', 'federal_programs'); f jsonb := coalesce(p_fields, '{}'); r fp_requirements; was uuid; who uuid := nullif(f ->> 'responsible', '')::uuid; ev bigint;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if who is not null and not exists (select 1 from people where id = who and active) then return refuse('federal.requirement.assign', 'Choose a current staff member.'); end if;
  if nullif(f ->> 'unit', '') is not null and not exists (select 1 from org_units where id = f ->> 'unit' and kind = 'campus') then return refuse('federal.requirement.assign', 'Choose a campus, or leave it blank for the district.'); end if;
  if p_id is null then
    if not exists (select 1 from fp_grants where id = p_grant and status = 'Active') then return refuse('federal.requirement.assign', 'No such grant, or it is closed.'); end if;
    if length(trim(coalesce(f ->> 'name', ''))) < 3 then return refuse('federal.requirement.assign', 'Give the requirement a name.'); end if;
    insert into fp_requirements (grant_id, topic, name, asks, citation, unit, responsible, due_on, created_by)
      values (p_grant, coalesce(nullif(trim(f ->> 'topic'), ''), 'Added by the district'), trim(f ->> 'name'), nullif(trim(f ->> 'asks'), ''), nullif(trim(f ->> 'citation'), ''),
              nullif(f ->> 'unit', ''), who, nullif(f ->> 'due_on', '')::date, current_person_id()) returning * into r;
    insert into fp_history (requirement, by, was, became, note) values (r.id, current_person_id(), null, 'Assigned', 'Added by the district');
  else
    select * into r from fp_requirements where id = p_id;
    if not found then return refuse('federal.requirement.assign', 'No such requirement.'); end if;
    was := r.responsible;
    if r.status in ('Accepted', 'Archived') then return refuse('federal.requirement.assign', 'An accepted requirement is not reassigned.'); end if;
    update fp_requirements set responsible = who, due_on = nullif(f ->> 'due_on', '')::date,
           name = case when r.library is null then coalesce(nullif(trim(f ->> 'name'), ''), name) else name end,
           asks = case when r.library is null then nullif(trim(f ->> 'asks'), '') else asks end,
           citation = case when r.library is null then nullif(trim(f ->> 'citation'), '') else citation end
     where id = p_id;
    if who is distinct from r.responsible or nullif(f ->> 'due_on', '')::date is distinct from r.due_on then
      insert into fp_history (requirement, by, was, became, note) values (p_id, current_person_id(), r.status, r.status,
        'Assigned to ' || coalesce(_pf_person(who), 'no one') || coalesce(', due ' || to_char(nullif(f ->> 'due_on', '')::date, 'FMMonth FMDD, YYYY'), ''));
    end if;
  end if;
  if who is not null and who is distinct from was and who <> current_person_id() then
    ev := _publish('federal_programs.requirement.assigned', jsonb_build_object('requirement', coalesce(p_id, r.id), 'person', who), null);
    perform notify(who, 'federal_programs.assigned', jsonb_build_object('title', coalesce(r.name, f ->> 'name'), 'grant', (select name from fp_grants where id = coalesce(p_grant, r.grant_id)),
      'due', coalesce(to_char(nullif(f ->> 'due_on', '')::date, 'FMMonth FMDD'), 'not set')), ev);
  end if;
  return a || jsonb_build_object('id', coalesce(p_id, r.id));
exception when invalid_datetime_format or datetime_field_overflow then return refuse('federal.requirement.assign', 'The due date is a date.');
end $$;

-- Filing a document against a requirement. The file is a Core document: the same file answers as many as it fits.
create or replace function fp_attach_evidence(p_requirement uuid, p_document uuid, p_title text default null, p_note text default null, p_dated_on date default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('federal.contribute'); r fp_requirements; d documents; id_ uuid; n int;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into r from fp_requirements where id = p_requirement;
  if not found or not _fp_works(r) then return refuse('federal.contribute', 'You can file documentation only for a requirement assigned to you, or for the campus you lead.'); end if;
  if r.status in ('Accepted', 'Archived', 'Not applicable') then return refuse('federal.contribute', 'This requirement is ' || lower(r.status) || '. Nothing more is filed against it.'); end if;
  if r.status in ('Submitted', 'Resubmitted', 'Under review') then return refuse('federal.contribute', 'This requirement is with the reviewer. A file can be added if it is returned.'); end if;
  select * into d from documents where id = p_document;
  if not found then return refuse('federal.contribute', 'That file is not on record. Upload it first.'); end if;
  if exists (select 1 from fp_evidence where requirement = p_requirement and document = p_document) then return refuse('federal.contribute', 'That file is already filed against this requirement.'); end if;
  insert into fp_evidence (requirement, document, title, note, dated_on, added_by)
    values (p_requirement, p_document, coalesce(nullif(trim(p_title), ''), d.title), nullif(trim(p_note), ''), p_dated_on, current_person_id()) returning id into id_;
  if r.status = 'Assigned' then perform _fp_move(p_requirement, 'In progress', null); end if;
  select count(*) into n from fp_evidence where document = p_document;
  return a || jsonb_build_object('id', id_, 'also_answers', n - 1);
end $$;

create or replace function fp_submit(p_requirement uuid, p_note text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('federal.contribute'); r fp_requirements;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into r from fp_requirements where id = p_requirement;
  if not found or not _fp_works(r) then return refuse('federal.contribute', 'You can submit only a requirement assigned to you, or for the campus you lead.'); end if;
  if r.status not in ('Assigned', 'In progress', 'Returned') then return refuse('federal.contribute', 'This requirement is ' || lower(r.status) || ' and cannot be submitted.'); end if;
  if not exists (select 1 from fp_evidence where requirement = p_requirement) then return refuse('federal.contribute', 'File at least one document before submitting.'); end if;
  update fp_requirements set submitted_by = current_person_id(), submitted_at = now() where id = p_requirement;
  perform _fp_move(p_requirement, case when r.status = 'Returned' then 'Resubmitted' else 'Submitted' end, p_note);
  perform _publish('federal_programs.requirement.submitted', jsonb_build_object('requirement', p_requirement, 'grant', r.grant_id), null);
  return a || jsonb_build_object('id', p_requirement);
end $$;

create or replace function fp_review(p_requirement uuid, p_accept boolean, p_note text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare r fp_requirements; a jsonb; ev bigint;
begin
  select * into r from fp_requirements where id = p_requirement;
  if not found then return refuse('federal.evidence.review', 'No such requirement.'); end if;
  a := authorize('federal.evidence.review', 'federal_programs', null, array[r.submitted_by]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if r.status not in ('Submitted', 'Resubmitted', 'Under review') then return refuse('federal.evidence.review', 'Only submitted documentation is reviewed.'); end if;
  if p_accept is null then
    perform _fp_move(p_requirement, 'Under review', p_note);
    return a || jsonb_build_object('id', p_requirement, 'status', 'Under review');
  end if;
  if not p_accept and length(trim(coalesce(p_note, ''))) < 5 then return refuse('federal.evidence.review', 'Say what is missing or wrong. The person who submitted it reads this.'); end if;
  update fp_requirements set reviewed_by = current_person_id(), reviewed_at = now() where id = p_requirement;
  perform _fp_move(p_requirement, case when p_accept then 'Accepted' else 'Returned' end, p_note);
  ev := _publish('federal_programs.requirement.' || case when p_accept then 'accepted' else 'returned' end, jsonb_build_object('requirement', p_requirement, 'grant', r.grant_id), null);
  perform notify(r.submitted_by, 'federal_programs.decided', jsonb_build_object('title', r.name, 'decision', case when p_accept then 'accepted' else 'returned' end, 'reason', coalesce(trim(p_note), '')), ev);
  return a || jsonb_build_object('id', p_requirement, 'status', case when p_accept then 'Accepted' else 'Returned' end);
end $$;

create or replace function fp_mark_not_applicable(p_requirement uuid, p_reason text) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('federal.requirement.assign', 'federal_programs'); r fp_requirements;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into r from fp_requirements where id = p_requirement;
  if not found then return refuse('federal.requirement.assign', 'No such requirement.'); end if;
  if r.status in ('Accepted', 'Archived') then return refuse('federal.requirement.assign', 'An accepted requirement stays accepted.'); end if;
  if length(trim(coalesce(p_reason, ''))) < 10 then return refuse('federal.requirement.assign', 'Give the reason. Where the guide prints the only reason it accepts, use that one.'); end if;
  update fp_requirements set not_applicable_reason = trim(p_reason) where id = p_requirement;
  perform _fp_move(p_requirement, 'Not applicable', p_reason);
  return a || jsonb_build_object('id', p_requirement);
end $$;

-- Linking a requirement to the improvement plan it supports: one record, not a copy.
create or replace function fp_link_plan(p_requirement uuid, p_objective uuid, p_strategy uuid default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('federal.requirement.assign', 'federal_programs');
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_objective is not null and not exists (select 1 from pf_objectives where id = p_objective) then return refuse('federal.requirement.assign', 'No such objective.'); end if;
  if p_strategy is not null and not exists (select 1 from pf_strategies where id = p_strategy and (p_objective is null or objective = p_objective)) then return refuse('federal.requirement.assign', 'That strategy is not under that objective.'); end if;
  update fp_requirements set objective = coalesce(p_objective, (select objective from pf_strategies where id = p_strategy)), strategy = p_strategy where id = p_requirement;
  if not found then return refuse('federal.requirement.assign', 'No such requirement.'); end if;
  return a || jsonb_build_object('id', p_requirement);
end $$;

create or replace function fp_close_grant(p_grant uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('federal.grant.manage', 'federal_programs'); r record;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if not exists (select 1 from fp_grants where id = p_grant and status = 'Active') then return refuse('federal.grant.manage', 'No such grant, or it is already closed.'); end if;
  if exists (select 1 from fp_requirements where grant_id = p_grant and status in ('Submitted', 'Resubmitted', 'Under review')) then
    return refuse('federal.grant.manage', 'Documentation is waiting for review. Decide it before closing the grant.'); end if;
  for r in select id from fp_requirements where grant_id = p_grant and status = 'Accepted' loop perform _fp_move(r.id, 'Archived', 'Grant closed'); end loop;
  update fp_grants set status = 'Closed' where id = p_grant;
  return a || jsonb_build_object('id', p_grant, 'open', (select count(*) from fp_requirements where grant_id = p_grant and status not in ('Archived', 'Not applicable')));
end $$;

-- ------------------------------------------------------------------ reads
create or replace function _fp_req_row(r fp_requirements) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('id', r.id, 'grant', r.grant_id, 'grant_name', (select name from fp_grants where id = r.grant_id), 'topic', r.topic, 'name', r.name, 'citation', r.citation,
    'unit', r.unit, 'unit_name', _pf_unit_name(r.unit), 'responsible', r.responsible, 'responsible_name', _pf_person(r.responsible), 'due_on', r.due_on, 'status', r.status, 'flag', _fp_flag(r),
    'files', (select count(*) from fp_evidence e where e.requirement = r.id), 'library', r.library,
    'standing', (select l.standing from fp_library l where l.id = r.library),
    'can_work', _fp_works(r) and r.status in ('Assigned', 'In progress', 'Returned'),
    'can_review', r.status in ('Submitted', 'Resubmitted', 'Under review') and check_authority(current_person_id(), 'federal.evidence.review', 'federal_programs', null, array[r.submitted_by]) is null)
$$;
revoke all on function _fp_req_row(fp_requirements) from public, anon, authenticated;

create or replace function fp_overview() returns jsonb language sql stable security definer set search_path = public as $$
  with rq as (select r, g.name gname, g.program, g.sample, _fp_flag(r) flag from fp_requirements r join fp_grants g on g.id = r.grant_id where g.status = 'Active' and _fp_sees(r)),
       live as (select * from rq where (r).status not in ('Not applicable', 'Archived'))
  select jsonb_build_object('allowed', true, 'office', _fp_can('federal.view'), 'can_manage', _fp_can('federal.grant.manage'), 'sample', exists (select 1 from rq where sample),
    'total', (select count(*) from live), 'accepted', (select count(*) from live where (r).status = 'Accepted'),
    'waiting', (select count(*) from live where (r).status in ('Submitted', 'Resubmitted', 'Under review')),
    'returned', (select count(*) from live where (r).status = 'Returned'),
    'overdue', (select count(*) from live where flag = 'Overdue'), 'due_soon', (select count(*) from live where flag = 'Due soon'),
    'not_applicable', (select count(*) from rq where (r).status = 'Not applicable'),
    'by_grant', (select coalesce(jsonb_agg(jsonb_build_object('grant', gid, 'name', gname, 'program', program, 'total', n, 'accepted', acc, 'waiting', w, 'overdue', od) order by gname), '[]')
       from (select (r).grant_id gid, gname, program, count(*) n, count(*) filter (where (r).status = 'Accepted') acc, count(*) filter (where (r).status in ('Submitted', 'Resubmitted', 'Under review')) w,
                    count(*) filter (where flag = 'Overdue') od from live group by 1, 2, 3) x),
    'by_campus', (select coalesce(jsonb_agg(jsonb_build_object('unit', unit, 'unit_name', _pf_unit_name(unit), 'total', n, 'accepted', acc, 'waiting', w, 'overdue', od) order by (unit is null) desc, _pf_unit_name(unit)), '[]')
       from (select (r).unit unit, count(*) n, count(*) filter (where (r).status = 'Accepted') acc, count(*) filter (where (r).status in ('Submitted', 'Resubmitted', 'Under review')) w,
                    count(*) filter (where flag = 'Overdue') od from live group by 1) x),
    'attention', (select coalesce(jsonb_agg(_fp_req_row(y.r) order by (y.r).due_on nulls last), '[]') from
       (select r from live where (r).status in ('Submitted', 'Resubmitted', 'Under review', 'Returned') or flag in ('Overdue', 'Due soon') order by (r).due_on nulls last limit 40) y))
   where current_person_id() is not null and (select current_level()) between 1 and 5
$$;

create or replace function fp_grant_list() returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('allowed', true, 'can_manage', _fp_can('federal.grant.manage'),
    'this_year', to_char(_pf_today() - interval '7 months', 'YYYY') || '-' || to_char(_pf_today() + interval '5 months', 'YY'),
    'people', (select coalesce(jsonb_agg(jsonb_build_object('id', id, 'name', full_name, 'title', title) order by full_name), '[]') from people where active and level between 1 and 5 and _fp_can('federal.grant.manage')),
    'grants', (select coalesce(jsonb_agg(jsonb_build_object('id', g.id, 'name', g.name, 'program', g.program, 'school_year', g.school_year, 'status', g.status, 'sample', g.sample, 'director_name', _pf_person(g.director),
        'award', g.award, 'current', g.award + coalesce((select sum(change) from fp_amendments m where m.grant_id = g.id), 0),
        'requirements', (select count(*) from fp_requirements r where r.grant_id = g.id and r.status not in ('Not applicable', 'Archived')),
        'accepted', (select count(*) from fp_requirements r where r.grant_id = g.id and r.status = 'Accepted')) order by g.school_year desc, g.name), '[]')
      from fp_grants g where _fp_can('federal.view') or exists (select 1 from fp_requirements r where r.grant_id = g.id and _fp_sees(r))))
   where current_person_id() is not null and (select current_level()) between 1 and 5
$$;

create or replace function fp_grant(p_id uuid) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('allowed', true, 'id', g.id, 'name', g.name, 'program', g.program, 'agency', g.agency, 'identifier', g.identifier, 'grant_ref', g.grant_ref, 'school_year', g.school_year,
    'period_start', g.period_start, 'period_end', g.period_end, 'award', g.award, 'restrictions', g.restrictions, 'director', g.director, 'director_name', _pf_person(g.director), 'status', g.status, 'sample', g.sample,
    'office', _fp_can('federal.view'), 'can_manage', _fp_can('federal.grant.manage') and g.status = 'Active', 'can_assign', _fp_can('federal.requirement.assign') and g.status = 'Active',
    'current', g.award + coalesce((select sum(change) from fp_amendments m where m.grant_id = g.id), 0),
    'amendments', (select coalesce(jsonb_agg(jsonb_build_object('on_date', m.on_date, 'change', m.change, 'note', m.note, 'by', _pf_person(m.entered_by)) order by m.on_date), '[]') from fp_amendments m where m.grant_id = g.id and _fp_can('federal.view')),
    'allocations', (select coalesce(jsonb_agg(jsonb_build_object('unit', x.unit, 'unit_name', _pf_unit_name(x.unit), 'amount', x.amount, 'note', x.note) order by _pf_unit_name(x.unit)), '[]') from fp_allocations x where x.grant_id = g.id and (_fp_can('federal.view') or _pf_leads(x.unit))),
    'requirements', (select coalesce(jsonb_agg(_fp_req_row(r) order by (select min(l.sort) from fp_library l where l.id = r.library) nulls last, r.topic, r.name, _pf_unit_name(r.unit)), '[]') from fp_requirements r where r.grant_id = g.id and _fp_sees(r)),
    'templates', (select coalesce(jsonb_agg(distinct jsonb_build_object('id', l.template, 'name', l.template_name, 'version', l.version, 'standing', l.standing, 'program', l.program,
                     'items', (select count(*) from fp_library z where z.template = l.template), 'campus_items', (select count(*) from fp_library z where z.template = l.template and z.level = 'Campus'))), '[]') from fp_library l),
    'units', (select coalesce(jsonb_agg(jsonb_build_object('id', u.id, 'name', u.name) order by u.name), '[]') from org_units u where u.kind = 'campus' and _fp_can('federal.view')),
    'people', (select coalesce(jsonb_agg(jsonb_build_object('id', id, 'name', full_name, 'title', title) order by full_name), '[]') from people where active and level between 1 and 5 and _fp_can('federal.requirement.assign')))
  from fp_grants g where g.id = p_id and (_fp_can('federal.view') or exists (select 1 from fp_requirements r where r.grant_id = g.id and _fp_sees(r)))
$$;

create or replace function fp_requirement(p_id uuid) returns jsonb language sql stable security definer set search_path = public as $$
  select _fp_req_row(r) || jsonb_build_object('allowed', true, 'asks', r.asks, 'not_applicable_reason', r.not_applicable_reason, 'can_assign', _fp_can('federal.requirement.assign'),
    'submitted_by', _pf_person(r.submitted_by), 'submitted_at', r.submitted_at, 'reviewed_by', _pf_person(r.reviewed_by), 'reviewed_at', r.reviewed_at,
    'library_item', (select jsonb_build_object('item', l.item, 'template_name', l.template_name, 'version', l.version, 'standing', l.standing, 'evidence', to_jsonb(l.evidence), 'not_applicable', l.not_applicable, 'note', l.note,
        'source', (select jsonb_build_object('citation', s.citation, 'url', s.url, 'read_on', s.read_on) from pf_sources s where s.id = l.source),
        'law', (select jsonb_build_object('citation', s.citation, 'url', s.url, 'read_on', s.read_on) from pf_sources s where s.id = l.law_source)) from fp_library l where l.id = r.library),
    'plan_link', (select jsonb_build_object('objective', o.statement, 'strategy', (select description from pf_strategies where id = r.strategy), 'plan', gl.plan, 'plan_title', (select title from pf_plans where id = gl.plan))
                    from pf_objectives o join pf_goals gl on gl.id = o.goal where o.id = r.objective),
    'evidence', (select coalesce(jsonb_agg(jsonb_build_object('id', e.id, 'document', e.document, 'title', e.title, 'note', e.note, 'dated_on', e.dated_on, 'added_by', _pf_person(e.added_by), 'added_at', e.added_at,
        'sha256', left(d.sha256, 12), 'path', d.storage_path,
        'also_answers', (select coalesce(jsonb_agg(jsonb_build_object('name', r2.name, 'unit_name', _pf_unit_name(r2.unit))), '[]') from fp_evidence e2 join fp_requirements r2 on r2.id = e2.requirement where e2.document = e.document and e2.requirement <> r.id and _fp_sees(r2)))
        order by e.added_at), '[]') from fp_evidence e join documents d on d.id = e.document where e.requirement = r.id),
    'history', (select coalesce(jsonb_agg(jsonb_build_object('at', h.at, 'by', _pf_person(h.by), 'was', h.was, 'became', h.became, 'note', h.note) order by h.at, h.id), '[]') from fp_history h where h.requirement = r.id),
    'my_files', (select coalesce(jsonb_agg(x order by x ->> 'title'), '[]') from (select distinct jsonb_build_object('document', e.document, 'title', e.title) x from fp_evidence e join fp_requirements r2 on r2.id = e.requirement
                   where r2.grant_id = r.grant_id and _fp_sees(r2) and not exists (select 1 from fp_evidence e3 where e3.requirement = r.id and e3.document = e.document)) y),
    'objectives', (select coalesce(jsonb_agg(jsonb_build_object('id', o.id, 'label', left(o.statement, 90) || ' · ' || p.title) order by p.title, o.seq), '[]') from pf_objectives o join pf_goals gl on gl.id = o.goal join pf_plans p on p.id = gl.plan
                    where _fp_can('federal.requirement.assign') and p.status in ('Approved', 'Draft', 'Submitted', 'Returned') and p.school_year = (select school_year from fp_grants where id = r.grant_id)
                      and (r.unit is null or p.unit is not distinct from r.unit or p.kind = 'District')),
    'people', (select coalesce(jsonb_agg(jsonb_build_object('id', id, 'name', full_name, 'title', title) order by full_name), '[]') from people where active and level between 1 and 5 and _fp_can('federal.requirement.assign')))
  from fp_requirements r where r.id = p_id and _fp_sees(r)
$$;

-- A person's own list: what is assigned to them or to the campus they lead, and what waits for their review.
create or replace function fp_my_evidence() returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('allowed', true,
    'sample', exists (select 1 from fp_grants g where g.sample and g.status = 'Active'),
    'mine', (select coalesce(jsonb_agg(_fp_req_row(r) order by (r.status in ('Accepted', 'Not applicable', 'Archived')), r.due_on nulls last, r.name), '[]')
               from fp_requirements r join fp_grants g on g.id = r.grant_id where g.status = 'Active' and (r.responsible = current_person_id() or _pf_leads(r.unit))),
    'to_review', (select coalesce(jsonb_agg(_fp_req_row(r) order by r.submitted_at), '[]') from fp_requirements r
                   where r.status in ('Submitted', 'Resubmitted', 'Under review') and check_authority(current_person_id(), 'federal.evidence.review', 'federal_programs', null, array[r.submitted_by]) is null))
   where current_person_id() is not null and (select current_level()) between 1 and 5
$$;

create or replace function fp_library_overview() returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('allowed', true,
    'items', (select coalesce(jsonb_agg(jsonb_build_object('id', l.id, 'template_name', l.template_name, 'version', l.version, 'standing', l.standing, 'program', l.program, 'topic', l.topic, 'item', l.item, 'name', l.name,
        'asks', l.asks, 'citation', l.citation, 'evidence', to_jsonb(l.evidence), 'not_applicable', l.not_applicable, 'note', l.note, 'level', l.level,
        'law', (select s.citation from pf_sources s where s.id = l.law_source), 'law_url', (select s.url from pf_sources s where s.id = l.law_source),
        'in_use', (select count(*) from fp_requirements r where r.library = l.id and _fp_sees(r))) order by l.sort), '[]') from fp_library l),
    'sources', (select coalesce(jsonb_agg(to_jsonb(s) order by s.sort), '[]') from pf_sources s where s.id like 'usc-%' or s.id like 'cfr-%' or s.id like 'tea-%'))
   where current_person_id() is not null and (select current_level()) between 1 and 5
$$;

-- The audit package: one grant (and, if asked, one campus), every requirement with its files, decisions and history,
-- and what is still outstanding. The screen prints it; the files open from their links.
create or replace function fp_audit_package(p_grant uuid, p_unit text default null) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('allowed', true, 'made_at', now(), 'made_by', _pf_person(current_person_id()),
    'grant', jsonb_build_object('name', g.name, 'program', g.program, 'agency', g.agency, 'identifier', g.identifier, 'school_year', g.school_year, 'period_start', g.period_start, 'period_end', g.period_end,
       'award', g.award, 'current', g.award + coalesce((select sum(change) from fp_amendments m where m.grant_id = g.id), 0), 'grant_ref', g.grant_ref, 'director', _pf_person(g.director), 'sample', g.sample),
    'unit_name', case when p_unit is not null then _pf_unit_name(p_unit) end,
    'allocations', (select coalesce(jsonb_agg(jsonb_build_object('unit_name', _pf_unit_name(x.unit), 'amount', x.amount) order by _pf_unit_name(x.unit)), '[]') from fp_allocations x where x.grant_id = g.id and (p_unit is null or x.unit = p_unit)),
    'requirements', (select coalesce(jsonb_agg(jsonb_build_object('topic', r.topic, 'name', r.name, 'citation', r.citation, 'unit_name', _pf_unit_name(r.unit), 'status', r.status, 'responsible', _pf_person(r.responsible),
        'due_on', r.due_on, 'not_applicable_reason', r.not_applicable_reason, 'submitted_by', _pf_person(r.submitted_by), 'submitted_at', r.submitted_at, 'reviewed_by', _pf_person(r.reviewed_by), 'reviewed_at', r.reviewed_at,
        'files', (select coalesce(jsonb_agg(jsonb_build_object('title', e.title, 'dated_on', e.dated_on, 'added_by', _pf_person(e.added_by), 'added_at', e.added_at, 'sha256', d.sha256) order by e.added_at), '[]')
                    from fp_evidence e join documents d on d.id = e.document where e.requirement = r.id),
        'history', (select coalesce(jsonb_agg(jsonb_build_object('at', h.at, 'by', _pf_person(h.by), 'was', h.was, 'became', h.became, 'note', h.note) order by h.at, h.id), '[]') from fp_history h where h.requirement = r.id))
        order by (select min(l.sort) from fp_library l where l.id = r.library) nulls last, r.topic, r.name, _pf_unit_name(r.unit)), '[]')
      from fp_requirements r where r.grant_id = g.id and (p_unit is null or r.unit = p_unit or r.unit is null)))
  from fp_grants g where g.id = p_grant and _fp_can('federal.view')
$$;

-- ------------------------------------------------------------------ the App: a person's to-dos
create or replace function federal_evidence_todo(p_args jsonb) returns table (key text, title text, detail text, due date, link text)
language sql stable security definer set search_path = public as $$
  select r.id::text, case when r.status = 'Returned' then 'Correct and resubmit: ' else 'File documentation: ' end || r.name,
         concat_ws(' · ', (select name from fp_grants where id = r.grant_id), nullif(_pf_unit_name(r.unit), 'District')), r.due_on, '#/planning_funding/evidence?requirement=' || r.id
    from fp_requirements r join fp_grants g on g.id = r.grant_id
   where g.status = 'Active' and r.responsible = current_person_id() and r.status in ('Assigned', 'In progress', 'Returned')
$$;
create or replace function federal_review_todo(p_args jsonb) returns table (key text, title text, detail text, due date, link text)
language sql stable security definer set search_path = public as $$
  select r.id::text, 'Review documentation: ' || r.name, concat_ws(' · ', (select name from fp_grants where id = r.grant_id), 'submitted by ' || _pf_person(r.submitted_by)), null::date,
         '#/planning_funding/evidence?requirement=' || r.id
    from fp_requirements r
   where r.status in ('Submitted', 'Resubmitted', 'Under review') and check_authority(current_person_id(), 'federal.evidence.review', 'federal_programs', null, array[r.submitted_by]) is null
$$;
revoke all on function federal_evidence_todo(jsonb), federal_review_todo(jsonb) from public, anon, authenticated;
select _register_provider('todo', 'federal_programs.evidence', 'federal_programs', 'federal_evidence_todo(jsonb)', 'Compliance documentation assigned to you');
select _register_provider('todo', 'federal_programs.review', 'federal_programs', 'federal_review_todo(jsonb)', 'Compliance documentation waiting for your review');

select _hand_functions_to_app();
