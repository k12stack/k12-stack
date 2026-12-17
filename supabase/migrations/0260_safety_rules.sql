-- 0260 Safety and Security Stack, phase 1: the stack in the catalog, and what Texas asks, read
-- (docs/work-orders/2026-12-17-safety.md; design in docs/design/safety.md; research in docs/knowledge-base/safety/).
--
-- The stack enters the catalog as coming soon; 0261 turns it on. Module `safety`, department Safety and Security,
-- tables ss_*. The office it reports to is the district's own choice (the catalog only suggests the COO).
--
-- What Texas law, the commissioner's rules and agency guidance ask of a district for school safety is the same for
-- every district, so it is universal data: no district column, read by every signed-in person, written only by
-- migrations (CLAUDE.md, "Universal data and district data").
--
-- How this was read, and what that means for a screen:
--   * Every source carries the day it was read and HOW. The sources were read for the design on December 16 and 17,
--     2026. This build did not read them again.
--   * The State's own statute pages did not open. Statutes were read from an unofficial copy that showed a
--     verification date of May 26, 2025, which is before the 2025 changes took effect. Every statute item therefore
--     says what to confirm, and the 2025 changes are recorded from the Texas Education Agency's letters, as guidance.
--   * A source that was not read is listed with no day and the words NOT READ. No item rests on it.
--   * Law, rule and guidance are kept apart: `standing` says which. A letter that describes a law is guidance.
--   * A screen that shows an item with `confirm` set says "Pause and confirm". No screen says a district is compliant.
--   * Nothing here is a retention period. What the State's schedule names, and what it does not, is ss_retention.

insert into stacks (id, name) values ('safety', 'Safety and Security') on conflict (id) do nothing;
insert into stack_catalog (app_id, name, default_chief, status, sort) values
  ('safety', 'Safety and Security Stack', 'coo', 'coming_soon', 6)
on conflict (app_id) do nothing;
insert into catalog_departments (department_id, app_id, department_name, stack_id, sort) values
  ('safety', 'safety', 'Safety and Security', 'safety', 1)
on conflict (department_id) do nothing;

create table ss_sources (
  id text primary key,
  citation text not null,
  title text not null,
  kind text not null check (kind in ('Statute', 'Regulation', 'Agency guidance', 'Other guidance', 'Records schedule')),
  url text not null,
  read_on date,                       -- null: not read
  read text,                          -- what was read and how
  says text not null,
  sort int not null default 0,
  check (read_on is null or coalesce(read, '') <> '')
);
create table ss_requirements (
  code text primary key,
  source text not null references ss_sources(id),
  topic text not null check (topic in ('Plans, committee and audit', 'Buildings, doors and equipment', 'Drills, exercises and events',
                                       'Threat assessment', 'State monitoring', 'People, training and money', 'Confidentiality and public access')),
  standing text not null check (standing in ('Law', 'Rule', 'Guidance')),
  cite text not null,
  label text not null,
  asks text not null,
  -- How often, for the calendar. Null: standing, or only when something happens.
  cadence text check (cadence in ('Each school year', 'Each semester', 'Each semester and summer', 'Each week', 'Twice a year', 'Every three years')),
  times int check (times between 1 and 12),      -- how many in each period of the cadence
  scope text check (scope in ('Campus', 'District')),
  confirm text,                       -- null: read word for word from the adopted text. Otherwise what a person confirms first.
  sort int not null,
  check ((cadence is null) = (times is null)), check (cadence is null or scope is not null)
);
-- What the State's retention schedule names for these records, and what it does not. A period is never invented:
-- where no series was found the row says so, in the words the repository uses for an unread rule.
create table ss_retention (
  record text primary key,
  what text not null,
  series_number text,                 -- a series in retention_series, or null
  period text not null,               -- the schedule's own words, or the UNVERIFIED line
  basis text not null,
  sort int not null
);
do $$ declare t text; begin
  foreach t in array array['ss_sources', 'ss_requirements', 'ss_retention'] loop
    execute format('alter table %I enable row level security', t);
    execute format('create policy %I on %I for select to authenticated using (true)', t || '_read', t);
    execute format('revoke all on %I from public, anon', t);
    execute format('revoke insert, update, delete, truncate on %I from k12_app, authenticated', t);
    execute format('grant select on %I to authenticated, k12_app', t);
  end loop;
end $$;

