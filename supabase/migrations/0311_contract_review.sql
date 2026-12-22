-- 0311: a contract is reviewed before anyone signs it (2026-12-22).
--
-- Thomas: "Contracts should be processed against all legal and local requirements and procurement laws. And reviewed for
-- completeness and accuracy before being sent in for signature."
--
-- How it works
--   1. Anyone on staff sends in the contract, from a scan, a PDF or a Word file (0310), and says what it is: the vendor,
--      the amount, the dates, how the vendor was chosen, whether federal money pays for it.
--   2. K12 Stack checks it six ways: is it complete, does it match what was entered and what the district already has,
--      do the purchasing rules allow it, does it carry what Texas law asks (contract_rules, each read at its official
--      source, with the citation, the link and the day it was read), what federal money adds, and what the district's own
--      rules ask (contract_local_rules).
--   3. Every check ends one of seven ways: found, none found (nothing of the kind to worry about), missing, a problem, a person decides, does not apply (and why), or not
--      confirmed. A rule whose standing was not confirmed at its source, or a district rule nobody has confirmed against
--      the adopted policy, is shown as not confirmed. It is never shown as passed.
--   4. Purchasing answers what is open, one line at a time, with its reason. Questions of law go to counsel: Purchasing
--      can record that counsel answered, and cannot answer for them. The person who sent a contract in never clears it.
--   5. Only the exact file that was cleared can be sent for signature (signature_send asks, by the file's SHA-256).
--
-- What this is not: legal advice, or a finding that a contract is lawful. It looks for words and compares facts. It
-- supports the district's counsel and Purchasing and does not replace either, and the screens say so.
--
-- The words of a contract are data. They are matched against patterns kept here. No AI reads them and nothing leaves the
-- district. Tax ids, card numbers and bank account numbers are covered before the words are stored.

-- ---------------------------------------------------------------- who may do what
insert into authority_rules (action, role_min, note, org_id)
select x.a, x.r, x.n, o.id from organizations o, (values
  ('procurement.contract.review', 'Specialist', 'Purchasing: review a contract and clear it for signature. Never one they sent in'),
  ('procurement.contract.rules',  'Manager',    'Purchasing: keep the district''s own contract rules, and confirm one another person entered against the adopted policy')) x(a, r, n)
 where not exists (select 1 from authority_rules r where r.org_id = o.id and r.action = x.a);

insert into settings (org_id, key, value, basis, category, label, description, value_type, owner)
select o.id, 'contract_review_required', 'true'::jsonb,
  'A district choice. No law read asks for this step. It keeps a contract from being signed before Purchasing has looked at it.',
  'Finance', 'Contracts are reviewed before signature',
  'When on, a vendor or construction contract goes out for signature only if Contract review cleared that exact file. When off, the review is still there to use.', 'boolean', 'cfo'
  from organizations o on conflict do nothing;

insert into notification_topics (topic, module, label, required, default_channels, subject, body, link) values
  ('procurement.contract_review', 'procurement', 'A contract was sent in for review', false, '{inapp}', 'A contract to review',
   '{sender} sent in {title}, {vendor}. {open} to decide.', '#/business_office/contract-review'),
  ('procurement.contract_review_answer', 'procurement', 'An answer on a contract you sent in', false, '{inapp}', 'Your contract: {status}',
   '{title}, {vendor}: {status}.', '#/business_office/contract-review')
on conflict (topic) do nothing;
insert into notification_templates (org_id, topic, subject, body)
select o.id, t.topic, t.subject, t.body from organizations o, notification_topics t
 where t.topic in ('procurement.contract_review', 'procurement.contract_review_answer') on conflict do nothing;

-- ---------------------------------------------------------------- the rules, read at their official source
-- Universal: the statute is the same for every Texas district. Outside the wall, read-only, written only by migrations.
create table contract_rules (
  id        text primary key,
  sort      int  not null unique,
  area      text not null check (area in ('Texas law', 'Federal money', 'Good practice')),
  name      text not null,
  kind      text not null check (kind in ('words', 'avoid', 'person', 'paper')),
            -- words: the contract says it. avoid: the contract should not say it. person: someone finds out and decides.
            -- paper: a document that goes with the contract.
  applies   jsonb not null default '{}',
            -- types, not_types, min (at or over), over, strict (10 or more employees), company, private, federal,
            -- students, multi_year, board, mentions (a pattern the contract must contain)
  look_for  text[] not null default '{}',   -- words: every one is found. avoid: any one is found. person, paper: shown when found
  says      text not null,                  -- what the rule asks, in plain words
  fix       text not null,                  -- the next step when it is missing or a problem
  paper     text,                           -- the vendor_compliance kind that answers it
  counsel   boolean not null default false, -- a question of law: Purchasing does not answer it alone
  cite      text not null,
  source    text,                           -- the official page
  read_on   date,
  standing  text not null default 'Confirmed' check (standing in ('Confirmed', 'Not confirmed')),
  note      text,
  check (standing = 'Not confirmed' or area = 'Good practice' or (source ~ '^https://(statutes\.capitol\.texas\.gov|www\.ecfr\.gov)/' and read_on is not null))
);
alter table contract_rules enable row level security;
create policy contract_rules_read on contract_rules for select to authenticated using (true);
grant select on contract_rules to authenticated, k12_app;

insert into contract_rules (id, sort, area, name, kind, applies, look_for, says, fix, paper, counsel, cite, source, read_on, standing, note) values
('TX-ISRAEL', 100, 'Texas law', 'No boycott of Israel', 'words', '{"min": 100000, "strict": true, "not_types": ["Interlocal agreement"]}',
  array['not (currently )?boycott israel', 'will not boycott israel[^.]{0,80}term'],
  'A contract of $100,000 or more with a company of 10 or more full-time employees has a written statement that the company does not boycott Israel and will not during the contract.',
  'Add: "The company does not boycott Israel and will not boycott Israel during the term of the contract."', null, false,
  'Tex. Gov''t Code § 2271.002', 'https://statutes.capitol.texas.gov/Docs/GV/htm/GV.2271.htm', '2026-12-22', 'Confirmed', null),
('TX-FIREARM', 110, 'Texas law', 'No discrimination against firearm entities', 'words', '{"min": 100000, "strict": true, "not_types": ["Interlocal agreement"]}',
  array['not have a practice, policy, guidance, or directive that discriminates against a firearm', 'will not discriminate during the term'],
  'A contract of $100,000 or more with a company of 10 or more full-time employees has a written statement about firearm entities and firearm trade associations.',
  'Add: "The company does not have a practice, policy, guidance, or directive that discriminates against a firearm entity or firearm trade association, and will not discriminate during the term of the contract against a firearm entity or firearm trade association."', null, false,
  'Tex. Gov''t Code § 2274.002', 'https://statutes.capitol.texas.gov/Docs/GV/htm/GV.2274.htm', '2026-12-22', 'Confirmed',
  'The law has exceptions for a sole-source contract and for one where no bid came with the statement.'),
('TX-ENERGY', 120, 'Texas law', 'No boycott of energy companies', 'words', '{"min": 100000, "strict": true, "not_types": ["Interlocal agreement"]}',
  array['not (currently )?boycott energy compan', 'will not boycott energy compan[^.]{0,80}term'],
  'A contract of $100,000 or more with a company of 10 or more full-time employees has a written statement that the company does not boycott energy companies and will not during the contract.',
  'Add: "The company does not boycott energy companies and will not boycott energy companies during the term of the contract."', null, false,
  'Tex. Gov''t Code § 2276.002', 'https://statutes.capitol.texas.gov/Docs/GV/htm/GV.2276.htm', '2026-12-22', 'Confirmed', null),
('TX-1295', 130, 'Texas law', 'Certificate of interested parties (Form 1295)', 'paper', '{"private": true, "board_or": 1000000, "not_types": ["Interlocal agreement"]}', '{}',
  'When the board must vote before the contract is signed, or it is worth $1 million or more, the vendor gives a certificate of interested parties with the signed contract.',
  'Ask the vendor for the certificate for this contract, and keep it with the signed copy.', 'interested_parties', false,
  'Tex. Gov''t Code § 2252.908', 'https://statutes.capitol.texas.gov/Docs/GV/htm/GV.2252.htm', '2026-12-22', 'Confirmed',
  'It also applies to services that would need a person to register as a lobbyist. A publicly traded company does not file one.'),
('TX-PIA', 140, 'Texas law', 'Contracting information, contracts of $1 million or more', 'words', '{"min": 1000000}',
  array['requirements of subchapter j, chapter 552', 'preserve all contracting information', 'promptly provide'],
  'A contract of $1 million or more carries the public information sentence, and has the vendor keep contracting information, give it on request, and give or keep it when the contract ends.',
  'Add: "The requirements of Subchapter J, Chapter 552, Government Code, may apply to this contract and the contractor or vendor agrees that the contract can be terminated if the contractor or vendor knowingly or intentionally fails to comply with a requirement of that subchapter." Then add the three duties in § 552.372(a).', null, false,
  'Tex. Gov''t Code § 552.372', 'https://statutes.capitol.texas.gov/Docs/GV/htm/GV.552.htm', '2026-12-22', 'Confirmed',
  'The law also reaches a contract that results in $1 million or more being spent in one fiscal year.'),
('TX-FELONY', 150, 'Texas law', 'Notice of a felony conviction', 'paper', '{"private": true, "not_types": ["Interlocal agreement"]}', array['felony'],
  'The vendor gives the district notice if an owner or operator has been convicted of a felony.',
  'Ask the vendor for the notice, or its statement that there is nothing to report.', null, false,
  'Tex. Educ. Code § 44.034', 'https://statutes.capitol.texas.gov/Docs/ED/htm/ED.44.htm', '2026-12-22', 'Confirmed', 'A publicly held corporation does not give one.'),
('TX-CIQ', 160, 'Texas law', 'Conflict of interest questionnaire', 'paper', '{}', '{}',
  'A vendor with one of the relationships the law lists (a family tie, a business tie or gifts) files a conflict of interest questionnaire. A vendor with none files nothing.',
  'Ask the vendor whether any of the listed relationships exist. If one does, get the questionnaire.', 'conflict_disclosure', false,
  'Tex. Local Gov''t Code § 176.006', 'https://statutes.capitol.texas.gov/Docs/LG/htm/LG.176.htm', '2026-12-22', 'Confirmed', 'A missing form does not by itself undo the contract.'),
('TX-TRUSTEE', 170, 'Texas law', 'Ties to a trustee or an administrator', 'person', '{}', '{}',
  'A vendor may not bid on or receive a contract when a trustee has the kind of interest, family tie or gift the law lists. An administrator may not be paid by a business that does business with the district.',
  'Ask the vendor and check the disclosures on file with the board office.', null, false,
  'Tex. Educ. Code §§ 11.067, 11.006', 'https://statutes.capitol.texas.gov/Docs/ED/htm/ED.11.htm', '2026-12-22', 'Confirmed', null),
('TX-SANCTIONS', 180, 'Texas law', 'State lists: Iran, Sudan and terrorist organizations', 'person', '{"company": true}', '{}',
  'The district may not contract with a company on the state comptroller''s lists for Iran, Sudan or foreign terrorist organizations.',
  'Look the vendor up on the comptroller''s lists and note the day.', null, false,
  'Tex. Gov''t Code § 2252.152', 'https://statutes.capitol.texas.gov/Docs/GV/htm/GV.2252.htm', '2026-12-22', 'Confirmed',
  'The section still points at older chapter numbers. How they carry over is a question for counsel.'),
('TX-INFRA', 190, 'Texas law', 'Access to critical infrastructure', 'person', '{"company": true, "types": ["Technology", "Services", "Construction or repair"]}', array['remote access', 'network', 'cybersecurity', 'electric grid'],
  'A company owned or controlled from a country the law names may not be given access to or control of communication, cybersecurity, electric, hazardous waste or water systems.',
  'If this vendor gets that kind of access, ask who owns it.', null, false,
  'Tex. Gov''t Code § 2275.0102', 'https://statutes.capitol.texas.gov/Docs/GV/htm/GV.2275.htm', '2026-12-22', 'Confirmed', null),
('TX-STUDENTS', 200, 'Texas law', 'Criminal history of people who work around students', 'words', '{"students": true, "types": ["Services", "Professional services", "Construction or repair", "Technology", "Other"]}',
  array['criminal history|fingerprint|background (check|review)'],
  'People with continuing duties and direct contact with students have a national criminal history review before they start, and the district makes sure it was done.',
  'Add who runs the review. A "qualified school contractor" checks its own people and certifies it; for any other vendor, the district runs it.', null, false,
  'Tex. Educ. Code §§ 22.0834, 22A.157', 'https://statutes.capitol.texas.gov/Docs/ED/htm/ED.22.htm', '2026-12-22', 'Confirmed',
  'The law sets the duty, not the contract''s wording. A clause is how a district shows it.'),
('TX-REGISTRY', 210, 'Texas law', 'Do-not-hire registry', 'person', '{"students": true, "types": ["Services", "Professional services", "Construction or repair", "Technology", "Other"]}', '{}',
  'The district may not accept services from a person on the state''s registry of people not eligible to be hired.',
  'Check the names of the people who will be on campus against the registry.', null, false,
  'Tex. Educ. Code § 22A.151', 'https://statutes.capitol.texas.gov/Docs/ED/htm/ED.22A.htm', '2026-12-22', 'Confirmed', null),
('TX-DEI', 220, 'Texas law', 'The district''s policy on diversity, equity and inclusion duties', 'person', '{"types": ["Services", "Professional services", "Construction or repair", "Technology", "Other"]}', array['diversity, equity'],
  'The district prohibits contractors from the duties the law lists, done for the district, and gives each contractor a paper and an electronic copy of its policy.',
  'Send the vendor the policy with the contract, and note that you did.', null, false,
  'Tex. Educ. Code § 11.005', 'https://statutes.capitol.texas.gov/Docs/ED/htm/ED.11.htm', '2026-12-22', 'Confirmed',
  'The law does not ask for a clause. Whether a court has limited it was not checked.'),
('TX-PROMPTPAY', 230, 'Texas law', 'Prompt payment', 'avoid', '{}',
  array['waives?[^.]{0,60}(interest|prompt payment|chapter 2251)', 'net\s*(45|60|75|90)\M', '\m(45|60|75|90|forty-five|sixty|seventy-five|ninety)\M\)? (calendar |business )?days[^.]{0,40}(invoice|receipt)', 'net\s+(forty-five|sixty|seventy-five|ninety)', '(1\.5|1 1/2|one and one-half|2|two|18)\s*(%|percent)[^.]{0,30}(per )?(month|annum|year|late|interest)'],
  'State law sets when a payment is late (the 31st day, or the 46th when the board meets once a month or less) and the interest. The vendor cannot waive it.',
  'Change the payment clause to follow the prompt payment law.', null, false,
  'Tex. Gov''t Code §§ 2251.021, 2251.025, 2251.004', 'https://statutes.capitol.texas.gov/Docs/GV/htm/GV.2251.htm', '2026-12-22', 'Confirmed', 'Whether a contract may set a higher rate than the law''s is a question for counsel.'),
('TX-BONDPAY', 240, 'Texas law', 'Payment bond', 'words', '{"types": ["Construction or repair"], "over": 25000}', array['(?<!\m(no|without)\M (?!later)[^.]{0,40})payment bond(?![^.]{0,60}(not (be )?(required|needed)|waived))'],
  'A public works contract over $25,000 has a payment bond.', 'Add the payment bond and get it before work starts.', null, false,
  'Tex. Gov''t Code § 2253.021', 'https://statutes.capitol.texas.gov/Docs/GV/htm/GV.2253.htm', '2026-12-22', 'Confirmed', null),
('TX-BONDPERF', 250, 'Texas law', 'Performance bond', 'words', '{"types": ["Construction or repair"], "over": 100000}', array['(?<!\m(no|without)\M (?!later)[^.]{0,40})performance bond(?![^.]{0,60}(not (be )?(required|needed)|waived))'],
  'A public works contract over $100,000 has a performance bond.', 'Add the performance bond and get it before work starts.', null, false,
  'Tex. Gov''t Code § 2253.021', 'https://statutes.capitol.texas.gov/Docs/GV/htm/GV.2253.htm', '2026-12-22', 'Confirmed', null),
('TX-WAGES', 260, 'Texas law', 'Prevailing wage rates', 'words', '{"types": ["Construction or repair"]}', array['prevailing (rate|wage)|wage (rates?|determination|scale)', '\$\s?60|sixty dollars'],
  'A public works contract states the wage rates in dollars and cents, and the $60 penalty for each worker for each day paid less.',
  'Attach the wage rates and add the $60 penalty.', null, false,
  'Tex. Gov''t Code §§ 2258.022, 2258.023', 'https://statutes.capitol.texas.gov/Docs/GV/htm/GV.2258.htm', '2026-12-22', 'Confirmed', 'Maintenance work is outside the wage law. Repair work is inside it.'),
('TX-COMP', 270, 'Texas law', 'Workers'' compensation', 'words', '{"types": ["Construction or repair"]}', array['workers.{0,2} compensation'],
  'On a building or construction contract the contractor certifies in writing that it covers every employee on the project with workers'' compensation, and gets the same from each subcontractor.',
  'Add the certification.', null, false,
  'Tex. Labor Code § 406.096', 'https://statutes.capitol.texas.gov/Docs/LA/htm/LA.406.htm', '2026-12-22', 'Confirmed', null),
('TX-RETAINAGE', 280, 'Texas law', 'Retainage', 'words', '{"types": ["Construction or repair"], "min": 400000}', array['(?<!\mno\M[^.]{0,20})retainage(?![^.]{0,60}(not (be )?(withheld|held|required)|waived))'],
  'A public works contract of $400,000 or more says how retainage works. It is at most 10 percent, or 5 percent when the contract is $5 million or more.',
  'Add the retainage terms and check the rate.', null, false,
  'Tex. Gov''t Code § 2252.032', 'https://statutes.capitol.texas.gov/Docs/GV/htm/GV.2252.htm', '2026-12-22', 'Confirmed', null),
('TX-PROFESSIONAL', 290, 'Texas law', 'Professional services are chosen on qualifications', 'person', '{"types": ["Professional services"]}', '{}',
  'Accountants, architects, landscape architects, surveyors, doctors, optometrists, engineers, appraisers and nurses are chosen on competence and at a fair price, not by bids.',
  'Note how the firm was chosen.', null, false,
  'Tex. Gov''t Code § 2254.003', 'https://statutes.capitol.texas.gov/Docs/GV/htm/GV.2254.htm', '2026-12-22', 'Confirmed', 'Lawyers are not on this list. Their fees are professional services under Educ. Code § 44.031(f).'),
('TX-DESIGNCARE', 300, 'Texas law', 'Standard of care for architects and engineers', 'words', '{"types": ["Professional services"], "mentions": "architect|engineer|survey(or|ing)"}', array['(skill and care|standard of care)'],
  'A contract for architects, engineers or land surveyors requires the professional skill and care ordinarily provided by competent professionals in the same or similar locality.',
  'Add the standard of care.', null, false,
  'Tex. Local Gov''t Code § 271.904', 'https://statutes.capitol.texas.gov/Docs/LG/htm/LG.271.htm', '2026-12-22', 'Confirmed', null),
('TX-DESIGNINDEM', 310, 'Texas law', 'Indemnity by architects and engineers', 'avoid', '{"types": ["Professional services"], "mentions": "architect|engineer|survey(or|ing)"}', array['(architect|engineer|consultant|surveyor|professional)[^.]{0,120}(duty to defend|shall defend|defend, indemnify)'],
  'A clause that makes an architect, engineer or surveyor defend the district, or cover more than its own fault, is void.',
  'Ask counsel to reword it.', null, true,
  'Tex. Local Gov''t Code § 271.904', 'https://statutes.capitol.texas.gov/Docs/LG/htm/LG.271.htm', '2026-12-22', 'Confirmed', null),
('TX-CONTINGENT', 320, 'Texas law', 'Contingent fee for a lawyer', 'avoid', '{"types": ["Professional services", "Services", "Other"], "mentions": "attorney|law firm|legal services"}', array['contingen(t|cy) fee|percentage of (the |any )?(recovery|amount recovered)'],
  'A contingent fee contract for legal services has its own rules on contents, notice and approval.',
  'Stop here and give it to counsel.', null, true,
  'Tex. Gov''t Code ch. 2254, subch. C', 'https://statutes.capitol.texas.gov/Docs/GV/htm/GV.2254.htm', '2026-12-22', 'Confirmed', 'Those rules were not read in full.'),
('TX-INTERLOCAL', 330, 'Texas law', 'Interlocal agreement terms', 'words', '{"types": ["Interlocal agreement"]}', array['purpose', 'current revenues?'],
  'An interlocal agreement states its purpose, terms, rights and duties, and says each party pays from current revenues available to it. The governing body of each party authorizes it.',
  'Add what is missing, and put it on the board''s agenda.', null, false,
  'Tex. Gov''t Code § 791.011', 'https://statutes.capitol.texas.gov/Docs/GV/htm/GV.791.htm', '2026-12-22', 'Confirmed', null),
('TX-OTHERSTATE', 340, 'Texas law', 'Another state''s law or courts', 'avoid', '{}',
  array['laws of (the )?(state|commonwealth) of (?!texas)[a-z]+', '(governed by|laws? of|jurisdiction|courts?|venue|arbitration)[^.]{0,80}\m(alabama|alaska|arizona|arkansas|california|colorado|connecticut|delaware|florida|georgia|hawaii|idaho|illinois|indiana|iowa|kansas|kentucky|louisiana|maine|maryland|massachusetts|michigan|minnesota|mississippi|missouri|montana|nebraska|nevada|new hampshire|new jersey|new mexico|new york|north carolina|north dakota|ohio|oklahoma|oregon|pennsylvania|rhode island|south carolina|south dakota|tennessee|utah|vermont|virginia|washington|west virginia|wisconsin|wyoming)\M(?! county)'],
  'A construction contract on Texas property that uses another state''s law or courts is void on that point. On any other contract it puts a dispute in front of a court far from the district.',
  'Change it to Texas law, with venue in the district''s county.', null, true,
  'Tex. Bus. & Com. Code § 272.001', 'https://statutes.capitol.texas.gov/Docs/BC/htm/BC.272.htm', '2026-12-22', 'Confirmed', null),
('TX-DEADLINES', 350, 'Texas law', 'Short deadlines to sue or give notice', 'avoid', '{}',
  array['(claim|action|suit|proceeding)[^.]{0,120}within (one|1|six|6|twelve|12|eighteen|18)[^.]{0,8} (year|month)', 'within (one|1|six|6|twelve|12|eighteen|18)[^.]{0,8} (year|month)s?[^.]{0,80}(claim|action|suit|cause)', 'notice of (any |a )?claim[^.]{0,80}within (ten|10|thirty|30|sixty|60)[^.]{0,8} days'],
  'A clause that gives less than two years to sue is void, and so is one that asks for notice of a claim in less than 90 days.',
  'Ask counsel to take it out or lengthen it.', null, true,
  'Tex. Civ. Prac. & Rem. Code §§ 16.070, 16.071', 'https://statutes.capitol.texas.gov/Docs/CP/htm/CP.16.htm', '2026-12-22', 'Confirmed', 'How this meets the Local Government Code''s own claim procedures (§ 271.154) is for counsel.'),
('TX-INDEMNITY', 360, 'Texas law', 'The district promising to cover the vendor', 'avoid', '{}',
  array['(district|customer|client|owner|school|you|licensee|subscriber|buyer|purchaser|lessee|renter|tenant)[^.]{0,60}(shall|will|agrees? to|must)[^.]{0,40}(indemnify|hold harmless|defend)'],
  'The constitution limits a district''s power to lend its credit or give public money. A promise to indemnify a vendor raises that question.',
  'Ask counsel to strike it.', null, true,
  'Tex. Const. art. III, § 52(a)', 'https://statutes.capitol.texas.gov/Docs/CN/htm/CN.3.htm', '2026-12-22', 'Confirmed', 'The section does not name school districts. What it means for this clause is counsel''s answer.'),
('TX-IMMUNITY', 370, 'Texas law', 'Immunity and damages', 'avoid', '{}',
  array['(?<!\m(not|nothing|no)\M[^.]{0,80})waives?[^.]{0,40}(sovereign|governmental) immunity', '(district|customer|client|owner)[^.]{0,80}liable for[^.]{0,60}(consequential|exemplary|punitive)'],
  'The law already sets how far a district''s immunity is waived on a contract, and leaves out most consequential and exemplary damages. A clause that goes further gives that up.',
  'Ask counsel to strike it.', null, true,
  'Tex. Local Gov''t Code §§ 271.151 to 271.154', 'https://statutes.capitol.texas.gov/Docs/LG/htm/LG.271.htm', '2026-12-22', 'Confirmed', null),
('TX-REVENUE', 380, 'Texas law', 'Paying from this year''s money', 'words', '{"multi_year": true, "types": ["Goods", "Lease or rental", "Technology"]}', array['non-?appropriation|current revenues?|terminate[^.]{0,120}(end|expiration) of (each|the|any) (budget|fiscal)'],
  'A contract for property that runs past this budget year is a commitment of current revenue only if the board can end it at the end of each budget year, or it depends on the board''s best efforts to fund it.',
  'Add that the district may end it at the end of a budget year without penalty.', null, false,
  'Tex. Local Gov''t Code § 271.903', 'https://statutes.capitol.texas.gov/Docs/LG/htm/LG.271.htm', '2026-12-22', 'Confirmed', 'This is a protection the district can use, not a clause the law demands.'),
('TX-LABOR', 390, 'Texas law', 'Work not limited by membership', 'avoid', '{"types": ["Construction or repair", "Services"]}', array['(member(ship)?|affiliat\w+)[^.]{0,40}(union|labor organization|trade association|trade organization)'],
  'A district may not refuse work to a person because of membership, or no membership, in an organization.',
  'Take the condition out.', null, false,
  'Tex. Educ. Code § 44.043', 'https://statutes.capitol.texas.gov/Docs/ED/htm/ED.44.htm', '2026-12-22', 'Confirmed', null),
('TX-STUDENTDATA', 400, 'Texas law', 'Student information held by a vendor', 'person', '{"types": ["Technology"]}', array['student (data|information|records)', 'targeted advertising'],
  'A company that runs a website, app or service for schools has duties about student information: no targeted ads, no selling it, reasonable security, and deleting it when the district asks.',
  'If this vendor will hold student information, make sure the contract says who owns it, how it is protected and when it is deleted.', null, false,
  'Tex. Educ. Code §§ 32.151 to 32.157', 'https://statutes.capitol.texas.gov/Docs/ED/htm/ED.32.htm', '2026-12-22', 'Confirmed', 'The law binds the company whether or not the contract repeats it.'),
('US-REMEDIES', 500, 'Federal money', 'Remedies for a breach', 'person', '{"federal": true}', array['remed(y|ies)', 'breach'],
  'A contract over the federal simplified acquisition threshold says what happens if the vendor breaks it.',
  'Check the threshold with your grant office. If the contract is over it, make sure the remedies are written in.', null, false,
  '2 CFR part 200, appendix II(A)', 'https://www.ecfr.gov/current/title-2/subtitle-A/chapter-II/part-200/appendix-Appendix%20II%20to%20Part%20200', '2026-12-22', 'Confirmed', 'The dollar threshold is set in the federal acquisition rules, which were not read.'),
('US-TERMINATE', 510, 'Federal money', 'Ending the contract for cause and for convenience', 'words', '{"federal": true, "over": 10000}', array['terminat[^.]{0,120}cause|terminat[^.]{0,120}(breach|default)', 'terminat[^.]{0,120}convenience|convenience[^.]{0,120}terminat'],
  'A contract over $10,000 paid with federal money lets the district end it for cause and for convenience, and says how and how it is settled.',
  'Add both, with how each is done.', null, false,
  '2 CFR part 200, appendix II(B)', 'https://www.ecfr.gov/current/title-2/subtitle-A/chapter-II/part-200/appendix-Appendix%20II%20to%20Part%20200', '2026-12-22', 'Confirmed', null),
('US-EEO', 520, 'Federal money', 'Equal opportunity clause for construction', 'person', '{"federal": true, "types": ["Construction or repair"]}', array['equal (employment )?opportunity'],
  'The appendix still asks federally assisted construction contracts for an equal opportunity clause under Executive Order 11246.',
  'Ask the grant agency or counsel whether it still applies.', null, true,
  '2 CFR part 200, appendix II(C)', 'https://www.ecfr.gov/current/title-2/subtitle-A/chapter-II/part-200/appendix-Appendix%20II%20to%20Part%20200', '2026-12-22', 'Not confirmed', 'Whether the order and its rules are still in force was not confirmed.'),
('US-DAVISBACON', 530, 'Federal money', 'Davis-Bacon wages', 'person', '{"federal": true, "types": ["Construction or repair"], "over": 2000}', array['davis-bacon', 'copeland'],
  'When the grant''s own law asks for it, a construction contract over $2,000 carries Davis-Bacon wages and the Copeland anti-kickback clause.',
  'Check the grant''s terms. If they ask for it, add both clauses and the wage determination.', null, false,
  '2 CFR part 200, appendix II(D)', 'https://www.ecfr.gov/current/title-2/subtitle-A/chapter-II/part-200/appendix-Appendix%20II%20to%20Part%20200', '2026-12-22', 'Confirmed', null),
('US-HOURS', 540, 'Federal money', 'Work hours and safety standards', 'words', '{"federal": true, "types": ["Construction or repair"], "over": 100000}', array['work hours|40 u\.?s\.?c\.?\s*(§+\s*)?3702'],
  'A contract over $100,000 that uses mechanics or laborers carries the federal work hours and safety standards.',
  'Add compliance with 40 U.S.C. 3702 and 3704.', null, false,
  '2 CFR part 200, appendix II(E)', 'https://www.ecfr.gov/current/title-2/subtitle-A/chapter-II/part-200/appendix-Appendix%20II%20to%20Part%20200', '2026-12-22', 'Confirmed', null),
('US-CLEANAIR', 550, 'Federal money', 'Clean Air Act and water pollution control', 'words', '{"federal": true, "over": 150000}', array['clean air act', 'water pollution control act|clean water act'],
  'A contract over $150,000 has the vendor agree to follow the Clean Air Act and the Federal Water Pollution Control Act.',
  'Add the clause.', null, false,
  '2 CFR part 200, appendix II(G)', 'https://www.ecfr.gov/current/title-2/subtitle-A/chapter-II/part-200/appendix-Appendix%20II%20to%20Part%20200', '2026-12-22', 'Confirmed', null),
('US-DEBAR', 560, 'Federal money', 'Not debarred or suspended', 'person', '{"federal": true}', array['debar', 'suspended'],
  'An award may not go to a vendor on the federal exclusions list in SAM.',
  'Look the vendor up in SAM and note the day.', null, false,
  '2 CFR §§ 200.214, appendix II(H)', 'https://www.ecfr.gov/current/title-2/subtitle-A/chapter-II/part-200/appendix-Appendix%20II%20to%20Part%20200', '2026-12-22', 'Confirmed', null),
('US-LOBBY', 570, 'Federal money', 'Lobbying certification', 'words', '{"federal": true, "over": 100000}', array['lobbying'],
  'A vendor on an award over $100,000 certifies that it did not use federal money to lobby for it.',
  'Get the certification and attach it.', null, false,
  '2 CFR part 200, appendix II(I)', 'https://www.ecfr.gov/current/title-2/subtitle-A/chapter-II/part-200/appendix-Appendix%20II%20to%20Part%20200', '2026-12-22', 'Confirmed', null),
('US-RECOVERED', 580, 'Federal money', 'Recovered materials', 'person', '{"federal": true, "over": 10000, "types": ["Goods", "Construction or repair", "Services"]}', array['recovered materials?|200\.323'],
  'For items the federal government lists, when over $10,000 of the item is bought, the district buys the kind with the most recovered material that is practical.',
  'If the items are on the list, add the clause.', null, false,
  '2 CFR § 200.323', 'https://www.ecfr.gov/current/title-2/subtitle-A/chapter-II/part-200/subpart-D/subject-group-ECFR45ddd4419ad436d/section-200.323', '2026-12-22', 'Confirmed', null),
('US-TELECOM', 590, 'Federal money', 'Banned telecommunications equipment', 'words', '{"federal": true}', array['200\.216|covered telecommunications|huawei'],
  'Federal money does not buy the telecommunications and video surveillance equipment the rule names, at any price.',
  'Add the clause that names 2 CFR 200.216.', null, false,
  '2 CFR § 200.216', 'https://www.ecfr.gov/current/title-2/subtitle-A/chapter-II/part-200/subpart-C/section-200.216', '2026-12-22', 'Confirmed', null),
('US-DOMESTIC', 600, 'Federal money', 'Preference for goods made in the United States', 'words', '{"federal": true}', array['200\.322|domestic preference|produced in the united states'],
  'Every contract under a federal award carries the domestic preference rule.',
  'Add the clause that names 2 CFR 200.322.', null, false,
  '2 CFR § 200.322', 'https://www.ecfr.gov/current/title-2/subtitle-A/chapter-II/part-200/subpart-D/subject-group-ECFR45ddd4419ad436d/section-200.322', '2026-12-22', 'Confirmed', null),
('GP-RENEW', 700, 'Good practice', 'Renews by itself', 'avoid', '{}', array['(automatic(ally)?|auto-?)\s?(be )?(renew|extend)\w*', '(renew|extend)\w*[^.]{0,30}automatically', 'shall renew (for|unless)'],
  'A contract that renews by itself can run past what the board approved.',
  'Take it out, or note the day notice is due and who gives it.', null, false, 'Not a rule of law', null, null, 'Confirmed', null),
('GP-PRICE', 710, 'Good practice', 'Price can change', 'avoid', '{}', array['(may|reserves the right to)[^.]{0,40}(increase|adjust|change|modify)[^.]{0,40}(price|rate|fee|charge)s?'],
  'A vendor that can raise its price on its own can take the contract past its limit.',
  'Cap the increase, or require the district''s written agreement.', null, false, 'Not a rule of law', null, null, 'Confirmed', null);

-- ---------------------------------------------------------------- the district's own rules
-- Enforced only when a second person has confirmed the rule against the adopted policy (principle 5: district rules come
-- from validated policy). Until then the review shows it as not confirmed.
create table contract_local_rules (
  id            uuid primary key default gen_random_uuid(),
  title         text not null check (length(trim(title)) between 3 and 120),
  asks          text not null check (length(trim(asks)) between 3 and 600),
  policy        text not null check (length(trim(policy)) between 2 and 160),   -- where the district wrote it down
  min_amount    numeric(14,2) not null default 0 check (min_amount >= 0),
  types         text[] not null default '{}',                                   -- empty: every kind of contract
  phrases       text[] not null default '{}',                                   -- words the contract must contain; none: a person answers
  fix           text,
  status        text not null default 'Not confirmed' check (status in ('Not confirmed', 'Confirmed', 'Retired')),
  entered_by    uuid not null references people(id),
  entered_at    timestamptz not null default now(),
  confirmed_by  uuid references people(id),
  confirmed_at  timestamptz,
  replaces      uuid references contract_local_rules(id),   -- a change to a confirmed rule waits beside it; the confirmed one stays in force until then
  retire_by     uuid references people(id),                 -- who asked to take a confirmed rule out; someone else agrees
  check (status <> 'Confirmed' or (confirmed_by is not null and confirmed_by <> entered_by))
);
select _org_table('contract_local_rules');
select _legal_hold_guard_on('contract_local_rules');
revoke select, insert, update, delete on contract_local_rules from authenticated;

create sequence contract_review_seq;
create table contract_reviews (
  id            text primary key default ('CR-' || nextval('contract_review_seq')),
  title         text not null,
  vendor        uuid not null references records(id),
  facts         jsonb not null,           -- what the sender said: type, amount, starts, ends, method, and the rest
  document      uuid not null references documents(id),
  sha256        text not null,
  file_ext      text not null,
  words         text not null,            -- the words read from the file, with tax ids and account numbers covered
  pages         jsonb not null default '{}',  -- {count, unread, tracked, comments}
  version       int  not null default 1,
  history       jsonb not null default '[]',  -- [{what, by, at, note}]
  status        text not null default 'In review' check (status in ('In review', 'Sent back', 'Cleared', 'Withdrawn')),
  sent_by       uuid not null references people(id),
  submitters    uuid[] not null,          -- everyone who put in a copy; none of them answers or clears it
  sent_at       timestamptz not null default now(),
  decided_by    uuid references people(id),
  decided_at    timestamptz,
  decided_note  text,
  result        jsonb                     -- every check as it stood when it was last sent in, answered or cleared
);
select _org_table('contract_reviews');
select _legal_hold_guard_on('contract_reviews');
create index on contract_reviews (status);
create index on contract_reviews (sha256);
revoke select, insert, update, delete on contract_reviews from authenticated;
grant usage on sequence contract_review_seq to k12_app;

create table contract_review_answers (
  review      text not null references contract_reviews(id),
  finding     text not null,
  mark        text not null,              -- the finding as it stood; a changed finding is asked again
  answer      text not null check (answer in ('Confirmed', 'Does not apply', 'Fix it', 'Ask counsel', 'Counsel answered')),
  note        text,
  answered_by uuid not null references people(id),
  answered_at timestamptz not null default now(),
  primary key (review, finding)
);
select _org_table('contract_review_answers');
select _legal_hold_guard_on('contract_review_answers');
revoke select, insert, update, delete on contract_review_answers from authenticated;

-- ---------------------------------------------------------------- reading the contract
create or replace function _contract_types() returns text[] language sql immutable set search_path = public as $$
  select array['Goods', 'Services', 'Professional services', 'Construction or repair', 'Technology', 'Interlocal agreement', 'Lease or rental', 'Other'] $$;
create or replace function _contract_methods() returns text[] language sql immutable set search_path = public as $$
  select array['Competitive bids', 'Competitive sealed proposals', 'Request for proposals', 'Cooperative contract', 'Interlocal contract', 'Construction method (Gov''t Code ch. 2269)',
               'Reverse auction', 'Sole source', 'Professional services', 'Quotes', 'Not chosen yet'] $$;

-- One line of plain characters, with numbers that could be a tax id, a card or a bank account covered.
create or replace function _contract_words(p_text text) returns text
language sql immutable set search_path = public as $$
  select regexp_replace(regexp_replace(regexp_replace(regexp_replace(
           translate(left(coalesce(p_text, ''), 1000000), U&'\2018\2019\201C\201D\2013\2014\00A0', '''''""-- '),
           '(?<![0-9])[0-9]{3}-[0-9]{2}-[0-9]{4}(?![0-9])', '(covered)', 'g'),
           '(?<![0-9-])[0-9]{2}-[0-9]{7}(?![0-9])', '(covered)', 'g'),
           '(?<![0-9])([0-9]{4}[ -]?){3}[0-9]{1,4}(?![0-9])', '(covered)', 'g'),
           '((routing|account|aba)\s*(no\.?|number|num\.?|#)?\s*:?\s*)[0-9-]{6,17}(?![0-9])', '\1(covered)', 'gi')
$$;
create or replace function _contract_flat(p_words text) returns text
language sql immutable set search_path = public as $$ select regexp_replace(regexp_replace(coalesce(p_words, ''), '([a-z])-\s*\n\s*([a-z])', '\1\2', 'g'), '\s+', ' ', 'g') $$;

-- The words around the first match, so a person can find the place.
create or replace function _contract_near(p_flat text, p_re text) returns text
language plpgsql immutable set search_path = public as $$
declare m text := (regexp_match(p_flat, '(' || p_re || ')', 'i'))[1]; at int; s text;
begin
  if m is null then return null; end if;
  at := strpos(p_flat, m);
  s := substr(p_flat, greatest(1, at - 60), least(length(m), 260) + 140);
  if at > 61 then s := regexp_replace(s, '^\S*\s', ''); end if;
  return trim(regexp_replace(s, '\s\S*$', ''));
end $$;

create or replace function _contract_dates(p_flat text) returns date[]
language sql immutable set search_path = public as $$
  select coalesce(array_agg(distinct d), '{}') from (
    select _doc_to_date(m[1]) d from regexp_matches(p_flat, '(?<![0-9])([0-9]{4}-[0-9]{2}-[0-9]{2}|[0-9]{1,2}[/.-][0-9]{1,2}[/.-][0-9]{2,4}|(?:jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec)[a-z]*\.?\s+[0-9]{1,2}(?:st|nd|rd|th)?,?\s+[0-9]{4})', 'gi') m
    union all
    select _doc_to_date(m[2] || ' ' || m[1] || ', ' || m[3]) from regexp_matches(p_flat, '([0-9]{1,2})(?:st|nd|rd|th)?\s+day\s+of\s+([a-z]{3,9}),?\s+([0-9]{4})', 'gi') m) x where d is not null
$$;

-- Null when a rule applies; otherwise why it does not.
create or replace function _contract_skips(p_applies jsonb, p_facts jsonb, p_flat text) returns text
language plpgsql stable security definer set search_path = public as $$
declare amt numeric := coalesce((p_facts ->> 'amount')::numeric, 0); t text := p_facts ->> 'type'; vk text := coalesce(p_facts ->> 'vendor_kind', 'Not sure');
begin
  if coalesce((p_applies ->> 'federal')::boolean, false) and coalesce(p_facts ->> 'federal', 'Not sure') <> 'Yes' then
    return case when p_facts ->> 'federal' = 'No' then 'No federal money pays for this contract.' else 'It depends on whether federal money pays for this contract. Answer that first.' end; end if;
  if p_applies ? 'types' and not p_applies -> 'types' ? t then return format('It is for %s.', lower((select string_agg(x, ', ') from jsonb_array_elements_text(p_applies -> 'types') x))); end if;
  if p_applies -> 'not_types' ? t then return format('It does not reach an %s.', lower(t)); end if;
  if p_applies ? 'min' and amt < (p_applies ->> 'min')::numeric then return format('It starts at %s. This contract is %s.', money_text((p_applies ->> 'min')::numeric), money_text(amt)); end if;
  if p_applies ? 'over' and amt <= (p_applies ->> 'over')::numeric then return format('It is for contracts over %s. This contract is %s.', money_text((p_applies ->> 'over')::numeric), money_text(amt)); end if;
  if p_applies ? 'board_or' and amt < (p_applies ->> 'board_or')::numeric and amt < coalesce(board_threshold(), 'infinity') and nullif(p_facts ->> 'board_action', '') is null then
    return format('It applies when the board votes on the contract or it is worth %s or more.', money_text((p_applies ->> 'board_or')::numeric)); end if;
  if coalesce((p_applies ->> 'strict')::boolean, false) then
    if vk in ('Nonprofit', 'Government') then return 'The vendor is not a for-profit company.'; end if;
    if vk = 'Sole proprietor' then return 'The law leaves out a sole proprietor.'; end if;
    if p_facts ->> 'employees' = 'No' then return 'The vendor has fewer than 10 full-time employees.'; end if;
  end if;
  if coalesce((p_applies ->> 'company')::boolean, false) and vk in ('Nonprofit', 'Government') then return 'The vendor is not a for-profit company.'; end if;
  if coalesce((p_applies ->> 'private')::boolean, false) and vk in ('Publicly held company', 'Government') then return format('It does not reach a %s.', lower(vk)); end if;
  if coalesce((p_applies ->> 'students')::boolean, false) and p_facts ->> 'students' = 'No' then return 'Nobody from the vendor works around students.'; end if;
  if coalesce((p_applies ->> 'multi_year')::boolean, false) and (p_facts ->> 'ends')::date - (p_facts ->> 'starts')::date <= 366 then return 'The contract is for a year or less.'; end if;
  if p_applies ? 'mentions' and p_flat !~* (p_applies ->> 'mentions') then return 'The contract does not name that kind of professional.'; end if;
  return null;
end $$;

-- Every check on one contract. Each: {id, area, name, state, says, found, fix, cite, source, read_on, counsel, note}.
-- state: Found, None found (nothing of the kind to worry about), Missing, Problem, A person decides, Does not apply, Not confirmed.
create or replace function _contract_findings(p_words text, p_facts jsonb, p_pages jsonb, p_vendor uuid) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare flat text := _contract_flat(p_words); body text; r jsonb := '[]'; k record; x text; why text; hit text; miss int; amt numeric := (p_facts ->> 'amount')::numeric; amts numeric[]; totals numeric[]; dates date[];
  s date := (p_facts ->> 'starts')::date; e date := (p_facts ->> 'ends')::date; t text := p_facts ->> 'type'; m text := p_facts ->> 'method'; ven records; dname text := coalesce(_setting('district_name') #>> '{}', '');
  n int; n2 int; ct record; spent numeric; lim numeric := coalesce(setting_num('competitive_threshold'), 100000); vc record; q text; filed text;
begin
  select * into ven from records where id = p_vendor;
  body := coalesce((regexp_match(flat, '^(.*)(in witness whereof|signature page|authorized signature|executed (as of|by|on))', 'i'))[1], flat);
  if length(body) < length(flat) * 0.4 then body := flat; end if;   -- the words were at the front, not above the signatures

  -- ---------------------------------------------------------------- is it complete?
  select count(*), min(x1[1]) into n, hit from regexp_matches(body, '(.{0,50}(?:_{4,}|\[\s*(?:insert|vendor|contractor|name|date|amount|address|x{2,}|\$|to be)[^\]]{0,40}\]|<\s*insert[^>]{0,40}>|\mTBD\M|\mto be determined\M).{0,30})', 'gi') x1;
  r := r || jsonb_build_object('id', 'C-BLANKS', 'area', 'Is it complete?', 'name', 'Blanks', 'state', case when n > 0 then 'Problem' else 'None found' end, 'found', trim(hit),
    'says', case when n > 0 then format('%s place%s left blank or marked to be filled in.', n, case when n = 1 then ' is' else 's are' end) else 'No blanks above the signatures.' end, 'fix', 'Fill in every blank, or strike it, before anyone signs.');
  hit := _contract_near(flat, case when length(regexp_replace(dname, '\s*\(demo\)', '', 'i')) > 3 then regexp_replace(regexp_replace(dname, '\s*\(demo\)', '', 'i'), '([.*+?()\[\]{}|^$\\])', '\\\1', 'g') || '|' else '' end || 'independent school district|\misd\M');
  r := r || jsonb_build_object('id', 'C-DISTRICT', 'area', 'Is it complete?', 'name', 'The district is named', 'state', case when hit is null then 'Missing' else 'Found' end, 'found', hit,
    'says', case when hit is null then 'The contract does not name the district.' else 'The contract names a school district. Check that it is the district''s full legal name.' end, 'fix', 'Name the district as a party.');
  hit := case when exists (select 1 from _vendor_fits(left(flat, 6000)) f where f.key = ven.key) or strpos(lower(flat), lower(trim(regexp_replace(ven.name, '\s*\(demo\)', '', 'i')))) > 0 then ven.name end;
  r := r || jsonb_build_object('id', 'C-VENDOR', 'area', 'Is it complete?', 'name', 'The vendor is named', 'state', case when hit is null then 'Problem' else 'Found' end,
    'says', case when hit is null then format('%s is not named in the contract.', ven.name) else format('%s is named.', ven.name) end, 'fix', 'Check that this is the right vendor, and that the contract uses its legal name.');
  for k in select * from (values
      ('C-SCOPE', 'What the vendor will do', 'scope of (the )?(work|services)|statement of work|description of (the )?(goods|services|work)|(contractor|vendor|consultant|provider|company|seller|architect|engineer)[^.]{0,40}(shall|will|agrees to) (provide|furnish|deliver|perform|supply)', 'Say what the vendor will do or deliver.'),
      ('C-TERM', 'When it starts and ends', '(initial )?term (of|shall|is|begins|:)|effective date|commenc\w+ on|expires? on', 'Say when it starts and when it ends.'),
      ('C-PRICE', 'What it costs', '\$\s?[0-9]|fee schedule|price (list|schedule)|not[- ]to[- ]exceed', 'Say the price, or attach the price list and a limit.'),
      ('C-PAYMENT', 'How it is paid', '(payment|invoice)s?[^.]{0,120}(days|receipt|monthly|upon)|net\s*[0-9]{2}|payment terms', 'Say when the vendor invoices and when the district pays.'),
      ('C-ENDING', 'How either side can end it', 'terminat(e|ion)|cancel(lation)?', 'Say how the district can end it, and how much notice it gives.')) v(id, name, re, fix) loop
    hit := _contract_near(flat, k.re);
    r := r || jsonb_build_object('id', k.id, 'area', 'Is it complete?', 'name', k.name, 'state', case when hit is null then 'Missing' else 'Found' end, 'found', hit,
      'says', case when hit is null then 'K12 Stack did not find it in the contract.' else 'It is in the contract.' end, 'fix', k.fix);
  end loop;
  select count(*) into n from regexp_matches(flat, '\m(by|signature|signed)\s*:|authorized (signature|representative)', 'gi') z;
  r := r || jsonb_build_object('id', 'C-SIGN', 'area', 'Is it complete?', 'name', 'A place for both sides to sign', 'state', case when n >= 2 then 'Found' when n = 1 then 'A person decides' else 'Missing' end,
    'says', case when n >= 2 then 'There are signature lines for both sides.' when n = 1 then 'K12 Stack found one signature line. Two are expected.' else 'K12 Stack found no signature lines.' end, 'fix', 'Add a signature block for each side, with the name and title of who signs.');
  with here as materialized (
    select lower(h[1]) w, upper(h[2]) l from _doc_lines(p_words) d, regexp_match(d.l, '^\W*(exhibit|attachment|appendix|schedule|addendum)\s+"?([A-Z]|[0-9]{1,2})\M', 'i') h
     where length(d.l) <= 110 and h is not null and d.l !~ '[a-z]{3}[.;]$'),
  named as (select distinct lower(y[1]) w, y[2] l from regexp_matches(flat, '\m(exhibit|attachment|appendix|schedule|addendum)\s+"?([A-Z]|[0-9]{1,2})\M', 'gi') y)
  select string_agg(initcap(z.w) || ' ' || z.l, ', ' order by z.w, z.l) into hit from named z
   where z.l = upper(z.l) and not exists (select 1 from here where here.w = z.w and here.l = z.l);
  r := r || jsonb_build_object('id', 'C-EXHIBITS', 'area', 'Is it complete?', 'name', 'Attachments', 'state', case when hit is null then 'Found' else 'Missing' end, 'found', hit,
    'says', case when hit is null then 'Every attachment the contract names is in the file, or it names none.' else format('The contract names %s, and K12 Stack did not find %s in the file.', hit, case when hit like '%,%' then 'them' else 'it' end) end, 'fix', 'Add the missing pages, or take the mention out.');
  select max(z[2]::int), count(distinct z[1]) into n, n2 from regexp_matches(flat, '\mpage\s+([0-9]{1,3})\s+of\s+([0-9]{1,3})\M', 'gi') z;
  if n is not null then
    r := r || jsonb_build_object('id', 'C-PAGES', 'area', 'Is it complete?', 'name', 'Pages', 'state', case when n2 < n then 'Problem' else 'Found' end,
      'says', case when n2 < n then format('The page numbers say %s pages. K12 Stack found %s of them.', n, n2) else format('All %s numbered pages are here.', n) end, 'fix', 'Add the missing pages.');
  end if;
  if coalesce((p_pages ->> 'unread')::int, 0) > 0 then
    r := r || jsonb_build_object('id', 'C-UNREAD', 'area', 'Is it complete?', 'name', 'Pages K12 Stack could not read', 'state', 'A person decides',
      'says', format('%s of %s page%s had no words K12 Stack could read. Nothing on %s was checked.', p_pages ->> 'unread', coalesce(p_pages ->> 'count', '?'), case when p_pages ->> 'count' = '1' then '' else 's' end, case when p_pages ->> 'unread' = '1' then 'it' else 'them' end),
      'fix', 'Read those pages yourself, or ask for a clearer copy.');
  end if;
  if coalesce((p_pages ->> 'tracked')::int, 0) + coalesce((p_pages ->> 'comments')::int, 0) > 0 then
    r := r || jsonb_build_object('id', 'C-DRAFT', 'area', 'Is it complete?', 'name', 'Changes and comments', 'state', 'Problem',
      'says', format('The Word file still has %s tracked change%s and %s comment%s.', coalesce(p_pages ->> 'tracked', '0'), case when p_pages ->> 'tracked' = '1' then '' else 's' end, coalesce(p_pages ->> 'comments', '0'), case when p_pages ->> 'comments' = '1' then '' else 's' end),
      'fix', 'Accept or reject every change, take out the comments, and save the final copy.');
  end if;

  -- ---------------------------------------------------------------- is it accurate?
  amts := _doc_amounts(flat);
  if coalesce(amt, 0) > 0 then
    r := r || jsonb_build_object('id', 'A-AMOUNT', 'area', 'Is it accurate?', 'name', 'The amount', 'state', case when amt = any (amts) then 'Found' else 'Problem' end,
      'says', case when amt = any (amts) then format('%s is in the contract.', money_text(amt)) when cardinality(amts) = 0 then format('You entered %s. The contract shows no dollar amount.', money_text(amt))
                   else format('You entered %s. It is not in the contract. The largest amount there is %s.', money_text(amt), money_text((select max(a) from unnest(amts) a))) end, 'fix', 'Find out which is right, and correct the contract or the entry.');
  end if;
  select array_agg(distinct a order by a) into totals from regexp_matches(flat, '((?:not[- ]to[- ]exceed|total (?:contract |annual )?(?:price|amount|sum|cost|compensation|fee)|contract (?:sum|price|amount))[^$.]{0,60}\$\s?[0-9][0-9,]*(?:\.[0-9]{2})?)', 'gi') z, unnest(_doc_amounts(z[1])) a;
  if cardinality(totals) > 1 then
    r := r || jsonb_build_object('id', 'A-TOTALS', 'area', 'Is it accurate?', 'name', 'Totals that do not agree', 'state', 'A person decides',
      'says', format('The contract gives more than one total: %s.', (select string_agg(money_text(a), ', ') from unnest(totals) a)), 'fix', 'Check that each one is meant, and that only one is the limit.');
  end if;
  dates := _contract_dates(flat);
  if s is not null or e is not null then
    x := concat_ws(' and ', case when s is not null and not s = any (dates) then to_char(s, 'FMMonth FMDD, YYYY') end, case when e is not null and not e = any (dates) then to_char(e, 'FMMonth FMDD, YYYY') end);
    r := r || jsonb_build_object('id', 'A-DATES', 'area', 'Is it accurate?', 'name', 'The dates', 'state', case when x = '' then 'Found' else 'Problem' end,
      'says', case when x = '' then 'The dates you entered are in the contract.' else format('You entered %s. K12 Stack did not find %s in the contract.', x, case when x like '% and %' then 'them' else 'it' end) end, 'fix', 'Check the start and the end, and correct the contract or the entry.');
  end if;
  if nullif(p_facts ->> 'contract', '') is not null then
    select * into ct from contract_status c where c.key = p_facts ->> 'contract';
    if ct.key is not null then
      r := r || jsonb_build_object('id', 'A-CONTRACT', 'area', 'Is it accurate?', 'name', 'The contract on file', 'state',
        case when (select vendor from contract_terms where contract = ct.contract) <> p_vendor then 'Problem' when coalesce(amt, 0) > ct.remaining then 'Problem' when e > ct.ends then 'Problem' else 'Found' end,
        'says', case when (select vendor from contract_terms where contract = ct.contract) <> p_vendor then format('%s is with %s, not this vendor.', ct.key, ct.vendor)
                     when coalesce(amt, 0) > ct.remaining then format('%s has %s left of its %s limit. This is %s.', ct.key, money_text(ct.remaining), money_text(ct.nte), money_text(amt))
                     when e > ct.ends then format('%s ends %s. This one runs past it.', ct.key, to_char(ct.ends, 'FMMonth FMDD, YYYY')) else format('It fits %s: %s left of its %s limit, ending %s.', ct.key, money_text(ct.remaining), money_text(ct.nte), to_char(ct.ends, 'FMMonth FMDD, YYYY')) end,
        'fix', 'Correct the entry, or take the change to the board.');
    end if;
  end if;

  -- ---------------------------------------------------------------- do the purchasing rules allow it?
  if amt >= coalesce(board_threshold(), 'infinity') then
    r := r || jsonb_build_object('id', 'P-BOARD', 'area', 'Purchasing rules', 'name', 'Board approval', 'state', case when nullif(trim(p_facts ->> 'board_action'), '') is null then 'Missing' else 'A person decides' end,
      'says', case when nullif(trim(p_facts ->> 'board_action'), '') is null then format('Your district sends contracts of %s or more to the board. No board action was entered.', money_text(board_threshold()))
                   else format('Entered: %s. Your district sends contracts of %s or more to the board.', p_facts ->> 'board_action', money_text(board_threshold())) end,
      'fix', case when nullif(trim(p_facts ->> 'board_action'), '') is null then 'Put it on the agenda. Nobody signs before the board acts.' else 'Check it against the board''s minutes: this vendor, this amount, approved.' end, 'cite', 'The district''s own setting, Board approval amount');
  end if;
  spent := vendor_12mo(p_vendor);
  r := r || (case
    when t = 'Professional services' then jsonb_build_object('state', 'Does not apply', 'says', 'Professional services are outside the bidding law. How the firm was chosen is checked below.')
    when coalesce(amt, 0) < lim and coalesce(amt, 0) + spent < lim then jsonb_build_object('state', 'Does not apply', 'says', format('It starts at %s in 12 months. This contract is %s, and orders to this vendor in the last 12 months come to %s.', money_text(lim), money_text(amt), money_text(spent)))
    when m in ('Competitive bids', 'Competitive sealed proposals', 'Request for proposals', 'Interlocal contract', 'Construction method (Gov''t Code ch. 2269)', 'Reverse auction', 'Cooperative contract') then
      case when m like 'Construction method%' and t <> 'Construction or repair' then jsonb_build_object('state', 'Problem', 'says', 'That method is for construction. This contract is not.')
           else jsonb_build_object('state', 'Found', 'says', format('Entered: %s. That is one of the methods the law allows at this amount.', lower(m))) end
    when m = 'Sole source' then jsonb_build_object('state', 'A person decides', 'says', 'A sole source is allowed only for the kinds of items the law lists, like something under a patent or copyright. The file needs to show why.')
    when coalesce(amt, 0) >= lim then jsonb_build_object('state', 'Problem', 'says', format('At %s or more in 12 months the law lists the methods a district may use. Entered: %s.', money_text(lim), lower(coalesce(m, 'not chosen yet'))))
    else jsonb_build_object('state', 'A person decides', 'says', format('This contract is %s and orders to this vendor in the last 12 months come to %s. Together they reach %s.', money_text(amt), money_text(spent), money_text(lim))) end
    || jsonb_build_object('id', 'P-METHOD', 'area', 'Purchasing rules', 'name', 'How the vendor was chosen', 'fix', 'Show the method in the file, or start a procurement.',
      'note', 'The law adds up what the district buys of the same kind of thing from every vendor. K12 Stack adds up this vendor''s orders only.',
      'cite', 'Tex. Educ. Code § 44.031', 'source', 'https://statutes.capitol.texas.gov/Docs/ED/htm/ED.44.htm', 'read_on', '2026-12-22'));
  if flat ~* '\mschool bus(es)?\M' and t = 'Goods' and coalesce(amt, 0) >= 20000 then
    r := r || jsonb_build_object('id', 'P-BUSES', 'area', 'Purchasing rules', 'name', 'School buses', 'state', case when m = 'Competitive bids' then 'Found' else 'Problem' end, 'found', _contract_near(flat, 'school bus(es)?'),
      'says', 'Buses of $20,000 or more are bought by competitive bidding, a tighter rule than for other goods.', 'fix', 'Bid it, or confirm with counsel that another method is allowed.',
      'cite', 'Tex. Educ. Code § 44.031(l)', 'source', 'https://statutes.capitol.texas.gov/Docs/ED/htm/ED.44.htm', 'read_on', '2026-12-22');
  end if;
  if m = 'Cooperative contract' and coalesce(amt, 0) >= 25000 then
    r := r || jsonb_build_object('id', 'P-COOP', 'area', 'Purchasing rules', 'name', 'Cooperative fees', 'state', 'A person decides',
      'says', 'For a purchase of $25,000 or more through a cooperative, the district documents any fee it pays the cooperative and gives it to the board.', 'fix', 'Find out the fee and add it to the board report.',
      'cite', 'Tex. Educ. Code § 44.0331', 'source', 'https://statutes.capitol.texas.gov/Docs/ED/htm/ED.44.htm', 'read_on', '2026-12-22');
  end if;
  for vc in select k2.kind, k2.label, c.status, c.expires, c.verified_by from (values ('w9', 'W-9'), ('insurance', 'Insurance certificate')) k2(kind, label)
              left join vendor_compliance c on c.vendor = p_vendor and c.kind = k2.kind where coalesce(_setting('vendor_compliance_required'), '[]') ? k2.kind loop
    q := case when vc.status is distinct from 'On file' then 'Missing' when vc.expires < (now() at time zone _tz())::date then 'Problem' when vc.expires < e then 'A person decides' else 'Found' end;
    r := r || jsonb_build_object('id', 'P-' || upper(vc.kind), 'area', 'Purchasing rules', 'name', vc.label, 'state', q,
      'says', case q when 'Missing' then 'It is not in the vendor''s file.' when 'Problem' then format('It expired %s.', to_char(vc.expires, 'FMMonth FMDD, YYYY'))
                     when 'A person decides' then format('It is on file, and it ends %s, before the contract does.', to_char(vc.expires, 'FMMonth FMDD, YYYY')) else 'It is in the vendor''s file.' end,
      'fix', case when vc.kind = 'w9' then 'Get it from the vendor before the first payment.' else 'Get a current one that covers the whole contract.' end,
      'cite', 'The district''s own vendor paperwork list');
  end loop;

  -- ---------------------------------------------------------------- Texas law, federal money, good practice
  if coalesce(p_facts ->> 'federal', 'Not sure') not in ('Yes', 'No') then
    r := r || jsonb_build_object('id', 'US-ANY', 'area', 'Federal money', 'name', 'Is any of this federal money?', 'state', 'A person decides',
      'says', 'Federal money adds its own clauses. The sender was not sure.', 'fix', 'Ask the grants office. If it is federal money, send it back to be corrected so the federal checks run.');
  end if;
  for k in select * from contract_rules order by sort loop
    why := _contract_skips(k.applies, p_facts, flat); hit := null; miss := 0; q := null;
    if why is null then
      foreach x in array k.look_for loop
        if flat ~* x then hit := coalesce(hit, _contract_near(flat, x)); else miss := miss + 1; end if;
      end loop;
    end if;
    q := case when why is not null then 'Does not apply'
              when k.standing <> 'Confirmed' then 'Not confirmed'
              when k.kind = 'words' then case when miss = 0 then 'Found' when hit is not null then 'Problem' else 'Missing' end
              when k.kind = 'avoid' then case when hit is null then 'None found' when k.id = 'TX-OTHERSTATE' and t <> 'Construction or repair' then 'A person decides' when k.area = 'Good practice' then 'A person decides' else 'Problem' end
              else 'A person decides' end;
    filed := null;
    if q in ('Missing', 'Problem') and k.applies ? 'students' and coalesce(p_facts ->> 'students', 'Not sure') = 'Not sure' then q := 'A person decides'; end if;
    if q = 'A person decides' and k.kind = 'paper' then
      if k.paper is not null then select c.status into filed from vendor_compliance c where c.vendor = p_vendor and c.kind = k.paper; end if;
      if k.id = 'TX-1295' then q := case when filed = 'On file' then 'A person decides' else 'Missing' end; end if;
      if k.id = 'TX-CIQ' and filed = 'On file' then q := 'Found'; end if;
    end if;
    r := r || jsonb_strip_nulls(jsonb_build_object('id', k.id, 'area', k.area, 'name', k.name, 'state', q, 'found', hit, 'counsel', case when k.counsel then true end, 'cite', k.cite, 'source', k.source, 'read_on', k.read_on, 'note', k.note,
      'says', case when why is not null then why
                   when q = 'Problem' and k.kind = 'words' then 'Part of it is in the contract and part is not. ' || k.says
                   when k.id = 'TX-1295' and q = 'A person decides' then 'One is on file. Check that it is for this contract. ' || k.says
                   when k.id = 'TX-FELONY' and hit is not null then 'The contract mentions it. Check that it is the vendor''s own statement. ' || k.says
                   when k.id = 'TX-CIQ' and q = 'Found' then 'One is on file. ' || k.says
                   when q = 'None found' then 'K12 Stack did not find this in the contract.'
                   when q in ('Missing', 'Problem') and k.applies ? 'strict' and coalesce(p_facts ->> 'employees', 'Not sure') = 'Not sure' then k.says || ' The sender was not sure how many employees this vendor has.'
                   when q = 'A person decides' and k.applies ? 'students' and k.kind = 'words' then k.says || ' The sender was not sure whether anyone from the vendor works around students.'
                   else k.says end,
      'fix', case when why is null then k.fix end));
  end loop;

  -- ---------------------------------------------------------------- the district's own rules
  for k in select * from contract_local_rules where status <> 'Retired' and not (status = 'Not confirmed' and replaces is not null) order by title loop
    q := null; hit := null; miss := 0;
    if amt < k.min_amount then q := 'Does not apply'; why := format('It starts at %s.', money_text(k.min_amount));
    elsif cardinality(k.types) > 0 and not t = any (k.types) then q := 'Does not apply'; why := format('It is for %s.', lower(array_to_string(k.types, ', ')));
    elsif k.status <> 'Confirmed' then q := 'Not confirmed'; why := 'Someone entered this rule and nobody has confirmed it against the adopted policy, so it was not checked. ' || k.asks;
    elsif cardinality(k.phrases) = 0 then q := 'A person decides'; why := k.asks;
    else
      foreach x in array k.phrases loop
        if strpos(lower(flat), lower(regexp_replace(trim(x), '\s+', ' ', 'g'))) = 0 then miss := miss + 1; end if;
      end loop;
      q := case when miss = 0 then 'Found' else 'Missing' end; why := k.asks;
    end if;
    r := r || jsonb_strip_nulls(jsonb_build_object('id', 'L-' || left(k.id::text, 8), 'area', 'Your district''s rules', 'name', k.title, 'state', q, 'says', why, 'fix', coalesce(k.fix, 'Follow the policy, or note who allowed the exception.'), 'cite', k.policy));
  end loop;
  return r;
end $$;

-- Findings with the answers people gave. An answer holds only while the finding stands as it did, for the same vendor; one
-- a person decided by looking also needs the same file and the same facts. Nobody's answer counts on a contract they sent in.
create or replace function _contract_marked(p_review contract_reviews) returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(f.x || jsonb_strip_nulls(jsonb_build_object('mark', f.mk, 'answer', a.answer, 'answer_note', a.note, 'answer_by', (select full_name from people where id = a.answered_by), 'answer_at', a.answered_at,
           'open', case when f.x ->> 'state' in ('Missing', 'Problem', 'A person decides') and (a.answer is null or a.answer in ('Fix it', 'Ask counsel')) then true end)) order by f.o), '[]')
    from (select x, o, md5(concat_ws('|', x ->> 'state', x ->> 'found', x ->> 'says', p_review.vendor, case when x ->> 'state' = 'A person decides' then p_review.sha256 || p_review.facts::text end)) mk
            from jsonb_array_elements(_contract_findings(p_review.words, p_review.facts, p_review.pages, p_review.vendor)) with ordinality t(x, o)) f
    left join contract_review_answers a on a.review = p_review.id and a.finding = f.x ->> 'id' and a.mark = f.mk and not a.answered_by = any (p_review.submitters)
$$;
create or replace function _contract_open(p_findings jsonb) returns int language sql immutable set search_path = public as $$
  select count(*)::int from jsonb_array_elements(p_findings) x where coalesce((x ->> 'open')::boolean, false) $$;
create or replace function _contract_things(n int) returns text language sql immutable set search_path = public as $$
  select case n when 0 then 'nothing' when 1 then '1 thing' else n || ' things' end $$;
create or replace function _contract_reviewer(p_person uuid, p_sent_by uuid[] default '{}') returns boolean
language sql stable security definer set search_path = public as $$
  select check_authority(p_person, 'procurement.contract.review', dept_for('purchasing'), null, coalesce(p_sent_by, '{}')) is null $$;
revoke all on function _contract_types(), _contract_methods(), _contract_words(text), _contract_flat(text), _contract_near(text, text), _contract_dates(text), _contract_skips(jsonb, jsonb, text),
  _contract_findings(text, jsonb, jsonb, uuid), _contract_marked(contract_reviews), _contract_open(jsonb), _contract_things(int), _contract_reviewer(uuid, uuid[]) from public, anon, authenticated;

-- ---------------------------------------------------------------- sending one in
create or replace function contract_review_form(p_text text default null, p_name text default null, p_id text default null) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); flat text := _contract_flat(p_text); fit record; amts numeric[]; amt numeric; x contract_reviews; s date; e date; t text;
begin
  if me is null or coalesce(current_level(), -1) not between 1 and 5 then return jsonb_build_object('allowed', false, 'reason', 'Only district staff send in contracts.'); end if;
  if p_id is not null then
    select * into x from contract_reviews where id = p_id and (me = any (submitters) or _contract_reviewer(me));
    if not found then return jsonb_build_object('allowed', false, 'reason', 'That contract is not one you sent in.'); end if;
  end if;
  select * into fit from _vendor_fits(left(p_text, 6000)) limit 1;
  select array_agg(a) into amts from regexp_matches(flat, '((?:not[- ]to[- ]exceed|total (?:contract |annual )?(?:price|amount|sum|cost|compensation|fee)|contract (?:sum|price|amount))[^$.]{0,60}\$\s?[0-9][0-9,]*(?:\.[0-9]{2})?)', 'gi') z, unnest(_doc_amounts(z[1])) a;
  amt := coalesce((select max(a) from unnest(amts) a), (select max(a) from unnest(_doc_amounts(flat)) a));
  s := (_contract_dates(_contract_near(flat, '(effective|begins?|commenc\w+|starts?)[^.]{0,40}(on|date|as of|:)?\s*(january|february|march|april|may|june|july|august|september|october|november|december|[0-9]{1,2}/)[^.]{0,20}')))[1];
  e := (select max(d) from unnest(_contract_dates(_contract_near(flat, '(expires?|ends?|ending|through|until|terminates)\s[^.]{0,25}(january|february|march|april|may|june|july|august|september|october|november|december|[0-9]{1,2}/)[^.]{0,20}'))) d);
  t := case when flat ~* 'interlocal' then 'Interlocal agreement' when flat ~* '\m(architect|engineering services|audit services|appraisal services|legal services)\M' then 'Professional services'
            when flat ~* '\m(construction|general contractor|renovation|retainage|demolition|roofing)\M' then 'Construction or repair' when flat ~* '\m(software|saas|subscription|license[ds]?|hosting)\M' then 'Technology'
            when flat ~* '\m(lease|lessor|rental)\M' then 'Lease or rental' when flat ~* '\mservices\M' then 'Services' when flat ~* '\m(goods|products|supplies|equipment)\M' then 'Goods' end;
  return jsonb_strip_nulls(jsonb_build_object('allowed', true, 'types', _contract_types(), 'methods', _contract_methods(),
    'vendor_kinds', jsonb_build_array('Company', 'Publicly held company', 'Sole proprietor', 'Nonprofit', 'Government', 'Not sure'),
    'vendors', (select coalesce(jsonb_agg(jsonb_build_object('key', key, 'name', name) order by name), '[]') from records where kind = 'vendor' and not data ? 'employee'),
    'contracts', (select coalesce(jsonb_agg(jsonb_build_object('key', r.key, 'name', t2.what, 'vendor', v.key) order by r.key), '[]') from contract_terms t2 join records r on r.id = t2.contract join records v on v.id = t2.vendor),
    'board_at', board_threshold(),
    'guess', coalesce(x.facts || jsonb_build_object('title', x.title, 'vendor', (select key from records where id = x.vendor)), jsonb_strip_nulls(jsonb_build_object('title', nullif(initcap(split_part(_doc_header(p_text, 1), E'\n', 1)), ''),
        'vendor', fit.key, 'amount', amt, 'starts', s, 'ends', case when e > s or s is null then e end, 'type', t, 'federal', 'Not sure', 'students', 'Not sure', 'employees', 'Not sure', 'vendor_kind', 'Not sure'))),
    'next', 'Purchasing reviews it. Nobody can send it for signature until it is cleared.',
    'about', 'K12 Stack looks for words and compares facts. It supports your counsel and Purchasing and does not replace them.'));
end $$;

-- p_facts: {title, vendor, type, amount, starts, ends, method, vendor_kind, employees, federal, students, board_action, contract}.
-- With p_id, a corrected copy of one that is in review or was sent back.
create or replace function submit_contract_review(p_facts jsonb, p_doc jsonb, p_text text, p_pages jsonb default '{}', p_id text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); x contract_reviews; ven records; f jsonb; bad text; doc jsonb; a numeric; s date; e date; n int; who uuid; words text := _contract_words(p_text); other text; buyers jsonb;
begin
  if me is null or coalesce(current_level(), -1) not between 1 and 5 then return jsonb_build_object('allowed', false, 'reason', 'Only district staff send in contracts.'); end if;
  bad := _doc_missing(p_doc);
  if bad is not null then return jsonb_build_object('allowed', false, 'reason', bad); end if;
  if lower(p_doc ->> 'ext') in ('xlsx', 'pptx') then return jsonb_build_object('allowed', false, 'reason', 'Send the contract as a PDF, a Word file or a photo.'); end if;
  if length(trim(coalesce(p_facts ->> 'title', ''))) < 3 then return jsonb_build_object('allowed', false, 'reason', 'Give the contract a name people will recognize.'); end if;
  select * into ven from records where kind = 'vendor' and key = p_facts ->> 'vendor';
  if not found then return jsonb_build_object('allowed', false, 'reason', 'Choose the vendor. If it is not in K12 Stack yet, Purchasing adds it first.'); end if;
  if not coalesce(p_facts ->> 'type', '') = any (_contract_types()) then return jsonb_build_object('allowed', false, 'reason', 'Choose what kind of contract it is.'); end if;
  if not coalesce(p_facts ->> 'method', '') = any (_contract_methods()) then return jsonb_build_object('allowed', false, 'reason', 'Choose how the vendor was chosen. If that has not happened, choose Not chosen yet.'); end if;
  begin a := round((p_facts ->> 'amount')::numeric, 2); s := nullif(p_facts ->> 'starts', '')::date; e := nullif(p_facts ->> 'ends', '')::date; exception when others then
    return jsonb_build_object('allowed', false, 'reason', 'Check the amount and the dates.'); end;
  if a is null or a < 0 or a >= 1000000000000 then return jsonb_build_object('allowed', false, 'reason', 'Enter the most this contract can cost. If it costs nothing, enter 0.'); end if;
  if s is null or e is null or s < '1990-01-01' or e > '2199-12-31' then return jsonb_build_object('allowed', false, 'reason', 'Enter when it starts and when it ends.'); end if;
  if e < s then return jsonb_build_object('allowed', false, 'reason', 'It ends before it starts. Check the dates.'); end if;
  f := jsonb_strip_nulls(jsonb_build_object('type', p_facts ->> 'type', 'amount', a, 'starts', s, 'ends', e, 'method', p_facts ->> 'method',
    'vendor_kind', case when p_facts ->> 'vendor_kind' in ('Company', 'Publicly held company', 'Sole proprietor', 'Nonprofit', 'Government') then p_facts ->> 'vendor_kind' else 'Not sure' end,
    'employees', case when p_facts ->> 'employees' in ('Yes', 'No') then p_facts ->> 'employees' else 'Not sure' end, 'federal', case when p_facts ->> 'federal' in ('Yes', 'No') then p_facts ->> 'federal' else 'Not sure' end,
    'students', case when p_facts ->> 'students' in ('Yes', 'No') then p_facts ->> 'students' else 'Not sure' end,
    'board_action', nullif(left(trim(p_facts ->> 'board_action'), 200), ''), 'contract', (select r.key from contract_terms t join records r on r.id = t.contract where r.key = p_facts ->> 'contract')));
  perform _doc_lock(p_doc);
  if p_id is not null then
    select * into x from contract_reviews where id = p_id and org_id = current_org() for update;
    if not found or not (me = any (x.submitters) or _contract_reviewer(me)) then return jsonb_build_object('allowed', false, 'reason', 'That contract is not one you sent in.'); end if;
    if x.status in ('Cleared', 'Withdrawn') then return jsonb_build_object('allowed', false, 'reason', format('%s is %s. Send the new copy in as a new contract.', p_id, lower(x.status))); end if;
  end if;
  select id into other from contract_reviews where sha256 = lower(p_doc ->> 'sha256') and status in ('In review', 'Cleared') and id is distinct from p_id limit 1;
  if other is not null then return jsonb_build_object('allowed', false, 'reason', format('This exact file is already in review as %s.', other)); end if;
  doc := _uploaded_doc(p_doc, 'Contract, ' || left(trim(p_facts ->> 'title'), 120), 'contract', jsonb_build_array(jsonb_build_object('kind', 'vendor', 'id', ven.key)));
  if not coalesce((doc ->> 'allowed')::boolean, false) then return doc; end if;
  p_pages := jsonb_strip_nulls(jsonb_build_object('count', case when p_pages ->> 'count' ~ '^[0-9]{1,4}$' then (p_pages ->> 'count')::int end, 'unread', case when p_pages ->> 'unread' ~ '^[0-9]{1,4}$' then (p_pages ->> 'unread')::int end,
    'tracked', case when p_pages ->> 'tracked' ~ '^[0-9]{1,5}$' then (p_pages ->> 'tracked')::int end, 'comments', case when p_pages ->> 'comments' ~ '^[0-9]{1,5}$' then (p_pages ->> 'comments')::int end));
  if length(trim(words)) < 200 and not p_pages ? 'unread' then p_pages := p_pages || jsonb_build_object('unread', greatest(coalesce((p_pages ->> 'count')::int, 1), 1), 'count', greatest(coalesce((p_pages ->> 'count')::int, 1), 1)); end if;
  if p_id is null then
    insert into contract_reviews (title, vendor, facts, document, sha256, file_ext, words, pages, sent_by, submitters, history)
      values (left(trim(p_facts ->> 'title'), 160), ven.id, f, (doc ->> 'id')::uuid, lower(p_doc ->> 'sha256'), lower(p_doc ->> 'ext'), words, p_pages, me, array[me],
              jsonb_build_array(jsonb_build_object('what', 'Sent in', 'by', (select full_name from people where id = me), 'at', now()))) returning * into x;
  else
    update contract_reviews set title = left(trim(p_facts ->> 'title'), 160), vendor = ven.id, facts = f, document = (doc ->> 'id')::uuid, sha256 = lower(p_doc ->> 'sha256'), file_ext = lower(p_doc ->> 'ext'), words = _contract_words(p_text),
           pages = p_pages, version = version + 1, status = 'In review', decided_by = null, decided_at = null, decided_note = null,
           -- Whoever puts in a copy answers for it: a reviewer who replaces the file does not clear it.
           sent_by = me, submitters = case when me = any (submitters) then submitters else submitters || me end, sent_at = now(),
           history = history || jsonb_build_array(jsonb_build_object('what', 'New copy sent in', 'by', (select full_name from people where id = me), 'at', now())) where id = p_id returning * into x;
  end if;
  update contract_reviews set result = _contract_marked(x) where id = x.id returning * into x;
  n := _contract_open(x.result);
  for who in select w.id from _who_may('procurement.contract.review', dept_for('purchasing'), null, x.submitters) w loop
    perform notify(who, 'procurement.contract_review', jsonb_build_object('sender', (select full_name from people where id = me), 'title', x.title, 'vendor', ven.name, 'open', initcap(left(_contract_things(n), 1)) || substr(_contract_things(n), 2)));
  end loop;
  perform write_audit('procurement.contract.submit', 'Allowed', format('%s version %s, %s', x.id, x.version, left(x.sha256, 12)));
  select coalesce(jsonb_agg(jsonb_build_object('name', w.full_name, 'title', w.title)), '[]') into buyers from _who_may('procurement.contract.review', dept_for('purchasing'), null, x.submitters) w;
  return jsonb_build_object('allowed', true, 'id', x.id, 'open', n, 'document', doc -> 'id',
    'say', format('%s is in review. K12 Stack found %s to look at.', x.title, _contract_things(n)),
    'next', case when jsonb_array_length(buyers) > 0 then 'Waiting on ' || _who_words(buyers) || '.' else 'Nobody in Purchasing can review it yet. Ask the CFO to name someone.' end);
end $$;

-- ---------------------------------------------------------------- reading the reviews
create or replace function contract_reviews_list() returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); every_one boolean;
begin
  if me is null or coalesce(current_level(), -1) not between 1 and 5 then return jsonb_build_object('allowed', false, 'reason', 'Only district staff see contracts in review.'); end if;
  every_one := person_rank(me, dept_for('purchasing')) >= 1 or person_rank(me, dept_for('accounts_payable')) >= 1 or current_level() = 5 or chief_over(me, dept_for('purchasing'));
  return jsonb_build_object('allowed', true, 'reviewer', _contract_reviewer(me), 'rules', check_authority(me, 'procurement.contract.rules', dept_for('purchasing')) is null, 'required', coalesce(_setting('contract_review_required')::text, 'true') = 'true',
    'reviews', (select coalesce(jsonb_agg(z.j order by z.o, z.at desc), '[]') from (
      select jsonb_strip_nulls(jsonb_build_object('id', x.id, 'title', x.title, 'vendor', v.name, 'type', x.facts ->> 'type', 'amount', (x.facts ->> 'amount')::numeric, 'status', x.status, 'version', x.version,
               'open', case when x.status = 'In review' then _contract_open(x.result) end, 'sent_by', p.full_name, 'sent_at', x.sent_at, 'mine', me = any (x.submitters), 'note', x.decided_note,
               'next', case x.status when 'In review' then case when _contract_reviewer(me, x.submitters) then 'Answer what is open, then clear it.' else 'Purchasing reviews it.' end
                                     when 'Sent back' then case when me = any (x.submitters) then 'Fix what is listed and send the new copy.' else p.full_name || ' fixes it and sends a new copy.' end
                                     when 'Cleared' then 'Send it for signature.' end)) j,
             case x.status when 'In review' then 0 when 'Sent back' then 1 when 'Cleared' then 2 else 3 end o, x.sent_at at
        from contract_reviews x join records v on v.id = x.vendor join people p on p.id = x.sent_by where every_one or me = any (x.submitters)) z));
end $$;

create or replace function contract_review(p_id text) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); x contract_reviews; f jsonb; may boolean; doc documents; mine boolean;
begin
  select * into x from contract_reviews where id = p_id and org_id = current_org();
  mine := me = any (x.submitters);
  if me is null or x.id is null or not (mine or person_rank(me, dept_for('purchasing')) >= 1 or person_rank(me, dept_for('accounts_payable')) >= 1 or current_level() = 5 or chief_over(me, dept_for('purchasing'))) then
    return jsonb_build_object('allowed', false, 'reason', 'That contract is not one you can see. Purchasing and whoever sent it in can.');
  end if;
  f := case when x.status = 'Cleared' then x.result else _contract_marked(x) end;
  may := x.status = 'In review' and _contract_reviewer(me, x.submitters);
  select * into doc from documents where id = x.document;
  return jsonb_strip_nulls(jsonb_build_object('allowed', true, 'id', x.id, 'title', x.title, 'vendor', (select name from records where id = x.vendor), 'facts', x.facts, 'status', x.status, 'version', x.version, 'pages', x.pages,
    'sent_by', (select full_name from people where id = x.sent_by), 'sent_at', x.sent_at, 'mine', mine, 'decided_by', (select full_name from people where id = x.decided_by), 'decided_at', x.decided_at, 'note', x.decided_note,
    'file', jsonb_build_object('id', doc.id, 'path', doc.storage_path, 'ext', x.file_ext, 'sha256', x.sha256), 'history', x.history, 'findings', f, 'open', _contract_open(f),
    'counts', (select jsonb_object_agg(s, n) from (select y ->> 'state' s, count(*) n from jsonb_array_elements(f) y group by 1) z),
    'may', jsonb_build_object('answer', may, 'clear', may and _contract_open(f) = 0, 'send_back', may or (x.status = 'Cleared' and _contract_reviewer(me, x.submitters) and not _contract_out(x.sha256)),
                              'replace', x.status in ('In review', 'Sent back') and (mine or _contract_reviewer(me)), 'withdraw', x.status in ('In review', 'Sent back') and mine,
                              'sign', x.status = 'Cleared' and check_authority(me, 'core.signatures.send', null) is null),
    'why_not', case when x.status = 'In review' and mine then 'You sent this one in, so someone else in Purchasing reviews it.' when x.status = 'In review' and not may then 'Purchasing answers these.' end,
    'about', 'K12 Stack looks for words and compares facts. It supports your counsel and Purchasing and does not replace them. A check marked Found means the words are there, not that they are enough. The words were read on the sender''s own device, so read the file itself before it is cleared.'));
end $$;

-- The checks as they stood when the contract was last sent in, answered or cleared, for a list that shows many at once.
create or replace function contract_review_saved(p_id text) returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce((select x.result from contract_reviews x where x.id = p_id and x.org_id = current_org()
    and (current_person_id() = any (x.submitters) or person_rank(current_person_id(), dept_for('purchasing')) >= 1 or person_rank(current_person_id(), dept_for('accounts_payable')) >= 1
         or current_level() = 5 or chief_over(current_person_id(), dept_for('purchasing')))), '[]') $$;

-- ---------------------------------------------------------------- deciding
create or replace function answer_contract_finding(p_id text, p_finding text, p_answer text, p_note text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); x contract_reviews; a jsonb; f jsonb; note text := nullif(left(trim(p_note), 1000), '');
begin
  select * into x from contract_reviews where id = p_id and org_id = current_org() for update;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'That contract is not in review. Open Contract review and choose it from the list.'); end if;
  a := authorize('procurement.contract.review', dept_for('purchasing'), null, x.submitters);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if x.status <> 'In review' then return jsonb_build_object('allowed', false, 'reason', format('%s is %s, so its answers no longer change. Send it back first if one is wrong.', p_id, lower(x.status))); end if;
  select y into f from jsonb_array_elements(_contract_marked(x)) y where y ->> 'id' = p_finding;
  if f is null then return jsonb_build_object('allowed', false, 'reason', 'That check is not part of this review any more. Open it again.'); end if;
  if f ->> 'state' not in ('Missing', 'Problem', 'A person decides') then return jsonb_build_object('allowed', false, 'reason', 'That check needs no answer. Only a problem, something missing or a question does.'); end if;
  if p_answer is null or p_answer not in ('Confirmed', 'Does not apply', 'Fix it', 'Ask counsel', 'Counsel answered') then return jsonb_build_object('allowed', false, 'reason', 'No answer was chosen. Choose one from the list.'); end if;
  if coalesce((f ->> 'counsel')::boolean, false) and p_answer in ('Confirmed', 'Does not apply') then
    return refuse('procurement.contract.review', 'This is a question of law, so counsel answers it. Choose Ask counsel, or Counsel answered with who answered and what they said.', p_id);
  end if;
  if note is null and (p_answer in ('Does not apply', 'Counsel answered', 'Fix it') or f ->> 'state' <> 'A person decides') and p_answer <> 'Ask counsel' then
    return jsonb_build_object('allowed', false, 'reason', case p_answer when 'Counsel answered' then 'Say who answered, when, and what they said.' when 'Fix it' then 'Say what needs to change. The sender reads this.' when 'Does not apply' then 'Say why it does not apply.' else 'Say what you checked and where it is.' end);
  end if;
  insert into contract_review_answers (review, finding, mark, answer, note, answered_by) values (p_id, p_finding, f ->> 'mark', p_answer, note, me)
    on conflict (review, finding) do update set mark = excluded.mark, answer = excluded.answer, note = excluded.note, answered_by = excluded.answered_by, answered_at = now();
  update contract_reviews set result = _contract_marked(x) where id = p_id returning * into x;
  return a || jsonb_build_object('id', p_id, 'open', _contract_open(x.result));
end $$;

create or replace function clear_contract_review(p_id text, p_note text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); x contract_reviews; a jsonb; f jsonb; n int;
begin
  select * into x from contract_reviews where id = p_id and org_id = current_org() for update;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'That contract is not in review. Open Contract review and choose it from the list.'); end if;
  a := authorize('procurement.contract.review', dept_for('purchasing'), null, x.submitters);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if x.status <> 'In review' then return jsonb_build_object('allowed', false, 'reason', format('%s is already %s. Open it to see who has it now.', p_id, lower(x.status))); end if;
  if x.file_ext <> 'pdf' then return refuse('procurement.contract.review', 'What is signed is a PDF. Save the final copy as a PDF, replace the file here, and clear that one.', p_id); end if;
  f := _contract_marked(x); n := _contract_open(f);
  if n > 0 then
    return refuse('procurement.contract.review', format('%s still open: %s. Answer each one first.', initcap(left(_contract_things(n), 1)) || substr(_contract_things(n), 2) || case when n = 1 then ' is' else ' are' end,
      (select string_agg(y ->> 'name', ', ') from (select y from jsonb_array_elements(f) y where (y ->> 'open')::boolean limit 5) z)), p_id);
  end if;
  update contract_reviews set status = 'Cleared', decided_by = me, decided_at = now(), decided_note = nullif(left(trim(p_note), 1000), ''), result = f,
         history = history || jsonb_build_array(jsonb_build_object('what', 'Cleared for signature', 'by', (select full_name from people where id = me), 'at', now())) where id = p_id;
  perform notify(who, 'procurement.contract_review_answer', jsonb_build_object('title', x.title, 'vendor', (select name from records where id = x.vendor), 'status', 'cleared for signature')) from unnest(x.submitters) who;
  return a || jsonb_build_object('id', p_id, 'status', 'Cleared', 'say', format('%s is cleared. This exact file can be sent for signature.', x.title));
end $$;

-- Is this file already with the people who sign?
create or replace function _contract_out(p_sha text) returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from sig_envelopes where org_id = current_org() and file_sha256 = p_sha and status in ('Sent', 'Completed') and not sample) $$;
revoke all on function _contract_out(text) from public, anon, authenticated;

-- Sends one back with the reason. One that was cleared by mistake comes back the same way, until it is out for signature.
create or replace function send_back_contract(p_id text, p_note text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); x contract_reviews; a jsonb;
begin
  select * into x from contract_reviews where id = p_id and org_id = current_org() for update;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'That contract is not in review. Open Contract review and choose it from the list.'); end if;
  a := authorize('procurement.contract.review', dept_for('purchasing'), null, x.submitters);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if x.status not in ('In review', 'Cleared') then return jsonb_build_object('allowed', false, 'reason', format('%s is already %s. Open it to see who has it now.', p_id, lower(x.status))); end if;
  if x.status = 'Cleared' and _contract_out(x.sha256) then return refuse('procurement.contract.review', 'This file is already out for signature or signed. Void that envelope in Signatures first.', p_id); end if;
  if nullif(trim(p_note), '') is null then return jsonb_build_object('allowed', false, 'reason', 'Say what needs to change. The sender reads this.'); end if;
  update contract_reviews set status = 'Sent back', decided_by = me, decided_at = now(), decided_note = left(trim(p_note), 1000),
         history = history || jsonb_build_array(jsonb_build_object('what', 'Sent back', 'by', (select full_name from people where id = me), 'at', now(), 'note', left(trim(p_note), 1000))) where id = p_id;
  perform notify(who, 'procurement.contract_review_answer', jsonb_build_object('title', x.title, 'vendor', (select name from records where id = x.vendor), 'status', 'sent back to fix')) from unnest(x.submitters) who;
  return a || jsonb_build_object('id', p_id, 'status', 'Sent back', 'say', format('%s went back to %s.', x.title, (select full_name from people where id = x.sent_by)));
end $$;

create or replace function withdraw_contract_review(p_id text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); x contract_reviews;
begin
  select * into x from contract_reviews where id = p_id and org_id = current_org() for update;
  if me is null or not found or not me = any (x.submitters) then return jsonb_build_object('allowed', false, 'reason', 'Only the person who sent a contract in can take it back.'); end if;
  if x.status not in ('In review', 'Sent back') then return jsonb_build_object('allowed', false, 'reason', format('%s is %s.', p_id, lower(x.status))); end if;
  update contract_reviews set status = 'Withdrawn', decided_by = me, decided_at = now(),
         history = history || jsonb_build_array(jsonb_build_object('what', 'Taken back', 'by', (select full_name from people where id = me), 'at', now())) where id = p_id;
  perform write_audit('procurement.contract.withdraw', 'Allowed', p_id);
  return jsonb_build_object('allowed', true, 'id', p_id, 'status', 'Withdrawn');
end $$;

-- ---------------------------------------------------------------- the district's own rules
create or replace function contract_rules_list() returns jsonb
language sql stable security definer set search_path = public as $$
  select case when current_person_id() is null or coalesce(current_level(), -1) not between 1 and 5 then jsonb_build_object('allowed', false, 'reason', 'Only district staff see the contract rules.')
  else jsonb_build_object('allowed', true, 'may', check_authority(current_person_id(), 'procurement.contract.rules', dept_for('purchasing')) is null, 'types', _contract_types(),
    'rules', (select jsonb_agg(jsonb_strip_nulls(jsonb_build_object('id', id, 'area', area, 'name', name, 'says', says, 'cite', cite, 'source', source, 'read_on', read_on, 'standing', standing, 'counsel', case when counsel then true end, 'note', note)) order by sort) from contract_rules),
    'local', (select coalesce(jsonb_agg(jsonb_strip_nulls(jsonb_build_object('id', r.id, 'title', r.title, 'asks', r.asks, 'policy', r.policy, 'min_amount', r.min_amount, 'types', r.types, 'phrases', r.phrases, 'fix', r.fix, 'status', r.status,
                'entered_by', e.full_name, 'mine', r.entered_by = current_person_id(), 'replaces', r.replaces, 'retire_by', (select full_name from people where id = r.retire_by), 'retire_mine', case when r.retire_by = current_person_id() then true end, 'confirmed_by', c.full_name, 'confirmed_at', r.confirmed_at)) order by r.status = 'Retired', r.title), '[]')
                from contract_local_rules r join people e on e.id = r.entered_by left join people c on c.id = r.confirmed_by)) end
$$;

-- p_fields: {id, title, asks, policy, min_amount, types, phrases, fix}. A change to a confirmed rule waits beside it: the
-- confirmed one stays in force until someone else confirms the change.
create or replace function save_contract_local_rule(p_fields jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('procurement.contract.rules', dept_for('purchasing')); rid uuid := nullif(p_fields ->> 'id', '')::uuid; t text[]; ph text[]; n numeric; was contract_local_rules; swap uuid;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if length(trim(coalesce(p_fields ->> 'title', ''))) not between 3 and 120 then return jsonb_build_object('allowed', false, 'reason', 'Give the rule a short name. Use 3 to 120 letters.'); end if;
  if length(trim(coalesce(p_fields ->> 'asks', ''))) not between 3 and 600 then return jsonb_build_object('allowed', false, 'reason', 'Say what the rule asks. One sentence is enough.'); end if;
  if length(trim(coalesce(p_fields ->> 'policy', ''))) not between 2 and 160 then return jsonb_build_object('allowed', false, 'reason', 'Say where the rule is written down. A policy code like CH(LOCAL) or a section of the purchasing manual works.'); end if;
  t := array(select jsonb_array_elements_text(case when jsonb_typeof(p_fields -> 'types') = 'array' then p_fields -> 'types' else '[]' end));
  if not t <@ _contract_types() then return jsonb_build_object('allowed', false, 'reason', 'One of those kinds of contract is not on the list. Choose from the list, or leave it blank for every kind.'); end if;
  ph := array(select left(trim(z), 200) from jsonb_array_elements_text(case when jsonb_typeof(p_fields -> 'phrases') = 'array' then p_fields -> 'phrases' else '[]' end) z where trim(z) <> '');
  begin n := coalesce(nullif(p_fields ->> 'min_amount', '')::numeric, 0); exception when others then return jsonb_build_object('allowed', false, 'reason', 'The amount is not a number. Enter dollars, or leave it blank.'); end;
  if n < 0 or n >= 1000000000000 then return jsonb_build_object('allowed', false, 'reason', 'The amount is zero or more. Leave it blank for every amount.'); end if;
  -- The same name is the same rule, so loading the file twice does not make two.
  if rid is null then select id into rid from contract_local_rules where lower(title) = lower(trim(p_fields ->> 'title')) and status <> 'Retired' order by status = 'Not confirmed' desc limit 1; end if;
  if rid is not null then
    select * into was from contract_local_rules where id = rid and org_id = current_org() and status <> 'Retired' for update;
    if not found then return jsonb_build_object('allowed', false, 'reason', 'That rule is not on the list. Open the rules again, because someone may have taken it out.'); end if;
    if was.status = 'Confirmed' then
      if (was.title, was.asks, was.policy, was.min_amount, was.types, was.phrases, coalesce(was.fix, '')) is not distinct from (trim(p_fields ->> 'title'), trim(p_fields ->> 'asks'), trim(p_fields ->> 'policy'), n, t, ph, coalesce(trim(p_fields ->> 'fix'), '')) then
        return a || jsonb_build_object('id', rid, 'status', 'Confirmed', 'next', 'Nothing changed, so it stays confirmed.');
      end if;
      swap := rid; select id into rid from contract_local_rules where replaces = swap and status = 'Not confirmed';
    end if;
  end if;
  if rid is null then
    insert into contract_local_rules (title, asks, policy, min_amount, types, phrases, fix, entered_by, replaces)
      values (trim(p_fields ->> 'title'), trim(p_fields ->> 'asks'), trim(p_fields ->> 'policy'), n, t, ph, nullif(trim(p_fields ->> 'fix'), ''), current_person_id(), swap) returning id into rid;
  else
    update contract_local_rules set title = trim(p_fields ->> 'title'), asks = trim(p_fields ->> 'asks'), policy = trim(p_fields ->> 'policy'), min_amount = n, types = t, phrases = ph, fix = nullif(trim(p_fields ->> 'fix'), ''),
           status = 'Not confirmed', entered_by = current_person_id(), entered_at = now(), confirmed_by = null, confirmed_at = null where id = rid;
  end if;
  return a || jsonb_build_object('id', rid, 'status', 'Not confirmed', 'next', case when exists (select 1 from contract_local_rules where id = rid and replaces is not null)
    then 'Someone else confirms the change against the adopted policy. Until then reviews use the rule as it was.' else 'Someone else confirms it against the adopted policy. Until then reviews show it as not confirmed.' end);
end $$;

create or replace function confirm_contract_local_rule(p_id uuid, p_decision text default 'Confirmed') returns jsonb
language plpgsql security definer set search_path = public as $$
declare r contract_local_rules; a jsonb;
begin
  select * into r from contract_local_rules where id = p_id and org_id = current_org() for update;
  if not found or r.status = 'Retired' then return jsonb_build_object('allowed', false, 'reason', 'That rule is not on the list. Open the rules again, because someone may have taken it out.'); end if;
  if p_decision is null or p_decision not in ('Confirmed', 'Retired') then return jsonb_build_object('allowed', false, 'reason', 'Choose what to do with the rule. Confirm it, or take it out.'); end if;
  a := authorize('procurement.contract.rules', dept_for('purchasing'), null, case when p_decision = 'Confirmed' then array[r.entered_by] else '{}' end);
  if not (a ->> 'allowed')::boolean then return a; end if;
  -- Taking a confirmed rule out takes two people, as putting it in did.
  if p_decision = 'Retired' and r.status = 'Confirmed' and coalesce(r.retire_by, current_person_id()) = current_person_id() then
    update contract_local_rules set retire_by = current_person_id() where id = p_id;
    return a || jsonb_build_object('id', p_id, 'status', 'Confirmed', 'next', 'Someone else agrees before it comes out. Until then reviews still check it.');
  end if;
  if p_decision = 'Confirmed' and r.replaces is not null then update contract_local_rules set status = 'Retired' where id = r.replaces; end if;
  update contract_local_rules set status = p_decision, confirmed_by = case when p_decision = 'Confirmed' then current_person_id() else confirmed_by end, confirmed_at = case when p_decision = 'Confirmed' then now() else confirmed_at end where id = p_id;
  return a || jsonb_build_object('id', p_id, 'status', p_decision, 'next', case p_decision when 'Confirmed' then 'Confirmed. Reviews check it now.' else 'It is off the list.' end);
end $$;

-- ---------------------------------------------------------------- only a cleared file goes out for signature
create or replace function _contract_gate(p_envelope sig_envelopes) returns text
language plpgsql stable security definer set search_path = public as $$
declare x contract_reviews; -- Anything Purchasing or Construction sends is taken for a contract, however its kind is spelled, except a change order.
  is_contract boolean := lower(trim(coalesce(p_envelope.source_stack, ''))) in ('procurement', 'capital') and regexp_replace(lower(trim(coalesce(p_envelope.source_kind, ''))), '[^a-z]+', '_', 'g') <> 'change_order';
begin
  if coalesce(_setting('contract_review_required')::text, 'true') <> 'true' or p_envelope.sample then return null; end if;
  if exists (select 1 from contract_reviews where org_id = p_envelope.org_id and sha256 = p_envelope.file_sha256 and status = 'Cleared') then return null; end if;
  -- A file waiting in review does not go out by another door.
  select * into x from contract_reviews where org_id = p_envelope.org_id and sha256 = p_envelope.file_sha256 order by sent_at desc limit 1;
  if x.id is not null then return format('%s is %s in Contract review. It can be sent for signature once Purchasing clears it.', x.id, lower(x.status)); end if;
  if is_contract then return 'Contract review has not cleared this file. Send it in for review first. Only the exact file Purchasing cleared can be signed.'; end if;
  return null;
end $$;
revoke all on function _contract_gate(sig_envelopes) from public, anon, authenticated;

do $do$
declare def text := pg_get_functiondef('signature_send(uuid)'::regprocedure); was text := $s$  if not exists (select 1 from sig_recipients where envelope = e.id and role = 'Signer') then$s$;
begin
  if position(was in def) = 0 then raise exception '0311: signature_send is not the function this migration expects'; end if;
  execute replace(def, was, $s$  bad := _contract_gate(e);
  if bad is not null then return refuse('core.signatures.send', bad); end if;
$s$ || was);
end $do$;

-- ---------------------------------------------------------------- on people's lists
create or replace function procurement_contract_review_todo(p_args jsonb) returns table (key text, title text, detail text, due date, link text)
language sql stable security definer set search_path = public as $$
  select 'Contract:' || x.id, 'Review a contract: ' || x.title, concat_ws(' · ', v.name, money_text((x.facts ->> 'amount')::numeric), 'Sent by ' || p.full_name),
         greatest(x.sent_at::date + 5, least((x.facts ->> 'starts')::date - 1, x.sent_at::date + 10)), '#/business_office/contract-review?r=' || x.id
    from contract_reviews x join records v on v.id = x.vendor join people p on p.id = x.sent_by
   where x.org_id = current_org() and x.status = 'In review' and _contract_reviewer(current_person_id(), x.submitters)
  union all
  select 'ContractFix:' || x.id, 'Fix a contract: ' || x.title, concat_ws(' · ', v.name, left(x.decided_note, 120)), x.decided_at::date + 5, '#/business_office/contract-review?r=' || x.id
    from contract_reviews x join records v on v.id = x.vendor where x.org_id = current_org() and x.status = 'Sent back' and current_person_id() = any (x.submitters)
$$;
revoke all on function procurement_contract_review_todo(jsonb) from public, anon, authenticated;
select _register_provider('todo', 'procurement.contract_review', 'procurement', 'procurement_contract_review_todo(jsonb)', 'Contracts to review');

create or replace function procurement_contract_review_review(p_args jsonb) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare k text := p_args ->> 'key'; x contract_reviews; f jsonb; reasons jsonb; rec jsonb;
begin
  if split_part(k, ':', 1) not in ('Contract', 'ContractFix') then return null; end if;
  select * into x from contract_reviews where id = split_part(k, ':', 2) and org_id = current_org();
  if not found or not (current_person_id() = any (x.submitters) or _contract_reviewer(current_person_id(), x.submitters)) then return null; end if;
  f := _contract_marked(x);
  select jsonb_agg(jsonb_strip_nulls(jsonb_build_object('name', y ->> 'name', 'text', y ->> 'says', 'fix', y ->> 'fix', 'ok', case when (y ->> 'open')::boolean and y ->> 'state' <> 'A person decides' then false when coalesce((y ->> 'open')::boolean, false) then null else true end))
                   || case when coalesce((y ->> 'open')::boolean, false) and y ->> 'state' = 'A person decides' then '{"ok": null}'::jsonb else '{}'::jsonb end order by o) into reasons
    from jsonb_array_elements(f) with ordinality t(y, o) where y ->> 'state' <> 'Does not apply' and y ->> 'state' <> 'Not confirmed';
  rec := _review_rec(coalesce(reasons, '[]'), 'Clear it for signature', 'Decide what is open', 'Do not send it for signature yet');
  return jsonb_build_object('facts', jsonb_build_array(jsonb_build_array('Contract', x.title), jsonb_build_array('Vendor', (select name from records where id = x.vendor)), jsonb_build_array('Amount', money_text((x.facts ->> 'amount')::numeric)),
      jsonb_build_array('Term', to_char((x.facts ->> 'starts')::date, 'FMMon FMDD, YYYY') || ' to ' || to_char((x.facts ->> 'ends')::date, 'FMMon FMDD, YYYY')), jsonb_build_array('Sent by', (select full_name from people where id = x.sent_by)),
      jsonb_build_array('Where', 'Answers and the decision are on the website, in Contract review.')),
    'rec', rec || jsonb_build_object('recommend', case when rec ->> 'tone' = 'ok' then 'approve' else 'hold' end));
end $$;
revoke all on function procurement_contract_review_review(jsonb) from public, anon, authenticated;
select _register_provider('review', 'procurement.contract_review', 'procurement', 'procurement_contract_review_review(jsonb)', 'A contract in review');

-- ---------------------------------------------------------------- on the phone, to read (0297)
insert into app_menu_screens (stack, screen, needs) values
  ('business_office', 'Contract review', array[]::text[]);
select _register_app_screen('business_office', 'Contract review', 'Business and Finance', 'Contract review', 'checkmark.seal', '_app_menu_may(text,text)', 75);
do $do$
declare def text; was text;
begin
  def := pg_get_functiondef('business_app_gate(text)'::regprocedure); was := $s$'Purchase orders', 'Contracts', 'Procurements'$s$;
  if position(was in def) = 0 then raise exception '0311: business_app_gate is not the function this migration expects'; end if;
  execute replace(def, was, $s$'Purchase orders', 'Contracts', 'Contract review', 'Procurements'$s$);
  def := pg_get_functiondef('business_app_screen(text)'::regprocedure); was := $s$  elsif p_screen = 'Procurements' then$s$;
  if position(was in def) = 0 then raise exception '0311: business_app_screen is not the function this migration expects'; end if;
  execute replace(def, was, $s$  elsif p_screen = 'Contract review' then
    intro := 'Contracts checked before anyone signs them: blanks and mismatches, purchasing rules, Texas law, federal money and your district''s own rules. It supports your counsel and Purchasing and does not replace them.';
    nxt := 'Send a contract in from the phone with Send a document. Purchasing answers and clears it on the K12 Stack website.';
    j := contract_reviews_list();
    if not coalesce((j ->> 'allowed')::boolean, false) then return j; end if;
    j := j -> 'reviews';
    tiles := jsonb_build_array(
      jsonb_build_object('label', 'In review', 'value', (select count(*) from jsonb_array_elements(j) y where y ->> 'status' = 'In review')::text),
      jsonb_build_object('label', 'Sent back', 'value', (select count(*) from jsonb_array_elements(j) y where y ->> 'status' = 'Sent back')::text, 'tone', case when exists (select 1 from jsonb_array_elements(j) y where y ->> 'status' = 'Sent back') then 'warn' else '' end),
      jsonb_build_object('label', 'Cleared', 'value', (select count(*) from jsonb_array_elements(j) y where y ->> 'status' = 'Cleared')::text));
    sections := jsonb_build_array(jsonb_build_object('title', 'Contracts', 'empty', 'No contracts in review. Send one in from the phone or the website.',
      'rows', coalesce((select jsonb_agg(jsonb_strip_nulls(jsonb_build_object('id', y ->> 'id', 'title', y ->> 'title', 'detail', concat_ws(' · ', y ->> 'vendor', y ->> 'type'), 'value', business_app_money((y ->> 'amount')::numeric),
          'status', y ->> 'status', 'tone', case y ->> 'status' when 'Cleared' then 'ok' when 'Sent back' then 'bad' when 'In review' then 'warn' else '' end, 'next', y ->> 'next',
          'facts', jsonb_build_array(jsonb_build_array('Sent by', y ->> 'sent_by'), jsonb_build_array('Left to decide', coalesce(y ->> 'open', '0')), jsonb_build_array('Note', y ->> 'note')),
          'lines', (select jsonb_agg(jsonb_strip_nulls(jsonb_build_object('title', f ->> 'name', 'detail', concat_ws(' ', f ->> 'says', '(' || (f ->> 'cite') || ')'), 'value', coalesce(f ->> 'answer', f ->> 'state'))))
                      from jsonb_array_elements(contract_review_saved(y ->> 'id')) f where f ->> 'state' <> 'Does not apply'))) order by ord)
        from jsonb_array_elements(j) with ordinality q(y, ord)), '[]')));

$s$ || was);
end $do$;

-- ---------------------------------------------------------------- loading the district's rules in bulk
do $$ declare d text; begin
  d := pg_get_functiondef('_import_row'::regproc);
  if position($x$  when 'account_codes' then$x$ in d) = 0 then raise exception '0311: _import_row is not the function this migration expects'; end if;
  d := replace(d, $x$  when 'account_codes' then$x$, $x$  when 'contract_rules' then
    perform _ok(save_contract_local_rule(jsonb_build_object('title', _cell(r,'title'), 'asks', _cell(r,'asks'), 'policy', _cell(r,'policy'), 'min_amount', _cell(r,'min_amount'),
      'types', (select coalesce(jsonb_agg(trim(z)), '[]') from unnest(string_to_array(_cell(r,'types'), ';')) z where trim(z) <> ''),
      'phrases', (select coalesce(jsonb_agg(trim(z)), '[]') from unnest(string_to_array(_cell(r,'phrases'), ';')) z where trim(z) <> ''), 'fix', _cell(r,'fix'))));
    return 'Saved ' || _cell(r,'title') || ', to be confirmed';
  when 'account_codes' then$x$);
  execute d;
end $$;
insert into app_stack_imports (stack, kind) values ('business_office', 'contract_rules');
insert into import_kinds (kind, title, description, who, columns, sort) values
  ('contract_rules', 'District contract rules', 'What the district''s own policy or purchasing manual asks of a contract, beyond state and federal law. Each loaded rule waits for someone else in Purchasing to confirm it against the adopted policy; until then a review shows it as not confirmed. A rule with the same title replaces the one on file.', 'Purchasing (Manager and above)', '[{"name": "title", "required": true, "type": "text", "help": "A short name for the rule.", "example": "Badge on campus"}, {"name": "asks", "required": true, "type": "text", "help": "What the rule asks, in a sentence.", "example": "Contractors wear a district badge on campus."}, {"name": "policy", "required": true, "type": "text", "help": "Where the district wrote it down.", "example": "CV(LOCAL)"}, {"name": "min_amount", "required": false, "type": "number", "help": "The rule starts at this amount. Blank means every amount.", "example": "0"}, {"name": "types", "required": false, "type": "text", "help": "Kinds of contract, separated by semicolons: Goods; Services; Professional services; Construction or repair; Technology; Interlocal agreement; Lease or rental; Other. Blank means every kind.", "example": "Services; Construction or repair"}, {"name": "phrases", "required": false, "type": "text", "help": "Words the contract must contain, separated by semicolons. Blank means a person answers.", "example": "district badge"}, {"name": "fix", "required": false, "type": "text", "help": "What to do when it is missing.", "example": "Add the badge clause from the purchasing manual."}]'::jsonb, 86)
on conflict (kind) do update set title = excluded.title, description = excluded.description,
  who = excluded.who, columns = excluded.columns, sort = excluded.sort;

grant execute on function contract_review_form(text, text, text), submit_contract_review(jsonb, jsonb, text, jsonb, text), contract_reviews_list(), contract_review(text), contract_review_saved(text), answer_contract_finding(text, text, text, text),
  clear_contract_review(text, text), send_back_contract(text, text), withdraw_contract_review(text), contract_rules_list(), save_contract_local_rule(jsonb), confirm_contract_local_rule(uuid, text) to authenticated;
revoke execute on function contract_review_form(text, text, text), submit_contract_review(jsonb, jsonb, text, jsonb, text), contract_reviews_list(), contract_review(text), contract_review_saved(text), answer_contract_finding(text, text, text, text),
  clear_contract_review(text, text), send_back_contract(text, text), withdraw_contract_review(text), contract_rules_list(), save_contract_local_rule(jsonb), confirm_contract_local_rule(uuid, text) from public, anon;

select _hand_functions_to_app();
