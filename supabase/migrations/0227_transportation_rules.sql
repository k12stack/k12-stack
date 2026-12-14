-- 0227 Transportation Stack, phase 1: the rules, read (docs/work-orders/2026-12-12-transportation.md; design in
-- docs/design/transportation.md; sources and how each was read in docs/knowledge-base/transportation/README.md).
--
-- What this is: what Texas law, agency rules and agency guidance ask of a district that carries students, and what
-- three map providers' terms allow, as universal data with the day each source was read (the pf_sources pattern
-- of 0214). The same for every district, written only by migrations.
--
-- Rules set here:
--   * A source has the day it was read and what was read, and how. A source that was not read has no day and its
--     text opens with NOT READ. No item rests on a source that was not read.
--   * An item is a faithful paraphrase of the cited subsection. Where the reading was partial, went through a
--     summary, states a figure the Legislature or an agency can change, or two sources disagree, the item carries
--     what a person has to confirm. A screen that shows such an item says "Pause and confirm".
--   * Guidance is stored as guidance and provider terms as provider terms, never as law.
--   * Rates are not stored. A rate is a dated value a district confirms (design rule 5).
--   * Nothing here decides anything about a student, a driver or a bus, and no screen says compliant, eligible for
--     funding or safe. This migration adds no screen and no function; the stack stays "coming soon" until phase 2.

create table tr_sources (
  id text primary key, citation text not null, title text not null,
  kind text not null check (kind in ('Statute', 'Regulation', 'Agency guidance', 'Provider terms')),
  url text not null,
  read_on date,                 -- the day this build read it at the source; null means it was not read
  read text,                    -- what was read, and how
  says text not null,           -- what the system takes from it, in plain words; opens with NOT READ when it was not read
  sort int not null default 0,
  check (read_on is null or coalesce(read, '') <> '')
);
create table tr_requirements (
  code text primary key, source text not null references tr_sources(id),
  topic text not null check (topic in ('Who rides and funding', 'Reports and records', 'Drivers', 'Buses and equipment', 'On the road', 'Maps and addresses')),
  cite text not null,           -- the section or subsection, as printed
  label text not null,          -- a short name, the system's own words
  asks text not null,           -- a faithful paraphrase of what the cited text asks for or allows
  confirm text,                 -- what a person has to confirm before relying on the item; null when it was read in full at the source
  sort int not null
);
do $$
declare t text;
begin
  foreach t in array array['tr_sources', 'tr_requirements'] loop
    execute format('alter table %I enable row level security', t);
    execute format('create policy %I on %I for select to authenticated using (true)', t || '_read', t);
    execute format('revoke all on %I from public, anon', t);
    execute format('revoke insert, update, delete, truncate on %I from k12_app, authenticated', t);
    execute format('grant select on %I to authenticated, k12_app', t);
  end loop;
end $$;