-- ------------------------------------------------------------------ sources
insert into ss_sources (id, citation, title, kind, url, read_on, read, says, sort) values
 ('tec-37.108', 'Educ. Code 37.108', 'Multihazard emergency operations plan; safety and security audit', 'Statute',
  'https://texas.public.law/statutes/tex._educ._code_section_37.108', '2026-12-16',
  'Read from an unofficial copy that showed a verification date of May 26, 2025, before the 2025 changes took effect. The State''s own statute pages did not open.',
  'A district adopts and carries out a multihazard emergency operations plan, audits every facility at least once every three years by the Texas School Safety Center''s procedures and reports the results to the board and the Center. Subsection (c-2) lists what the public may verify about the plan.', 10),
 ('tec-37.109', 'Educ. Code 37.109', 'School safety and security committee', 'Statute',
  'https://texas.public.law/statutes/tex._educ._code_section_37.109', '2026-12-16',
  'Read from an unofficial copy that showed a verification date of May 26, 2025, before the 2025 changes took effect.',
  'Each district has a safety and security committee with named members. It meets at least once in each semester and once in the summer, and the open meetings law applies to it.', 11),
 ('tec-37.115', 'Educ. Code 37.115', 'Threat assessment and safe and supportive school program and team', 'Statute',
  'https://texas.public.law/statutes/tex._educ._code_section_37.115', '2026-12-16',
  'Read from an unofficial copy that showed a verification date of May 26, 2025, before the 2025 changes took effect.',
  'The board sets up a threat assessment and safe and supportive school team to serve each campus. Members are trained. A parent is told before an assessment and given the findings. A serious risk goes to the superintendent at once. Team materials stay in the student''s school record until the student turns 24.', 12),
 ('tec-37.1083', 'Educ. Code 37.1083', 'Agency monitoring of school district safety and security requirements', 'Statute',
  'https://texas.public.law/statutes/tex._educ._code_section_37.1083', '2026-12-16',
  'Read from an unofficial copy that showed a verification date of May 26, 2025, before the 2025 changes took effect.',
  'The Texas Education Agency monitors districts, including a detailed vulnerability assessment of each district about once every four years, chosen at random. The report goes to the superintendent and the safety committee. Subsection (j) makes the records confidential under Government Code 418.177 and 418.181.', 13),
 ('tec-37.1084', 'Educ. Code 37.1084', 'Regional school safety review teams', 'Statute',
  'https://texas.public.law/statutes/tex._educ._code_section_37.1084', '2026-12-17',
  'Read from an unofficial copy that showed a verification date of May 26, 2025, before the 2025 changes took effect.',
  'A regional team carries out intruder detection audits each year. The superintendent is told seven days ahead. The report goes to the superintendent and the safety committee.', 14),
 ('tec-37.117', 'Educ. Code 37.117', 'Silent panic alert technology; emergency response maps', 'Statute',
  'https://texas.public.law/statutes/tex._educ._code_section_37.117', '2026-12-17',
  'Listed in the design''s sources as read on December 16 or 17, 2026; the later day is recorded. Read from an unofficial copy verified May 26, 2025, which predates the 2025 additions, so what it now asks is recorded from the agency''s July 17, 2025 letter.',
  'The section the 2025 Legislature used for silent panic alert technology in classrooms and for maps given to emergency responders. Its current words were not read.', 15),
 ('tec-37.2071', 'Educ. Code 37.2071', 'District multihazard emergency operations plan review and verification', 'Statute',
  'https://texas.public.law/statutes/tex._educ._code_section_37.2071', '2026-12-17',
  'Read from an unofficial copy that showed a verification date of May 26, 2025, before the 2025 changes took effect.',
  'The Texas School Safety Center reviews district plans on a cycle. A district sends its plan within 30 days of a request and corrects what the Center finds. The Center escalates at one month and at three months, and an uncorrected plan leads to a public hearing and can lead to a conservator.', 16),
 ('tec-37.0814', 'Educ. Code 37.0814', 'Armed security officer required at each campus', 'Statute',
  'https://statutes.capitol.texas.gov/Docs/ED/htm/ED.37.htm#37.0814', null, null,
  'NOT READ. What is recorded about the armed officer and the good cause exception comes from the Texas Association of School Boards'' explanation and the agency''s July 17, 2025 letter, as guidance.', 17),
 ('tec-48.160', 'Educ. Code 48.160', 'School safety allotment', 'Statute',
  'https://statutes.capitol.texas.gov/Docs/ED/htm/ED.48.htm#48.160', null, null,
  'NOT READ. The allotment''s amounts and uses are recorded from the agency''s July 17, 2025 letter, as guidance.', 18),
 ('gov-418', 'Gov''t Code 418.177 and 418.181', 'Confidentiality of certain information relating to emergency response and critical infrastructure', 'Statute',
  'https://statutes.capitol.texas.gov/Docs/GV/htm/GV.418.htm', null, null,
  'NOT READ. Cited here only through Educ. Code 37.1083(j) and 19 TAC 103.1213(d), which name these two sections.', 19),
 ('tac-103.1209', '19 TAC 103.1209', 'Mandatory school drills', 'Regulation',
  'https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-adopted/26-07-103-1209.pdf', '2026-12-17',
  'Read word for word from the adopted text on the Texas Education Agency''s site (amended effective July 26, 2026).',
  'Sets how many of each drill a campus holds in a school year, and what a district does about drills for students with an individualized education program or a Section 504 plan.', 20),
 ('tac-103.1215', '19 TAC 103.1215', 'School safety requirements', 'Regulation',
  'https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-adopted/26-08-103-1215.pdf', '2026-12-17',
  'Read word for word from the adopted text on the Texas Education Agency''s site (effective September 1, 2026, replacing 19 TAC 61.1031).',
  'The facility and operating standards: door numbering, exterior doors closed, latched and locked, weekly exterior door inspections, twice-yearly maintenance checks, site plans given to responders, a yearly certification, and that the records are kept.', 21),
 ('tac-103.1211', '19 TAC 103.1211', 'Active threat exercises', 'Regulation',
  'https://www.law.cornell.edu/regulations/texas/19-Tex-Admin-Code-SS-103-1211', '2026-12-17',
  'Read from an unofficial copy (Cornell Legal Information Institute), not from the State''s own site.',
  'An active threat exercise is optional. A district that holds one gives notice, lets people opt in, does not surprise them, reviews it afterward and sends data to the Texas School Safety Center.', 22),
 ('tac-103.1213', '19 TAC 103.1213', 'Sentinel reporting', 'Regulation',
  'https://regulations.justia.com/states/texas/title-19/part-2/chapter-103/subchapter-cc/section-103-1213', '2026-12-17',
  'Read from an unofficial copy (Justia), not from the State''s own site.',
  'A district uses the State''s Sentinel system for threat assessments, monitoring documents, its calendar, addresses, emergency contacts, closures and emergency events.', 23),
 ('tac-153.1015', '19 TAC 153.1015', 'Mental health training', 'Regulation',
  'https://www.law.cornell.edu/regulations/texas/19-Tex-Admin-Code-SS-153-1015', '2026-12-17',
  'Read from an unofficial copy (Cornell Legal Information Institute), not from the State''s own site.',
  'Sets the share of employees who regularly work with students that must have completed mental health training before each school year.', 24),
 ('tac-103.1217', '19 TAC 103.1217', 'Safety at extracurricular events', 'Regulation',
  'https://tea.texas.gov/sites/default/files/taa-letters/taa-2026-09-24-school-safety-updates.pdf', null, null,
  'NOT READ. The rule''s text was not read. What it asks is recorded from the agency''s September 24, 2026 letter, as guidance.', 25),
 ('tac-103.1219', '19 TAC 103.1219', 'Conservator for school safety', 'Regulation',
  'https://tea.texas.gov/sites/default/files/taa-letters/taa-2026-09-24-school-safety-updates.pdf', null, null,
  'NOT READ. The rule''s text was not read. What it does is recorded from the agency''s September 24, 2026 letter, as guidance.', 26),
 ('tea-2025-07-17', 'TEA letter, July 17, 2025', 'School Safety: 89th Legislative Updates', 'Agency guidance',
  'https://tea.texas.gov/about-tea/news-and-multimedia/correspondence/taa-letters/school-safety-89th-legislative-updates', '2026-12-16',
  'Read on the Texas Education Agency''s site. It is the agency''s description of the 2025 laws, not the laws'' text.',
  'Describes what the 2025 Legislature changed: plan contents, the committee''s members, silent panic alert technology, a breaching tool and a ballistic shield at each campus, maps for responders, the yearly renewal of a good cause exception, a certified public information officer, meetings with the sheriff, and the safety allotment.', 30),
 ('tea-2025-01-23', 'TEA letter, January 23, 2025', 'Required Reporting Through Sentinel', 'Agency guidance',
  'https://tea.texas.gov/about-tea/news-and-multimedia/correspondence/taa-letters/required-reporting-through-sentinel', '2026-12-16',
  'Read on the Texas Education Agency''s site.',
  'Explains the Sentinel reporting rule: the calendar, addresses and emergency contacts, closures recorded at once, and monitoring documents on request.', 31),
 ('tea-2025-04-17', 'TEA letter, April 17, 2025', 'Behavioral Threat Assessments in Sentinel', 'Agency guidance',
  'https://tea.texas.gov/about-tea/news-and-multimedia/correspondence/taa-letters/behavioral-threat-assessments-in-sentinel', '2026-12-17',
  'Listed in the design''s sources as read on December 16 or 17, 2026; the later day is recorded. Read on the Texas Education Agency''s site.',
  'From August 1, 2025, threat assessment teams conduct and report every assessment in Sentinel with the State''s instrument, manual and field guide.', 32),
 ('tea-2026-04-16', 'TEA letter, April 16, 2026', 'School Safety Updates', 'Agency guidance',
  'https://tea2.tea.texas.gov/system/files/taa-letters/taa-2026-04-16-school-safety-updates.pdf', '2026-12-16',
  'Read on the Texas Education Agency''s site.',
  'Describes the enhanced monitoring tiers for campuses with repeated intruder detection findings, and that emergency events are reported in Sentinel.', 33),
 ('tea-2026-09-24', 'TEA letter, September 24, 2026', 'School Safety Updates', 'Agency guidance',
  'https://tea.texas.gov/sites/default/files/taa-letters/taa-2026-09-24-school-safety-updates.pdf', '2026-12-17',
  'Read on the Texas Education Agency''s site.',
  'Announces the rules in force for 2026-2027: amended drills (103.1209), the safety requirements (103.1215), extracurricular events (103.1217) and the conservator rule (103.1219), and that security reviews of new space are certified in Sentinel from August 1, 2026.', 34),
 ('tea-report-2024-25', 'TEA report, 2024-2025', 'Report on School Safety and Security in Texas, 2024-2025', 'Agency guidance',
  'https://tea.texas.gov/about-tea/government-relations-and-legal/government-relations/report-on-school-safety-and-security-in-texas-2024-2025.pdf', '2026-12-17',
  'Read on the Texas Education Agency''s site.',
  'What the agency found in its audits and assessments, and what it asks of a district after an intruder detection finding.', 35),
 ('txssc-audit', 'TxSSC audit toolkit', 'Safety and security audit toolkit', 'Agency guidance',
  'https://txssc.txstate.edu/tools/ss-audit-toolkit/', '2026-12-17',
  'Read on the Texas School Safety Center''s site.',
  'The Center''s audit procedures. The current cycle for school districts runs September 1, 2026 to August 31, 2029. The reporting dates for the cycle were not yet set when this was read.', 36),
 ('txssc-bta', 'TxSSC threat assessment requirements', 'Behavioral threat assessment requirements', 'Agency guidance',
  'https://txssc.txstate.edu/tools/tam-toolkit/requirements', '2026-12-17',
  'Read on the Texas School Safety Center''s site.',
  'The Center''s summary of what the law asks of a threat assessment team, including a member who knows the student''s disability when the student receives special education.', 37),
 ('tasb-armed', 'TASB, armed security officers', 'Frequently asked questions about armed security officers', 'Other guidance',
  'https://tasb.org/resources/faqs-about-armed-security-officers', '2026-12-17',
  'Listed in the design''s sources as read on December 16 or 17, 2026; the later day is recorded. An association''s explanation, not the law and not an agency.',
  'Explains the armed officer at each campus and the good cause exception a board may claim with a written alternative standard.', 38),
 ('tsl-sd', 'Local Schedule SD', 'Retention Schedule for Records of Public School Districts, third edition', 'Records schedule',
  'https://www.tsl.texas.gov/slrm/localretention/schedule_sd', '2026-12-17',
  'Read on the Texas State Library and Archives Commission''s site. The series are also in this repository''s records knowledge base, verified December 2, 2026.',
  'Part 14, School Safety Records, names evacuation and fire exit plans, fire drill records and fire safety inspection reports. Part 18 names visitor logs. No series was found that names threat assessments, safety audits, lockdown drills or door inspections.', 40);