-- ------------------------------------------------------------------ sources
insert into tr_sources (id, citation, title, kind, url, read_on, read, says, sort) values
 ('tec-34', 'Tex. Educ. Code ch. 34', 'Transportation', 'Statute', 'https://statutes.capitol.texas.gov/Docs/ED/htm/ED.34.htm', date '2026-12-13',
  'Sections 34.001 to 34.015 on the official statutes site, in a browser. The page said it was current through the 89th Legislature, 2nd Called Session, 2025.',
  'Who may run buses and with which vehicles, the safety standards the Department of Public Safety sets, seat belts, other uses of buses, and the yearly collision report. No section 34.0021 is on the page: the evacuation training an earlier note named was not found, so nothing is built on it.', 10),
 ('tec-48.151', 'Tex. Educ. Code 48.151', 'Transportation allotment', 'Statute', 'https://statutes.capitol.texas.gov/Docs/ED/htm/ED.48.htm', date '2026-12-13',
  'Subsections (a) to (n) on the official statutes site, in a browser. The history lines under the section were not read.',
  'Who counts as an eligible rider and what the State pays for: regular and special routes, hazardous and high-risk areas, career and technology, private transportation and bus passes. The rates are set in the General Appropriations Act, which was not read. Subsections (i), (j), (m) and (n) (county systems, the Texas School for the Deaf, dual credit and disaster meals) are not itemised.', 11),
 ('tac-19-61.1016', '19 Tex. Admin. Code 61.1016', 'Hazardous transportation funding', 'Regulation', 'https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-tac-currently-effect/ch061aa.pdf', date '2026-12-13',
  'The Texas Education Agency''s copy of the chapter (page header: February 2024 update), through a tool that summarised it. Not read word for word, and the Secretary of State''s copy was not read.',
  'The board policy a district files before it reports hazardous-area miles, when the miles are reported, and the limit on them. The copy said the rule was adopted in 2018 and amended effective March 2, 2021.', 12),
 ('tea-handbook-2023', 'TEA School Transportation Allotment Handbook, effective beginning with the 2023-2024 school year', 'School Transportation Allotment Handbook', 'Agency guidance',
  'https://tea.texas.gov/finance-and-grants/state-funding/2023-2024-school-transportation-allotment-handbook1.pdf', date '2026-12-13',
  'Sections 1 to 13 of the agency''s PDF (cover dated October 2023), through a tool that summarised it. Not read word for word. Section 14 and the appendices were not read.',
  'Guidance, not law. How the agency expects riders, miles and route days to be counted and recorded, and the two yearly reports. It prints rates; they are not stored here.', 20),
 ('tc-547.701', 'Tex. Transp. Code 547.701, 547.7011, 547.7012 and 547.7015', 'School bus equipment and the Department''s rules', 'Statute', 'https://statutes.capitol.texas.gov/Docs/TN/htm/TN.547.htm', date '2026-12-13',
  'The four sections in full on the official statutes site, in a browser. 547.701 showed its last amendment as Acts 2025, 89th Leg., R.S., ch. 772 (S.B. 546), effective September 1, 2025. The rest of the chapter was not read.',
  'Lamps, the stop arm, when warning lights are used, advertising, three-point seat belts and the one-time seat belt report, and that the Department''s school bus rules are part of every district transportation contract.', 30),
 ('tc-521.022', 'Tex. Transp. Code 521.022', 'Restrictions on operators of certain school buses', 'Statute', 'https://statutes.capitol.texas.gov/Docs/TN/htm/TN.521.htm', date '2026-12-13',
  'The section on the official statutes site, in a browser. Subsection (h)(1) was not read.',
  'Who may drive a school bus: age, licence, the yearly physical and driving record check, the safety certificate and the criminal history check before hiring.', 31),
 ('tc-545', 'Tex. Transp. Code 545.2535 and 545.426', 'Operating a school bus', 'Statute', 'https://statutes.capitol.texas.gov/Docs/TN/htm/TN.545.htm', date '2026-12-13',
  'The two sections in full on the official statutes site, in a browser. The chapter''s sections on passing a stopped bus, school bus speed limits, the driver''s seat belt and wireless devices were seen only in part and are not itemised.',
  'The stop at a railroad crossing, the closed door, the design capacity, and no standing or sitting on the floor.', 32),
 ('tac-37-14', '37 Tex. Admin. Code ch. 14', 'School bus safety standards (Department of Public Safety)', 'Regulation',
  'https://texas-sos.appianportalsgov.com/rules-and-meetings?interface=VIEW_TAC&part=1&title=37', date '2026-12-13',
  'Sections 14.11, 14.12, 14.14 and 14.35 in full on the Secretary of State''s rules site, in a browser. The point tables of 14.14 are a picture on that site and were not read. Not read: 14.13, 14.31 to 14.34, 14.36, and subchapters A, D and E.',
  'What a district checks before it employs a school bus driver and every year after, and how long the safety training certificate lasts. The chapter showed a review date of May 8, 2026.', 33),
 -- named by the sources above, and not read
 ('gaa-rates', 'General Appropriations Act, transportation allotment rates', 'The rates for each mile', 'Statute', 'https://www.lbb.texas.gov/', null, null,
  'NOT READ. Educ. Code 48.151(c) and (g) say the rates are set here. Until a person confirms a rate with its year, no screen shows one.', 40),
 ('tec-29.003', 'Tex. Educ. Code 29.003', 'Eligibility for special education', 'Statute', 'https://statutes.capitol.texas.gov/Docs/ED/htm/ED.29.htm', null, null,
  'NOT READ. Named by Educ. Code 48.151(b)(2).', 41),
 ('tec-22', 'Tex. Educ. Code ch. 22', 'Criminal history records of school employees', 'Statute', 'https://statutes.capitol.texas.gov/Docs/ED/htm/ED.22.htm', null, null,
  'NOT READ. Named by 37 Tex. Admin. Code 14.11 for a driver''s criminal history record.', 42),
 ('penal-49', 'Tex. Penal Code 49.04, 49.045, 49.07 and 49.08', 'Intoxication offenses', 'Statute', 'https://statutes.capitol.texas.gov/Docs/PE/htm/PE.49.htm', null, null,
  'NOT READ. Named by Transp. Code 521.022(d) and 37 Tex. Admin. Code 14.14(h) as the convictions that bar a driver for ten years.', 43),
 ('usc-42-11434a', '42 U.S.C. 11434a', 'Homeless children and youths: definitions', 'Statute', 'https://uscode.house.gov/', null, null,
  'NOT READ. Named by Educ. Code 48.151(b)(1). The transportation federal law requires to a student''s school of origin was not read either.', 44),
 ('cfr-49-391', '49 CFR 391.41 and 391.43', 'Physical qualifications and the medical examination of drivers', 'Regulation', 'https://www.ecfr.gov/current/title-49/part-391', null, null,
  'NOT READ. Named by 37 Tex. Admin. Code 14.12 as the standard for the yearly physical.', 45),
 ('federal-drivers', 'Federal rules on commercial driver licences and on drug and alcohol testing', 'Commercial drivers', 'Regulation', 'https://www.ecfr.gov/current/title-49', null, null,
  'NOT READ. No section is cited until it is read.', 46),
 ('federal-plans', 'Federal law on transportation written into a student''s plan (special education and Section 504)', 'Transportation as a related service', 'Statute', 'https://www.ecfr.gov/current/title-34', null, null,
  'NOT READ. No section is cited until it is read. The TEA handbook, as guidance, describes a special-program rider by the student''s plan.', 47),
 ('dps-bus-specs-2025', 'Texas School Bus Specifications, 2025 (Department of Public Safety)', 'School bus specifications', 'Agency guidance',
  'https://www.dps.texas.gov/sites/default/files/documents/schoolbus/txschoolbusspecs/2025txschoolbusspecs.pdf', null, null,
  'NOT READ. 37 Tex. Admin. Code ch. 14, subchapter D was not read either, so how these specifications bind a district is not confirmed.', 48),
 -- map providers' terms, read for owner decisions T2 (addresses to points) and T5 (Google)
 ('census-geocoder', 'U.S. Census Bureau Geocoder, Geocoding Services API', 'Census Geocoder', 'Provider terms', 'https://geocoding.geo.census.gov/geocoder/Geocoding_Services_API.html', date '2026-12-13',
  'The API documentation page, through a tool that summarised a copy stored on October 26, 2026. Not read word for word. The page states no terms of use and no rate limit; none was read elsewhere.',
  'A public service for addresses in the United States that needs no key. Using it sends addresses to the Census Bureau.', 60),
 ('nominatim-policy', 'OpenStreetMap Foundation, Nominatim Usage Policy', 'Nominatim public service', 'Provider terms', 'https://operations.osmfoundation.org/policies/nominatim/', date '2026-12-13',
  'The policy page, through a tool that summarised a copy stored on December 13, 2026. Not read word for word.',
  'The free public service is for light use. A district that wants this geocoder runs its own copy.', 61),
 ('google-maps-terms', 'Google Maps Platform Service Specific Terms', 'Google Maps Platform', 'Provider terms', 'https://cloud.google.com/maps-platform/terms/maps-service-terms', date '2026-12-13',
  'The terms page in its Spanish edition (last modified October 15, 2026), through a tool that summarised a copy stored on October 26, 2026. Not read word for word and not read in English.',
  'Google''s geocoding and routing results may not be shown with a map that is not Google''s, and coordinates from its geocoder may be kept only for a limited time. The open map of this stack and Google''s results do not mix.', 62);

-- ------------------------------------------------------------------ what each asks
insert into tr_requirements (code, source, topic, cite, label, asks, confirm, sort) values
 -- Educ. Code 48.151
 ('elig.two_miles', 'tec-48.151', 'Who rides and funding', '48.151(b)(1)', 'Regular eligible student',
  'A regular eligible student lives two or more miles from the campus of regular attendance, measured along the shortest route that may be traveled on public roads, and is not classified as eligible for special education services; or is a homeless child or youth as federal law defines one.', null, 10),
 ('elig.special', 'tec-48.151', 'Who rides and funding', '48.151(b)(2)', 'Eligible special education student',
  'A student who is eligible for special education services under Educ. Code 29.003 and who would be unable to attend classes without special transportation services.',
  'Section 29.003 was not read. The student''s plan decides; the stack records what Student Records shows.', 11),
 ('fund.rate', 'tec-48.151', 'Who rides and funding', '48.151(c)', 'The regular rate',
  'The district is entitled to an allotment at a rate for each mile for each regular eligible student, set by the Legislature in the General Appropriations Act.',
  'The appropriations act was not read. A rate is a dated value a person confirms.', 12),
 ('fund.hazard', 'tec-48.151', 'Who rides and funding', '48.151(d)', 'Hazardous and high-risk areas',
  'A district may receive up to 10 percent more of its regular allotment for carrying children who live within two miles of their campus and would face hazardous traffic conditions or a high risk of violence if they walked.', null, 13),
 ('fund.hazard_board', 'tec-48.151', 'Who rides and funding', '48.151(d-1)', 'The board names the areas',
  'For that funding the board explains the hazardous traffic conditions or the risk of violence and identifies the specific areas. The subsection defines both terms and refers to law enforcement records for a high-risk area.', null, 14),
 ('fund.walking', 'tec-48.151', 'Who rides and funding', '48.151(d-2)', 'Walking programs',
  'A district may use that funding for a walking program for students in those areas, and reports the program''s finances each semester.',
  'Only the outline of this subsection was noted. Read it before building a screen on it.', 15),
 ('fund.private', 'tec-48.151', 'Who rides and funding', '48.151(e)', 'Private or commercial transportation',
  'Private or commercial transportation may be paid for eligible students in isolated areas or to avoid extreme hardship.',
  'Only the outline of this subsection was noted, and the amounts are set elsewhere. The handbook, as guidance, says requests are decided case by case and inconvenience is not hardship.', 16),
 ('fund.cte', 'tec-48.151', 'Who rides and funding', '48.151(f)', 'Career and technology routes',
  'Transportation to another campus or site for a career and technology program is paid on the actual miles, at the district''s official per-mile rate for extracurricular travel.',
  'The handbook''s summary gave a different basis (the district''s regular cost per mile for the year before). The two were not reconciled. Pause and confirm.', 17),
 ('fund.special_rate', 'tec-48.151', 'Who rides and funding', '48.151(g)', 'The special rate',
  'The rate for special transportation is the regular rate plus $0.13, or a greater amount set by appropriation.',
  'The appropriations act was not read. A rate is a dated value a person confirms.', 18),
 ('fund.use', 'tec-48.151', 'Who rides and funding', '48.151(h)', 'What the money is for',
  'The allotment is used only to provide transportation services.', null, 19),
 ('fund.child_care', 'tec-48.151', 'Who rides and funding', '48.151(k)', 'Child-care and grandparent stops',
  'The allotment is not reduced because a student rides to or from a child-care facility or a grandparent''s residence that the parent designated under Educ. Code 34.007.', null, 20),
 ('fund.pass', 'tec-48.151', 'Who rides and funding', '48.151(l)', 'Bus passes',
  'A district may serve an eligible student with a bus pass or card for another transportation system.',
  'Only the outline of this subsection was noted. The handbook, as guidance, lists daily, weekly and monthly passes and says replacements are not paid.', 21),
 -- 19 TAC 61.1016 (read through a summary)
 ('hazard.policy', 'tac-19-61.1016', 'Who rides and funding', '61.1016(c) and (d)', 'The hazardous area policy',
  'To report hazardous-area miles, a district sends the Texas Education Agency a policy its board adopted that explains the specific areas, before the school year. A request for a high-risk area includes law enforcement records. A walking program uses trained adults with background checks.',
  'Read through a summary, not word for word. Confirm the rule''s text and the date before relying on it.', 30),
 ('hazard.mileage', 'tac-19-61.1016', 'Reports and records', '61.1016(d)', 'Hazardous area miles',
  'The year''s hazardous area miles are reported by August 1, on the Route Services Report.',
  'Read through a summary, not word for word. Confirm the date for the year in hand.', 31),
 ('hazard.limit', 'tac-19-61.1016', 'Who rides and funding', '61.1016(e)', 'The limit',
  'Hazardous area funding is limited to 10 percent of the district''s two-or-more-mile service. Riders on a bus are paid at the regular rate; walking in a high-risk area is paid at $1.00 a mile.',
  'Read through a summary, not word for word. The dollar figure is not stored as a rate. Pause and confirm.', 32),
 -- Educ. Code ch. 34
 ('safety.standards', 'tec-34', 'Buses and equipment', '34.002', 'Safety standards',
  'The Department of Public Safety, with the Texas Education Agency''s advice, sets safety standards for school buses. A district meets or exceeds them. A district that does not is ineligible for the transportation allotment until the first anniversary of the day it began to comply.', null, 40),
 ('vehicle.kinds', 'tec-34', 'Buses and equipment', '34.003', 'Which vehicle for which trip',
  'On a route with 10 or more students a district uses school buses or mass transit motor buses; passenger cars may carry fewer than 10. For a school activity, buses carry 15 or more students in one vehicle; passenger cars or passenger vans may carry fewer than 15. A car or van carries no more than it was designed for and each person is secured by a safety belt. A passenger van is built for 15 or fewer people, the driver included.', null, 41),
 ('road.no_standing_34', 'tec-34', 'On the road', '34.004', 'No standing',
  'A district may not let a child stand on a school bus or passenger van that is moving.', null, 42),
 ('system.board', 'tec-34', 'Who rides and funding', '34.007(a)', 'The board may run a system',
  'A board may establish and operate an economical public school transportation system. Its drivers are certified under the Department of Public Safety''s standards.', null, 43),
 ('rider.designated_stop', 'tec-34', 'Who rides and funding', '34.007(b)(2)', 'A child-care facility or a grandparent''s home',
  'A parent may designate a child-care facility or a grandparent''s residence, in place of the child''s home, as the regular place to be picked up or dropped off, if it is an approved stop on an approved route.', null, 44),
 ('system.contracts', 'tec-34', 'Who rides and funding', '34.008', 'Contracts',
  'A board may contract for all or part of its transportation with a mass transit authority, a commercial transportation company or a juvenile board.', null, 45),
 ('use.other', 'tec-34', 'Reports and records', '34.010', 'Other uses of buses',
  'Buses may be used for trips other than home to school as the board allows, and the cost of that use is kept apart from home-to-school transportation in what the district reports.',
  'Only the outline of this section was noted. Read it before building the cost screens.', 46),
 ('belt.instruction', 'tec-34', 'Buses and equipment', '34.012', 'Seat belt instruction',
  'The chapter provides for a program that teaches the proper use of seat belts on buses.',
  'Who runs the program and what a district owes under it was not noted. Read the section before a screen cites it.', 47),
 ('belt.wear', 'tec-34', 'On the road', '34.013', 'Students wear seat belts',
  'A district requires a student riding a bus to wear a seat belt if the bus is equipped with seat belts for all passengers.', null, 48),
 ('report.collisions', 'tec-34', 'Reports and records', '34.015', 'The yearly collision report',
  'A district reports each year to the Texas Education Agency the collisions its buses were in: the type of bus, whether it had seat belts and which kind, the students and adults involved, the number and kinds of injuries, and whether each injured person was wearing a belt. The agency publishes the reports.', null, 49),
 -- Transp. Code 547
 ('bus.lamps', 'tc-547.701', 'Buses and equipment', '547.701(a) and (b)', 'Lamps, mirror and stop arm',
  'A school bus has a convex mirror and four alternately flashing red signal lamps that can be seen at 500 feet. It may have rooftop warning lamps and movable stop arms that meet the State''s specifications; a stop arm is used only while the bus is stopped to load or unload.', null, 60),
 ('road.warning_lights', 'tc-547.701', 'On the road', '547.701(c) and (c-1)', 'Warning lights',
  'The driver turns on all flashing warning lights when stopping or stopped on a highway for students to board or leave. The lights are used only for that, or while stopped to hand food or technology equipment to a student or a parent.', null, 61),
 ('bus.advertising', 'tc-547.701', 'Buses and equipment', '547.701(d)', 'Advertising',
  'A bus may not carry outside advertising that distracts from its safety warning equipment. A bus that does is out of service until it complies.', null, 62),
 ('bus.three_point', 'tc-547.701', 'Buses and equipment', '547.701(e)', 'Three-point seat belts',
  'A bus a district operates or contracts for has a three-point seat belt for each passenger and the driver, unless the board determines that the district''s budget does not permit buying a bus so equipped, or fitting belts would void the bus''s warranty. Here a bus includes a school activity bus, a multifunction school activity bus and a school-chartered bus.', null, 63),
 ('report.seat_belts_once', 'tc-547.701', 'Reports and records', '547.701(f)', 'The one-time seat belt report',
  'A board that makes that budget determination sends the Texas Education Agency, and presents at a public meeting, a report of how many of its buses have no seat belts, two-point belts and three-point belts, and the estimated cost of equipping the rest. It was due not later than the end of the 2025-2026 school year. The requirement expires January 1, 2028.',
  'Whether your board made the determination, and whether the report was presented and sent, is for a person to confirm. The stack reminds; it does not file.', 64),
 ('bus.activity_colour', 'tc-547.701', 'Buses and equipment', '547.7012', 'Multifunction activity buses',
  'A multifunction school activity bus may not be painted National School Bus Glossy Yellow.', null, 65),
 ('bus.department_rules', 'tc-547.701', 'Buses and equipment', '547.7015', 'The Department''s rules',
  'The Department of Public Safety adopts and enforces rules on the design, color, lighting, equipment, construction and operation of school buses a district owns, operates or contracts for. The rules bind each district, its officers, employees and contractors, and are part of any district transportation contract.',
  'The rules themselves (37 Tex. Admin. Code ch. 14, subchapter D, and the 2025 specifications) were not read.', 66),
 -- Transp. Code 521.022
 ('driver.age_licence', 'tc-521.022', 'Drivers', '521.022(a) and (b)', 'Age and licence',
  'A person under 18 may not drive a school bus carrying students. A driver 18 or older holds the appropriate class of licence for the vehicle.', null, 70),
 ('driver.physical', 'tc-521.022', 'Drivers', '521.022(c)', 'The yearly physical',
  'A driver meets the Department''s mental and physical requirements and passes an examination each year.',
  'The federal standard the Department''s rule points to (49 CFR 391.41 and 391.43) was not read.', 71),
 ('driver.record', 'tc-521.022', 'Drivers', '521.022(d)', 'The yearly driving record check',
  'The driver''s record is checked with the Department each year and is acceptable under the Department''s minimum standards. It is not acceptable if the driver was convicted of one of four intoxication offenses within the ten years before the check.',
  'The Penal Code sections named were not read.', 72),
 ('driver.certificate', 'tc-521.022', 'Drivers', '521.022(e)', 'School bus safety education',
  'A driver is certified in school bus safety education or enrolled in the course. The card is valid for three years.', null, 73),
 ('driver.criminal_history', 'tc-521.022', 'Drivers', '521.022(f)', 'Criminal history before hiring',
  'The employer obtains a criminal history record check before employing a driver. A felony, or a misdemeanor involving moral turpitude, bars employment unless the board or its designee approves it.',
  'Educ. Code ch. 22 was not read. Human Resource keeps the check; Transportation sees only whether a driver is cleared to drive.', 74),
 -- Transp. Code 545
 ('road.rail', 'tc-545', 'On the road', '545.2535', 'Railroad crossings',
  'Before crossing a railroad track a school bus driver stops no closer than 15 feet and no farther than 50 feet from it, listens and looks both ways, and goes on only when it is safe. The section excepts tracks marked out of service and exempt crossings.', null, 80),
 ('road.door_capacity', 'tc-545', 'On the road', '545.426', 'Door, capacity and seats',
  'A school bus is not driven with its door open or with more passengers than the manufacturer designed it for. The driver does not let a passenger stand, or sit on the floor or anywhere that is not a seat.', null, 81),
 -- 37 TAC ch. 14
 ('driver.qualifications', 'tac-37-14', 'Drivers', '14.11', 'To be and stay a school bus driver',
  'A person is at least 18; holds a valid licence of the right class, with the endorsement a commercial licence needs, for the bus''s weight and seats; meets the medical qualifications; keeps an acceptable driving record; keeps an acceptable criminal history record; and holds a valid Texas School Bus Driver Safety Training Certificate or an enrollment certificate.', null, 90),
 ('driver.medical_card', 'tac-37-14', 'Drivers', '14.12', 'The medical examiner''s certificate',
  'A driver has a physical examination each year under the federal standard and carries the original or a photographic copy of a valid medical examiner''s certificate.',
  'The federal standard (49 CFR 391.41 and 391.43) was not read.', 91),
 ('driver.record_review', 'tac-37-14', 'Drivers', '14.14(b) and (c)', 'Driving record: before hiring and every twelve months',
  'Before hiring, the applicant discloses violations in the last three years, serious traffic violations in the last ten and any suspension, and the employer asks the Department and other states for the complete driving record of the last seven years, keeping a note of its efforts where none is found. At least once every twelve months the employer asks for and reviews each driver''s record.', null, 92),
 ('driver.points', 'tac-37-14', 'Drivers', '14.14(d)', 'Penalty points',
  'A driver with ten or more penalty points is ineligible to drive a school bus. Points are assigned from five tables by kind of violation or crash and count for three or ten years.',
  'The five point tables are a picture on the rules site and were not read. The stack records the number a person enters from the Department''s evaluation; it does not compute points.', 93),
 ('driver.notify', 'tac-37-14', 'Drivers', '14.14(g)', 'A suspended licence',
  'A driver is disqualified while the licence is suspended or revoked, and tells the employer by the end of the next business day.', null, 94),
 ('driver.disqualified', 'tac-37-14', 'Drivers', '14.14(h)', 'Ten-year disqualification',
  'A driver is disqualified for ten years after a conviction for one of four intoxication offenses, or after a licence suspension from an alcohol or drug enforcement contact.',
  'The Penal Code sections and Transp. Code 524.001 named by the rule were not read.', 95),
 ('driver.certificate_term', 'tac-37-14', 'Drivers', '14.35', 'The safety training certificate',
  'The certificate is valid for three years. A driver whose certificate has expired may not drive a school bus until recertified or holding an enrollment certificate. Recertifying within the 180 days before it expires renews it for three years from the expiration date. Within twelve months after it expires the recertification course is enough; after that the driver takes the first course again.',
  'Section 14.36 on the enrollment certificate was not read.', 96),
 -- TEA handbook (guidance, read through a summary)
 ('guide.special_rider', 'tea-handbook-2023', 'Who rides and funding', 'Handbook, section 2.2', 'Special-program riders',
  'The agency counts as a special-program rider a student with a disability who requires specialized transportation, documented by the admission, review and dismissal committee in the student''s program or in a Section 504 plan. Other riders are regular-program riders.',
  'Guidance, read through a summary. The student''s plan is the record; confirm against the handbook for the year in hand.', 100),
 ('guide.distance', 'tea-handbook-2023', 'Who rides and funding', 'Handbook, section 6.1', 'Measuring the two miles',
  'The agency asks that distance be measured reasonably accurately and consistently, by the shortest route on publicly maintained roads between a landmark at the campus and one at the residence. A district may set a stricter standard for who rides.',
  'Guidance, read through a summary. An estimate is never enough to decide: a person confirms how the distance was measured.', 101),
 ('guide.hazard_effective', 'tea-handbook-2023', 'Who rides and funding', 'Handbook, section 6.2', 'When a hazardous area counts',
  'The agency treats riders in a hazardous area as eligible from the date the board adopts the local policy.',
  'Guidance, read through a summary. Confirm against the handbook for the year in hand.', 102),
 ('guide.rider_counts', 'tea-handbook-2023', 'Reports and records', 'Handbook, sections 6.5 and 6.6', 'Average daily ridership',
  'Average daily ridership for a route is the sum of two official rider counts, taken in two different months, divided by two. A student is counted in no more than one route.',
  'Guidance, read through a summary. Confirm how counts are taken for the year in hand.', 103),
 ('guide.route_services_report', 'tea-handbook-2023', 'Reports and records', 'Handbook, section 4.2', 'Route Services Report',
  'The Route Services Report (riders, miles, route days and bus pass data) is due August 1.',
  'Guidance, read through a summary. A deadline is a dated value a person confirms. The stack prepares a worksheet; a person files in the State''s system.', 104),
 ('guide.operations_report', 'tea-handbook-2023', 'Reports and records', 'Handbook, section 4.3', 'Operations Report',
  'The Operations Report (cost and miles for all student transportation, and vehicle information) is due December 1. Miles fall into four groups: route-related, extracurricular and cocurricular, non-school organizations, and other, each rounded to the nearest whole mile.',
  'Guidance, read through a summary. A deadline is a dated value a person confirms. The stack prepares a worksheet; a person files in the State''s system.', 105),
 ('guide.records', 'tea-handbook-2023', 'Reports and records', 'Handbook, section 5', 'Records to keep',
  'For each route the district keeps a turn-by-turn description, and for each eligible route a roster of eligible riders. Odometer readings are kept for the beginning and end of the year.',
  'Guidance, read through a summary. The handbook names the local retention schedule for how long; that was not checked here.', 106),
 ('guide.rates', 'tea-handbook-2023', 'Who rides and funding', 'Handbook, section 10', 'Rates',
  'The handbook prints the rates in force when it was written. They are not stored.',
  'Rates come from the appropriations act and change. A person enters the rate and the year it applies to.', 107),
 -- map providers' terms
 ('terms.census', 'census-geocoder', 'Maps and addresses', 'Geocoding Services API', 'Census Geocoder',
  'A batch file may hold up to 10,000 addresses. Only addresses in the United States, Puerto Rico and the island areas are matched.',
  'Read through a summary. No terms of use or rate limit were found on the page. Sending student addresses outside the district is the owner''s decision T2 and a district''s recorded choice.', 120),
 ('terms.nominatim', 'nominatim-policy', 'Maps and addresses', 'Nominatim Usage Policy', 'Nominatim public service',
  'At most one request a second; bulk geocoding is discouraged and recurring scripts are held to a few requests a minute; results are cached; the application identifies itself and shows attribution; systematic queries are forbidden. Heavier use is to run one''s own copy.',
  'Read through a summary. The public service is not used for a district''s students; a district that wants it runs its own.', 121),
 ('terms.google_keep', 'google-maps-terms', 'Maps and addresses', 'Service Specific Terms, B.6.3', 'Keeping Google''s coordinates',
  'Coordinates from Google''s Geocoding API may be cached for up to 30 consecutive calendar days and are then deleted, with a narrow exception tied to one end user.',
  'Read through a summary of the Spanish edition. Read the English terms in force before a Google adapter is built (owner decision T5).', 122),
 ('terms.google_map', 'google-maps-terms', 'Maps and addresses', 'Service Specific Terms, B.6.2, B.18.2 and B.19.2', 'Google results and other maps',
  'Content from Google''s Geocoding, Routes and Route Optimization services may not be used together with a map that is not Google''s.',
  'Read through a summary of the Spanish edition. Read the English terms in force before a Google adapter is built (owner decision T5).', 123);

select _hand_functions_to_app();