-- ------------------------------------------------------------------ what the sources ask
-- `u` is the line every statute item carries: the copy that was read is older than the 2025 changes.
insert into ss_requirements (code, source, topic, standing, cite, label, asks, cadence, times, scope, confirm, sort)
select v.code, v.source, v.topic, v.standing, v.cite, v.label, v.asks, v.cadence, v.times, v.scope,
       case when s.kind = 'Statute' then concat_ws(' ', v.confirm, 'Read from an unofficial copy last verified May 26, 2025. Confirm against the current text.') else v.confirm end, v.sort
  from (values
 -- plans, committee and audit
 ('plan.eop', 'tec-37.108', 'Plans, committee and audit', 'Law', '37.108(a) and (f)', 'Emergency operations plan',
  'The district adopts and carries out a multihazard emergency operations plan. It names a chain of command and covers portable buildings, people with disabilities, notifying parents, psychological safety and access for substitutes.',
  null, null::int, null, null, 10),
 ('plan.review', 'tec-37.108', 'Plans, committee and audit', 'Law', '37.108(c-2)', 'The plan is reviewed each year',
  'The public may verify that the plan was reviewed within the last 12 months. The stack keeps the day of each review so the district can answer.',
  'Each school year', 1, 'District', 'The stack treats this as a review to hold each school year. Confirm that reading.', 11),
 ('plan.eop_2025', 'tea-2025-07-17', 'Plans, committee and audit', 'Guidance', 'TEA, July 17, 2025', 'What the plan covers from 2025',
  'The plan uses standard response protocol terms, covers prevention, mitigation, preparedness, response, reunification and recovery, and adds provisions for extracurricular activities.',
  null, null, null, 'This is the agency''s description of the 2025 law. Confirm against the statute.', 12),
 ('plan.rail', 'tec-37.108', 'Plans, committee and audit', 'Law', '37.108(d)', 'Train derailment',
  'A district with a facility within 1,000 yards of a railroad track includes a policy for a train derailment in its plan.', null, null, null, null, 13),
 ('plan.polling', 'tec-37.108', 'Plans, committee and audit', 'Law', '37.108(e)', 'Polling places',
  'A district includes in its plan a policy for buildings used as polling places.', null, null, null, null, 14),
 ('plan.txssc_request', 'tec-37.2071', 'Plans, committee and audit', 'Law', '37.2071', 'Sending the plan to the Center',
  'When the Texas School Safety Center asks for the plan, the district sends it within 30 days and corrects what the Center finds. The Center escalates at one month and at three months.', null, null, null, null, 15),
 ('audit.cycle', 'tec-37.108', 'Plans, committee and audit', 'Law', '37.108(b)', 'Safety and security audit',
  'At least once every three years the district audits each facility by the Texas School Safety Center''s procedures and reports the results to the board and to the Center.',
  'Every three years', 1, 'District', null, 16),
 ('audit.cycle_dates', 'txssc-audit', 'Plans, committee and audit', 'Guidance', 'TxSSC audit toolkit', 'The current audit cycle',
  'The cycle for school districts runs September 1, 2026 to August 31, 2029.',
  null, null, null, 'The Center had not set the reporting dates for this cycle when this was read. Confirm the dates with the Center.', 17),
 ('committee.members', 'tec-37.109', 'Plans, committee and audit', 'Law', '37.109(a-1)', 'Who sits on the committee',
  'The committee includes the board president, a second trustee, the superintendent, a classroom teacher, law enforcement, emergency management and two parents, among others the section names.',
  null, null, null, 'The full list was not copied word for word. Confirm each seat against the section.', 18),
 ('committee.sped', 'tea-2025-07-17', 'Plans, committee and audit', 'Guidance', 'TEA, July 17, 2025', 'A special education administrator',
  'From 2025 the committee also includes a special education administrator.', null, null, null,
  'This is the agency''s description of the 2025 law. Confirm against the statute.', 19),
 ('committee.meets', 'tec-37.109', 'Plans, committee and audit', 'Law', '37.109(c)', 'When the committee meets',
  'The committee meets at least once during each academic semester and at least once during the summer.',
  'Each semester and summer', 1, 'District', null, 20),
 ('committee.notice', 'tec-37.109', 'Plans, committee and audit', 'Law', '37.109(d)', 'Notice and open meetings',
  'The committee''s meetings fall under the open meetings law, with notice posted as for a board meeting. It may meet in closed session as that law allows.',
  null, null, null, 'Which items may be closed is a question for the district''s counsel.', 21),
 -- buildings, doors and equipment
 ('door.closed', 'tac-103.1215', 'Buildings, doors and equipment', 'Rule', '103.1215', 'Exterior doors closed, latched and locked',
  'Exterior doors stay closed, latched and locked unless they are actively monitored or inside a secured area.', null, null, null, null, 30),
 ('door.numbered', 'tac-103.1215', 'Buildings, doors and equipment', 'Rule', '103.1215', 'Every exterior door is numbered',
  'Each exterior door is numbered on the inside and on the outside.', null, null, null, null, 31),
 ('door.weekly', 'tac-103.1215', 'Buildings, doors and equipment', 'Rule', '103.1215(d)(1)', 'Weekly exterior door inspection',
  'Board policy requires an inspection of every exterior door, during school hours, at least once a week. The findings go to the principal and the safety committee and are kept for the audit.',
  'Each week', 1, 'Campus', null, 32),
 ('door.maintenance', 'tac-103.1215', 'Buildings, doors and equipment', 'Rule', '103.1215(d)(3)', 'Maintenance checks',
  'At least twice a year the district confirms that doors, window locks, fences and gates, panic alerts, 9-1-1 location data, key boxes and radios all work, and fixes what does not promptly.',
  'Twice a year', 1, 'Campus', null, 33),
 ('site.plan', 'tac-103.1215', 'Buildings, doors and equipment', 'Rule', '103.1215(d)(2)', 'Site plans',
  'An accurate floor plan with door numbers, oriented to true north, is kept in each main office. Electronic copies go to 9-1-1, the Department of Public Safety, emergency service districts, law enforcement and first responders, who are allowed a walk-through.',
  null, null, null, null, 34),
 ('site.review', 'tea-2026-09-24', 'Buildings, doors and equipment', 'Guidance', 'TEA, September 24, 2026', 'Security review of new space',
  'Each new, acquired or substantially renovated facility has a security review before students occupy it. From August 1, 2026 the review is certified in Sentinel.',
  null, null, null, 'Recorded from the agency''s letter. Confirm against 19 TAC 103.1215.', 35),
 ('cert.annual', 'tac-103.1215', 'Buildings, doors and equipment', 'Rule', '103.1215', 'Yearly certification',
  'Each year the district certifies that it meets the facility and operating standards, as part of the ongoing audit, keeps the certification and gives it to the agency on request.',
  'Each school year', 1, 'District', null, 36),
 ('equip.panic', 'tea-2025-07-17', 'Buildings, doors and equipment', 'Guidance', 'TEA, July 17, 2025 (Educ. Code 37.117)', 'Silent panic alert technology',
  'From 2025-2026 every classroom has silent panic alert technology that reaches emergency services.',
  null, null, null, 'This is the agency''s description of the 2025 law. Confirm against the statute.', 37),
 ('equip.breach', 'tea-2025-07-17', 'Buildings, doors and equipment', 'Guidance', 'TEA, July 17, 2025', 'Breaching tool and ballistic shield',
  'From 2025-2026 each campus keeps at least one breaching tool and one ballistic shield.',
  null, null, null, 'This is the agency''s description of the 2025 law. Confirm against the statute.', 38),
 -- drills, exercises and events
 ('drill.secure', 'tac-103.1209', 'Drills, exercises and events', 'Rule', '103.1209', 'Secure drill',
  'One secure drill each school year: practice locking the perimeter against a threat outside.', 'Each school year', 1, 'Campus', null, 50),
 ('drill.lockdown', 'tac-103.1209', 'Drills, exercises and events', 'Rule', '103.1209', 'Lockdown drill',
  'Two lockdown drills each school year, one in each semester: practice securing rooms against a threat inside.', 'Each semester', 1, 'Campus', null, 51),
 ('drill.evacuation', 'tac-103.1209', 'Drills, exercises and events', 'Rule', '103.1209', 'Evacuation drill',
  'One evacuation drill each school year: practice leaving the building.', 'Each school year', 1, 'Campus', null, 52),
 ('drill.shelter', 'tac-103.1209', 'Drills, exercises and events', 'Rule', '103.1209', 'Shelter drill',
  'One shelter drill each school year, for severe weather or hazardous materials.', 'Each school year', 1, 'Campus', null, 53),
 ('drill.fire', 'tac-103.1209', 'Drills, exercises and events', 'Rule', '103.1209', 'Fire drill',
  'Fire drills follow the local fire authority. Where there is none, four each school year, two in each semester.',
  'Each semester', 2, 'Campus', 'The count depends on the district''s local fire authority. Enter what it asks on the campus''s profile; until then the rule''s own count is used.', 54),
 ('drill.accommodations', 'tac-103.1209', 'Drills, exercises and events', 'Rule', '103.1209(d)', 'Drill accommodations',
  'The district names a person to see that each campus reviews every individualized education program and Section 504 plan for safety needs. Accommodations are documented locally, no personal information goes in the plan, and only staff may assist a student.',
  'Each school year', 1, 'Campus', null, 55),
 ('exercise.active', 'tac-103.1211', 'Drills, exercises and events', 'Rule', '103.1211', 'Active threat exercise',
  'Optional. If one is held: two weeks'' notice, people opt in, no surprise, an after-action review, and data sent to the Texas School Safety Center.',
  null, null, null, 'Read from an unofficial copy. Confirm the notice period and what is sent before holding one.', 56),
 ('event.plan', 'tea-2026-09-24', 'Drills, exercises and events', 'Guidance', 'TEA, September 24, 2026 (19 TAC 103.1217)', 'Extracurricular events',
  'From September 23, 2026: a written site security and medical plan for an event of more than 250 people, one uniformed peace officer for each 1,000 at an event of more than 1,000, emergency equipment ready and a named incident commander.',
  null, null, null, 'The rule''s text was not read. Recorded from the agency''s letter. Confirm against 19 TAC 103.1217.', 57),
 -- threat assessment
 ('threat.team', 'tec-37.115', 'Threat assessment', 'Law', '37.115(c)', 'A team for each campus',
  'The board sets up a threat assessment and safe and supportive school team to serve each campus. Members complete training from the Texas School Safety Center or a regional education service center.', null, null, null, null, 70),
 ('threat.sped', 'txssc-bta', 'Threat assessment', 'Guidance', 'TxSSC', 'Special education knowledge',
  'When the student receives special education, the team adds a member who knows the student''s disability.',
  null, null, null, 'This is the Center''s summary of the 2025 law. Confirm against the statute.', 71),
 ('threat.parent', 'tec-37.115', 'Threat assessment', 'Law', '37.115(f-1) and (f-2)', 'Telling the parent',
  'The parent is told before the assessment, invited to take part, and given the findings afterward.', null, null, null, null, 72),
 ('threat.serious', 'tec-37.115', 'Threat assessment', 'Law', '37.115(h)', 'A serious risk',
  'A serious risk is reported to the superintendent at once, and the superintendent tries at once to reach the parent.', null, null, null, null, 73),
 ('threat.staff', 'tea-2025-07-17', 'Threat assessment', 'Guidance', 'TEA, July 17, 2025', 'Telling teaching staff',
  'Teaching staff who may be affected are told about a threat to the campus as soon as it is safe and practicable.',
  null, null, null, 'This is the agency''s description of the 2025 law. Confirm against the statute.', 74),
 ('threat.sentinel', 'tac-103.1213', 'Threat assessment', 'Rule', '103.1213', 'Assessments are done in Sentinel',
  'Every assessment is conducted and reported in Sentinel with the State''s instrument, manual and field guide. Assessments move with a student through Sentinel.',
  null, null, null, 'Read from an unofficial copy. No source read says whether a district may keep its own notes outside Sentinel; this stack keeps none.', 75),
 ('threat.record', 'tec-37.115', 'Threat assessment', 'Law', '37.115(j-1)', 'How long the record is kept',
  'Team materials stay in the student''s school record until the student turns 24.', null, null, null, null, 76),
 -- state monitoring
 ('monitor.ida', 'tec-37.1084', 'State monitoring', 'Law', '37.1084', 'Intruder detection audit',
  'A regional team tests campus access each year and reviews door logs. The superintendent has seven days'' notice. The report goes to the superintendent and the safety committee.', null, null, null, null, 90),
 ('monitor.corrective', 'tea-report-2024-25', 'State monitoring', 'Guidance', 'TEA report, 2024-2025', 'After a finding',
  'Within 60 calendar days of a finding: put it on a board agenda, fix door defects, train staff and substitutes in person, send the agency an improvement plan, and review it at the next committee meeting.',
  null, null, null, 'From the agency''s report, as guidance. Confirm the steps and the 60 days against the finding letter the district receives.', 91),
 ('monitor.dva', 'tec-37.1083', 'State monitoring', 'Law', '37.1083', 'District vulnerability assessment',
  'The agency assesses access control, emergency procedures and the other duties about once every four years, chosen at random, and reports the corrective actions it requires.', null, null, null, null, 92),
 ('sentinel.upkeep', 'tac-103.1213', 'State monitoring', 'Rule', '103.1213(e)(3)', 'Sentinel upkeep',
  'By June 30 each year the district enters next year''s calendar and verifies facility addresses and emergency contacts. Changes are entered within three business days and closures at once.',
  'Each school year', 1, 'District', 'Read from an unofficial copy. Confirm the date for the year in hand.', 93),
 ('sentinel.events', 'tac-103.1213', 'State monitoring', 'Rule', '103.1213(e)(3)(D)', 'Emergency events',
  'Events such as a firearm found on campus or a bomb or terroristic threat are reported in Sentinel. That does not replace the report to local law enforcement.',
  null, null, null, 'Read from an unofficial copy. Confirm which events are listed.', 94),
 ('monitor.enhanced', 'tea-2026-04-16', 'State monitoring', 'Guidance', 'TEA, April 16, 2026', 'Enhanced monitoring',
  'Campuses with repeated audit findings are placed in tiers with closer oversight.', null, null, null,
  'Agency guidance. The tier is whatever the agency assigns.', 95),
 ('monitor.conservator', 'tea-2026-09-24', 'State monitoring', 'Guidance', 'TEA, September 24, 2026 (19 TAC 103.1219)', 'Conservator',
  'From September 1, 2026 the commissioner may assign a conservator when a district refuses monitoring or leaves a finding open for a year.',
  null, null, null, 'The rule''s text was not read. Recorded from the agency''s letter.', 96),
 -- people, training and money
 ('people.officer', 'tasb-armed', 'People, training and money', 'Guidance', 'TASB (Educ. Code 37.0814)', 'Armed officer at each campus',
  'An armed security officer is present at each campus in regular school hours, or the board claims a good cause exception with a written alternative standard.',
  null, null, null, 'The statute was not read. Recorded from an association''s explanation. Confirm against Educ. Code 37.0814.', 110),
 ('people.exception', 'tea-2025-07-17', 'People, training and money', 'Guidance', 'TEA, July 17, 2025', 'Renewing a good cause exception',
  'From 2025 a board reviews and renews a good cause exception every year.',
  'Each school year', 1, 'District', 'This is the agency''s description of the 2025 law. It applies only to a district that claims an exception.', 111),
 ('people.marshals', 'tea-2025-07-17', 'People, training and money', 'Guidance', 'TEA, July 17, 2025', 'School marshals',
  'A district with school marshals adopts written regulations for them.', null, null, null,
  'This is the agency''s description of the 2025 law. Confirm against the statute.', 112),
 ('people.mh_training', 'tac-153.1015', 'People, training and money', 'Rule', '153.1015', 'Mental health training',
  'Employees who regularly work with students complete mental health training: half before 2026-2027, three quarters before 2027-2028 and all before 2028-2029.',
  null, null, null, 'Read from an unofficial copy. Confirm the shares and the years.', 113),
 ('people.pio', 'tea-2025-07-17', 'People, training and money', 'Guidance', 'TEA, July 17, 2025', 'Public information officer',
  'The district has a public information officer certified by the Texas Division of Emergency Management within a year of appointment, with continuing education each year.',
  null, null, null, 'This is the agency''s description of the 2025 law. Confirm against the statute.', 114),
 ('people.sheriff', 'tea-2025-07-17', 'People, training and money', 'Guidance', 'TEA, July 17, 2025', 'Meetings with the sheriff',
  'The district attends the sheriff''s school safety meetings: twice a year in a county of fewer than 350,000 people, once a year in a larger one.',
  null, null, null, 'This is the agency''s description of the 2025 law. Confirm against the statute.', 115),
 ('money.allotment', 'tea-2025-07-17', 'People, training and money', 'Guidance', 'TEA, July 17, 2025 (Educ. Code 48.160)', 'School safety allotment',
  'The allotment is spent only as the law allows, and the district certifies that in its audit. The letter gives it as $20 for each student in attendance and $33,540 for each campus.',
  null, null, null, 'The statute was not read and the amounts change by appropriation. Pause and confirm.', 116),
 -- confidentiality and public access
 ('conf.monitoring', 'tec-37.1083', 'Confidentiality and public access', 'Law', '37.1083(j)', 'Monitoring records are confidential',
  'Audit and monitoring records are confidential under Government Code 418.177 and 418.181 and are not released as public information.',
  null, null, null, 'The two Government Code sections were not read. What may be withheld is a question for the district''s counsel.', 130),
 ('conf.public', 'tec-37.108', 'Confidentiality and public access', 'Law', '37.108(c-2)', 'What the public may verify',
  'The public may still verify listed facts about the plan, such as that it exists, when it was reviewed, what drills are held and when the audit was done.',
  null, null, null, 'The list was not copied word for word. Confirm each item against the subsection before publishing.', 131)
 ) v(code, source, topic, standing, cite, label, asks, cadence, times, scope, confirm, sort)
  join ss_sources s on s.id = v.source;

-- ------------------------------------------------------------------ how long the records are kept
insert into ss_retention (record, what, series_number, period, basis, sort) values
 ('fire_drill', 'A fire drill record', 'SD3525-02', '3 years.', 'Local Schedule SD, Part 14: Fire drill records.', 1),
 ('fire_inspection', 'A fire safety inspection report', 'SD3525-03', '5 years.', 'Local Schedule SD, Part 14: Fire safety inspection reports.', 2),
 ('evacuation_plan', 'An evacuation or fire exit plan', 'SD3525-01', 'US.', 'Local Schedule SD, Part 14: Evacuation and fire exit plans. US means until superseded.', 3),
 ('threat_log', 'Threat assessment team materials', null, 'Until the student turns 24.',
  'Educ. Code 37.115(j-1), read from an unofficial copy. The case itself is in Sentinel; this stack holds only that the steps happened. Counsel has not confirmed how this stack''s log is classified.', 4),
 ('door_inspection', 'A weekly exterior door inspection or a maintenance check', null, 'UNVERIFIED — LEGAL REVIEW REQUIRED',
  'No series in Local Schedule SD was found that names it. 19 TAC 103.1215 says the records are kept for the audit and gives no period.', 5),
 ('drill', 'A drill other than a fire drill, and its review', null, 'UNVERIFIED — LEGAL REVIEW REQUIRED',
  'No series in Local Schedule SD was found that names lockdown, secure, evacuation or shelter drills.', 6),
 ('audit', 'A safety and security audit, its findings and corrective actions', null, 'UNVERIFIED — LEGAL REVIEW REQUIRED',
  'No series in Local Schedule SD was found that names a safety and security audit.', 7),
 ('committee', 'Safety and security committee agendas and minutes', null, 'UNVERIFIED — LEGAL REVIEW REQUIRED',
  'Whether the committee''s minutes fall under the governing body''s minutes series is a question for the records officer and counsel.', 8),
 ('plan', 'The emergency operations plan and its reviews', null, 'UNVERIFIED — LEGAL REVIEW REQUIRED',
  'Only evacuation and fire exit plans are named in Part 14. No series was found for the plan as a whole.', 9);

select _hand_functions_to_app();
