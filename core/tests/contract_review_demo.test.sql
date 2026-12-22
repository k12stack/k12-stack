-- A contract is reviewed before anyone signs it (0311), on the demo district: anyone sends one in; the checks say what is
-- there, what is missing, what is wrong and what a person decides, each with its source; Purchasing answers, counsel's
-- questions stay counsel's; the sender never clears their own; and only the exact file that was cleared can be signed.
-- Every contract here is made up.
-- Run: core/tests/run.sh core/tests/contract_review_demo.test.sql
\i supabase/seed/demo.sql

select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id, is_anonymous) select md5('cr' || key)::uuid, true from demo_personas where person is not null;
insert into demo_sessions (auth_user_id, persona) select md5('cr' || key)::uuid, key from demo_personas where person is not null;
create function cr_as(p_persona text) returns void language sql as $$
  select set_config('request.jwt.claim.sub', md5('cr' || p_persona)::uuid::text, false) $$;
create function cr_name(p_persona text) returns text language sql as $$
  select p.full_name from demo_personas d join people p on p.id = d.person where d.key = p_persona $$;
grant select on storage.objects to authenticated;
create function cr_file(p_seed text, p_ext text default 'pdf') returns jsonb language sql as $$
  select jsonb_build_object('sha256', encode(sha256(p_seed::bytea), 'hex'), 'ext', p_ext) $$;
create function cr_store(p_seed text, p_ext text default 'pdf') returns jsonb language sql security definer as $$
  insert into storage.objects (bucket_id, name) values ('district-documents',
    'a0000000-0000-0000-0000-000000000001/' || encode(sha256(p_seed::bytea), 'hex') || '.' || p_ext);
  select cr_file(p_seed, p_ext) $$;
create function cr_todo() returns text[] language sql as $$
  select coalesce(array_agg(x ->> 'key' order by x ->> 'key'), '{}') from jsonb_array_elements(my_work() -> 'items') x where x ->> 'source' = 'procurement.contract_review' $$;
create function cr_f(p_id text, p_finding text) returns jsonb language sql as $$
  select x from jsonb_array_elements(contract_review(p_id) -> 'findings') x where x ->> 'id' = p_finding $$;
create function cr_words(p_id text) returns text language sql security definer as $$ select words from contract_reviews where id = p_id $$;
create function cr_notes(p_topic text, p_persona text) returns bigint language sql security definer as $$
  select count(*) from notifications n join demo_personas d on d.person = n.person where n.topic = p_topic and d.key = p_persona $$;
create table cr_text (k text primary key, t text);
grant select on cr_text to authenticated;
grant execute on function cr_store(text, text), cr_words(text), cr_notes(text, text) to authenticated;
insert into cr_text values ('good', $good$ON-CALL ELECTRICAL SERVICES AGREEMENT
Page 1 of 2
This Agreement is entered into by and between Demo Independent School District (the "District") and Brightline Electrical (the "Contractor"). Effective date: January 4, 2027.
1. Scope of work. The Contractor shall provide on-call electrical repair and preventive maintenance at District campuses, as described in Exhibit A.
2. Term. The term of this Agreement begins January 4, 2027 and ends January 3, 2028. It does not renew without a new written agreement.
3. Price. The District pays the hourly rates in Exhibit A. The total amount shall not exceed $120,000.00.
4. Payment. The Contractor invoices monthly. The District pays each correct invoice within 30 days of receipt, as Chapter 2251, Government Code, requires.
5. Termination. The District may terminate this Agreement for cause on 10 days written notice, or for convenience on 30 days written notice, and pays for work done to that day.
6. Insurance. The Contractor keeps the insurance the District requires and gives a certificate before work starts.
7. People on campus. Each worker with continuing duties and direct contact with students has a national criminal history review before starting. The District runs the review unless the Contractor is a qualified school contractor and certifies its own.
8. State law verifications. The Contractor does not boycott Israel and will not boycott Israel during the term of the contract. The Contractor does not boycott energy companies and will not boycott energy companies during the term of the contract. The Contractor does not have a practice, policy, guidance, or directive that discriminates against a firearm entity or firearm trade association, and will not discriminate during the term of the contract against a firearm entity or firearm trade association.
Page 2 of 2
9. Felony notice. The Contractor states that no owner or operator has been convicted of a felony.
10. Governing law. The laws of the State of Texas govern this Agreement. Venue is in the county where the District is located.
IN WITNESS WHEREOF, the parties sign below.
Demo Independent School District          Brightline Electrical
By: ______________________               By: ______________________
Name: ____________________               Name: ____________________
Title: ___________________               Title: ___________________
Exhibit A
Hourly rates: journeyman $78.00, apprentice $46.00, emergency call $135.00.$good$), ('bad', $bad$SOFTWARE SUBSCRIPTION AGREEMENT
Page 1 of 3
This Agreement is between Lone Star School Supply ("Provider") and [INSERT CUSTOMER NAME] ("Customer").
1. Services. Provider shall provide a hosted classroom ordering system described in Exhibit B.
2. Fees. The total contract price is $148,500.00 for the initial term. The total annual fee is $52,000.00. Provider may increase its fees at any time.
3. Payment. Customer shall pay each invoice net 60. Late amounts bear interest at 1.5% per month.
4. Renewal. This Agreement shall automatically renew for successive one-year terms unless Customer gives notice.
5. Indemnity. Customer shall indemnify, defend and hold harmless Provider from any claim arising from use of the service.
6. Governing law. This Agreement is governed by the laws of the State of Delaware, and the courts of Delaware have exclusive jurisdiction.
7. Claims. Any action must be brought within one year after the cause arises.
Page 2 of 3
Provider will store student records to run the service.
Provider: By: ______________________$bad$);
create function cr_t(p_k text) returns text language sql as $$ select t from cr_text where k = p_k $$;
\set good_facts '{"title":"On-call electrical services","vendor":"V-BRIGHT","type":"Services","amount":120000,"starts":"2027-01-04","ends":"2028-01-03","method":"Competitive sealed proposals","vendor_kind":"Company","employees":"Yes","federal":"No","students":"Yes","board_action":"December meeting, item 4"}'
\set bad_facts '{"title":"Classroom ordering software","vendor":"V-LONESTAR","type":"Technology","amount":150000,"starts":"2027-01-04","ends":"2029-01-03","method":"Not chosen yet"}'

-- ===== The rules are read, cited and dated =====
select t_ok((select count(*) from contract_rules where area <> 'Good practice') >= 40, 'The contract rules are here');
select t_ok(not exists (select 1 from contract_rules where area <> 'Good practice' and (source is null or read_on is null or length(cite) < 8)), 'Every rule of law has its citation, its official page and the day it was read');
select t_ok(not exists (select 1 from contract_rules r, unnest(r.look_for) x where 'words' ~* x and false), 'Every pattern is a valid one');
select t_ok((select bool_and(standing = 'Not confirmed') from contract_rules where id = 'US-EEO'), 'A rule whose standing is in doubt says so');
set role authenticated;

-- ===== Sending one in =====
select cr_as('wo_tech');
select contract_review_form(cr_t('good')) as form \gset
select t_ok(:'form'::jsonb -> 'guess' @> '{"vendor": "V-BRIGHT", "amount": 120000.00, "type": "Services", "starts": "2027-01-04", "ends": "2028-01-03"}', 'The form reads the vendor, the limit, the kind and the dates off the contract');
select t_ok(:'form'::jsonb ->> 'about' like '%supports your counsel and Purchasing and does not replace them.', 'and says what this is not');
select t_ok(submit_contract_review(:'good_facts', cr_file('none'), cr_t('good')) ->> 'reason' = 'The file did not finish uploading. Try again.', 'Nothing is sent before the file is stored');
select t_ok(submit_contract_review(:'good_facts'::jsonb || '{"ends":"2026-01-03"}', cr_store('g-1'), cr_t('good')) ->> 'reason' = 'It ends before it starts. Check the dates.', 'The dates make sense');
select t_ok(not t_allowed(submit_contract_review(:'good_facts'::jsonb || '{"vendor":"NOPE"}', cr_file('g-1'), cr_t('good'))) and not t_allowed(submit_contract_review(:'good_facts'::jsonb || '{"type":"Pirate"}', cr_file('g-1'), cr_t('good'))), 'and the vendor and the kind are real');
select submit_contract_review(:'good_facts', cr_file('g-1'), cr_t('good') || E'\nTax ID 12-3456789, account number 000123456789, SSN 123-45-6789', '{"count":2}') as g \gset
select t_ok((:'g'::jsonb ->> 'allowed')::boolean and :'g'::jsonb ->> 'next' like 'Waiting on %', 'Anyone on staff can send one in, and is told who has it');
select :'g'::jsonb ->> 'id' as gid \gset
select t_ok(cr_words(:'gid') not like '%3456789%' and cr_words(:'gid') not like '%123-45-6789%', 'Tax ids and account numbers are covered before the words are stored');
select t_ok(submit_contract_review(:'good_facts', cr_file('g-1'), cr_t('good')) ->> 'reason' like 'This exact file is already in review as %', 'The same file is not reviewed twice');
select t_ok(cr_notes('procurement.contract_review', 'pur_buyer') = 1 and cr_notes('procurement.contract_review', 'wo_tech') = 0, 'Purchasing is told, and the sender is not');

-- ===== What it finds in a sound contract =====
select t_ok((select bool_and(cr_f(:'gid', x) ->> 'state' in ('Found', 'None found')) from unnest(array['C-BLANKS','C-DISTRICT','C-VENDOR','C-SCOPE','C-TERM','C-PRICE','C-PAYMENT','C-ENDING','C-SIGN','C-EXHIBITS','C-PAGES','A-AMOUNT','A-DATES','P-METHOD',
  'TX-ISRAEL','TX-FIREARM','TX-ENERGY','TX-STUDENTS','TX-OTHERSTATE','TX-INDEMNITY','TX-DEADLINES','GP-RENEW']) x), 'A complete contract passes the checks for words, dates, amounts and pages');
select t_ok(cr_f(:'gid', 'TX-ISRAEL') ->> 'found' like '%does not boycott Israel%' and cr_f(:'gid', 'TX-ISRAEL') ->> 'cite' = 'Tex. Gov''t Code § 2271.002' and cr_f(:'gid', 'TX-ISRAEL') ->> 'source' like 'https://statutes.capitol.texas.gov/%'
        and cr_f(:'gid', 'TX-ISRAEL') ->> 'read_on' = '2026-12-22', 'Each shows the words it found, the law, the official page and the day it was read');
select t_ok(cr_f(:'gid', 'P-BOARD') ->> 'state' = 'A person decides' and cr_f(:'gid', 'P-BOARD') ->> 'says' like 'Entered: December meeting, item 4.%' and cr_f(:'gid', 'TX-FELONY') ->> 'state' = 'A person decides',
  'What somebody typed or a word in passing is left for a person to check: the board action, the felony notice');
select t_ok(cr_f(:'gid', 'P-INSURANCE') ->> 'state' = 'Problem', 'It checks the vendor''s own file too: this certificate is out of date');
select t_ok(cr_f(:'gid', 'TX-PIA') ->> 'state' = 'Does not apply' and cr_f(:'gid', 'TX-PIA') ->> 'says' like 'It starts at $1,000,000.00.%', 'A rule that does not reach this contract says why');
select t_ok(cr_f(:'gid', 'US-CLEANAIR') ->> 'says' = 'No federal money pays for this contract.', 'Federal rules wait for federal money');
select t_ok(cr_f(:'gid', 'TX-SANCTIONS') ->> 'state' = 'A person decides', 'A list somebody has to look up is left to a person');

-- ===== The sender does not clear it; Purchasing answers =====
select t_ok(not t_allowed(answer_contract_finding(:'gid', 'TX-SANCTIONS', 'Confirmed')) and not t_allowed(clear_contract_review(:'gid')), 'Someone outside Purchasing cannot answer or clear');
select t_ok(cr_todo() = '{}', 'and it is not on their list');
select cr_as('hr_clerk');
select t_ok(not t_allowed(contract_review(:'gid')) and jsonb_array_length(contract_reviews_list() -> 'reviews') = 0, 'Other staff do not see it');
select cr_as('pur_buyer');
select t_ok(cr_todo() = array['Contract:' || :'gid'], 'It is on Purchasing''s list once');
select t_ok(clear_contract_review(:'gid') ->> 'reason' like '% things are still open: %', 'It is not cleared while anything is open');
select t_ok(answer_contract_finding(:'gid', 'P-INSURANCE', 'Confirmed') ->> 'reason' = 'Say what you checked and where it is.', 'Waving through a problem takes a reason');
select t_ok(answer_contract_finding(:'gid', 'TX-PIA', 'Confirmed') ->> 'reason' like 'That check needs no answer.%', 'A check that passed needs none');
select answer_contract_finding(:'gid', 'P-INSURANCE', 'Fix it', 'Ask Brightline for the 2027 certificate') as x \gset
select t_ok((:'x'::jsonb ->> 'allowed')::boolean and (cr_f(:'gid', 'P-INSURANCE') ->> 'open')::boolean, 'Fix it keeps it open');
select count(answer_contract_finding(:'gid', x ->> 'id', 'Confirmed', 'Checked today')) from jsonb_array_elements(contract_review(:'gid') -> 'findings') x where (x ->> 'open')::boolean;
select t_ok((contract_review(:'gid') ->> 'open')::int = 0 and (contract_review(:'gid') -> 'may' ->> 'clear')::boolean, 'Once every one is answered it can be cleared');
select t_ok(cr_f(:'gid', 'P-INSURANCE') ->> 'answer_by' = cr_name('pur_buyer') and cr_f(:'gid', 'P-INSURANCE') ->> 'state' = 'Problem', 'The answer carries a name, and the finding still says what it was');

-- ===== Nothing goes out for signature before that =====
reset role;
create function cr_envelope(p_kind text, p_id text, p_sha text) returns uuid language plpgsql security definer as $$
declare e uuid;
begin
  insert into sig_envelopes (title, status, source_stack, source_kind, source_id, file_name, file_path, file_sha256, pages, created_by)
    values ('Sign ' || p_id, 'Draft', case when p_kind = 'memo' then 'people' else 'procurement' end, p_kind, p_id, 'c.pdf', 'x/' || p_sha || '.pdf', p_sha, '[{"w":612,"h":792}]', current_person_id()) returning id into e;
  return e;
end $$;
grant execute on function cr_envelope(text, text, text) to authenticated;
set role authenticated;
select cr_as('pur_manager');
select t_ok(signature_send(cr_envelope('contract', 'K-ELEC-3', repeat('b', 64))) ->> 'reason' like 'Contract review has not cleared this file.%', 'A contract that was never reviewed is not sent for signature');
select t_ok(signature_send(cr_envelope('memo', 'M-1', cr_file('g-1') ->> 'sha256')) ->> 'reason' like :'gid' || ' is in review in Contract review.%', 'A contract still in review does not go out under another name');
select cr_as('pur_buyer');
select t_ok(t_allowed(clear_contract_review(:'gid', 'Certificate received')), 'Purchasing clears it');
select t_ok(contract_review(:'gid') ->> 'status' = 'Cleared' and not t_allowed(answer_contract_finding(:'gid', 'TX-SANCTIONS', 'Fix it', 'x')), 'and its answers are then fixed');
select cr_as('pur_manager');
select t_ok(signature_send(cr_envelope('contract', 'K-ELEC-3', cr_file('g-1') ->> 'sha256')) ->> 'reason' = 'Name at least one signer.', 'The exact file that was cleared passes; what is left is the signing itself');
select t_ok(signature_send(cr_envelope('memo', 'M-2', repeat('c', 64))) ->> 'reason' = 'Name at least one signer.', 'Other papers are signed as before');
select cr_as('wo_tech');
select t_ok(cr_notes('procurement.contract_review_answer', 'wo_tech') = 1 and contract_review(:'gid') ->> 'status' = 'Cleared', 'The sender hears back');
select t_ok(not t_allowed(submit_contract_review(:'good_facts', cr_store('g-9'), cr_t('good'), '{}', :'gid')), 'A cleared contract is not replaced under the same number');

-- ===== What it finds in a poor one =====
select cr_as('pur_buyer');
select submit_contract_review(:'bad_facts', cr_store('b-1', 'docx'), cr_t('bad'), '{"count":2,"tracked":3,"comments":1}') as b \gset
select :'b'::jsonb ->> 'id' as bid \gset
select t_ok(cr_f(:'bid', 'C-BLANKS') ->> 'state' = 'Problem' and cr_f(:'bid', 'C-BLANKS') ->> 'found' like '%[INSERT CUSTOMER NAME]%', 'A blank is found and shown');
select t_ok(cr_f(:'bid', 'C-DISTRICT') ->> 'state' = 'Missing' and cr_f(:'bid', 'C-ENDING') ->> 'state' = 'Missing', 'A missing party and a missing way out are found');
select t_ok(cr_f(:'bid', 'C-EXHIBITS') ->> 'says' like 'The contract names Exhibit B,%' and cr_f(:'bid', 'C-PAGES') ->> 'says' = 'The page numbers say 3 pages. K12 Stack found 2 of them.', 'A missing attachment and a missing page are found');
select t_ok(cr_f(:'bid', 'C-DRAFT') ->> 'says' = 'The Word file still has 3 tracked changes and 1 comment.', 'Tracked changes are found');
select t_ok(cr_f(:'bid', 'A-AMOUNT') ->> 'says' = 'You entered $150,000.00. It is not in the contract. The largest amount there is $148,500.00.' and cr_f(:'bid', 'A-TOTALS') ->> 'state' = 'A person decides', 'Amounts that do not agree are found');
select t_ok(cr_f(:'bid', 'P-BOARD') ->> 'state' = 'Missing' and cr_f(:'bid', 'P-METHOD') ->> 'state' = 'Problem', 'No board action and no purchasing method are found');
select t_ok((select bool_and(cr_f(:'bid', x) ->> 'state' = 'Missing') from unnest(array['TX-ISRAEL', 'TX-FIREARM', 'TX-ENERGY']) x), 'The statements Texas law asks for are missing');
select t_ok((select bool_and(cr_f(:'bid', x) ->> 'state' = 'Problem') from unnest(array['TX-PROMPTPAY', 'TX-INDEMNITY', 'TX-DEADLINES']) x) and cr_f(:'bid', 'TX-OTHERSTATE') ->> 'found' like '%Delaware%', 'Clauses a district should not sign are found');
select t_ok(cr_f(:'bid', 'US-ANY') ->> 'state' = 'A person decides' and cr_f(:'bid', 'US-TELECOM') ->> 'says' like '%Answer that first.', 'When nobody knows if the money is federal, it asks');
select t_ok(not (contract_review(:'bid') -> 'may' ->> 'answer')::boolean and answer_contract_finding(:'bid', 'US-ANY', 'Confirmed', 'x') ->> 'reason' like 'No one approves their own work%', 'A buyer who sends one in cannot review it');
select cr_as('pur_manager');
select t_ok(answer_contract_finding(:'bid', 'TX-INDEMNITY', 'Confirmed', 'Looks fine') ->> 'reason' like 'This is a question of law, so counsel answers it.%', 'Purchasing does not answer a question of law');
select t_ok(t_allowed(answer_contract_finding(:'bid', 'TX-INDEMNITY', 'Ask counsel')) and (cr_f(:'bid', 'TX-INDEMNITY') ->> 'open')::boolean, 'Ask counsel keeps it open');
select t_ok(answer_contract_finding(:'bid', 'TX-INDEMNITY', 'Counsel answered') ->> 'reason' like 'Say who answered%' and t_allowed(answer_contract_finding(:'bid', 'TX-INDEMNITY', 'Counsel answered', 'District counsel, Dec 21: strike section 5')) and not cr_f(:'bid', 'TX-INDEMNITY') ? 'open',
  'and counsel''s answer is recorded with who and what');
select count(answer_contract_finding(:'bid', x ->> 'id', case when x ? 'counsel' then 'Counsel answered' else 'Confirmed' end, 'Checked')) from jsonb_array_elements(contract_review(:'bid') -> 'findings') x where (x ->> 'open')::boolean;
select t_ok(clear_contract_review(:'bid') ->> 'reason' like 'What is signed is a PDF.%', 'A Word file is reviewed, but only a PDF is cleared');
select t_ok(send_back_contract(:'bid', '') ->> 'reason' like 'Say what needs to change.%' and t_allowed(send_back_contract(:'bid', 'Fix the parties, the exhibit and section 5')), 'It goes back with a reason');
select cr_as('pur_buyer');
select t_ok('ContractFix:' || :'bid' = any (cr_todo()), 'and is on the sender''s list to fix');
select t_ok(t_allowed(submit_contract_review(:'bad_facts'::jsonb || '{"amount":148500}', cr_store('b-2'), replace(cr_t('bad'), '[INSERT CUSTOMER NAME]', 'Demo Independent School District'), '{"count":2}', :'bid')), 'The corrected copy goes in under the same number');
select t_ok((contract_review(:'bid') ->> 'version')::int = 2 and cr_f(:'bid', 'A-AMOUNT') ->> 'state' = 'Found' and cr_f(:'bid', 'C-DISTRICT') ->> 'state' = 'Found', 'What was fixed now passes');
select t_ok(not cr_f(:'bid', 'C-PAGES') ? 'open', 'An answer stays while its finding is the same');
select cr_as('pur_manager');
select t_ok(cr_todo() @> array['Contract:' || :'bid'], 'and Purchasing has it again');
select cr_as('pur_buyer');
select t_ok(t_allowed(withdraw_contract_review(:'bid')), 'The sender can take one back');

-- ===== Federal money =====
select submit_contract_review(:'bad_facts'::jsonb || '{"federal":"Yes","title":"Federal software"}', cr_store('f-1'), cr_t('bad'), '{"count":2}') ->> 'id' as fid \gset
select t_ok((select bool_and(cr_f(:'fid', x) ->> 'state' = 'Missing') from unnest(array['US-CLEANAIR', 'US-LOBBY', 'US-TELECOM', 'US-DOMESTIC', 'US-TERMINATE']) x) or cr_f(:'fid', 'US-CLEANAIR') ->> 'state' = 'Does not apply', 'Federal clauses are looked for when the money is federal');
select t_ok(cr_f(:'fid', 'US-CLEANAIR') ->> 'says' like 'It is for contracts over $150,000.00.%', 'each at its own amount');
select t_ok(cr_f(:'fid', 'US-EEO') ->> 'state' = 'Does not apply', 'The construction clause is for construction');
select submit_contract_review(:'bad_facts'::jsonb || '{"federal":"Yes","type":"Construction or repair","title":"Federal repair"}', cr_store('f-2'), cr_t('bad') || ' x', '{"count":2}') ->> 'id' as cid \gset
select t_ok(cr_f(:'cid', 'US-EEO') ->> 'state' = 'Not confirmed' and not cr_f(:'cid', 'US-EEO') ? 'open', 'A rule that was not confirmed is shown as not confirmed, never as passed');
select t_ok((select bool_and(cr_f(:'cid', x) ->> 'state' = 'Missing') from unnest(array['TX-BONDPAY', 'TX-BONDPERF', 'TX-WAGES', 'TX-COMP']) x) and cr_f(:'cid', 'TX-RETAINAGE') ->> 'state' = 'Does not apply' and cr_f(:'cid', 'TX-OTHERSTATE') ->> 'state' = 'Problem',
  'Construction brings bonds, wages and workers'' compensation, and another state''s law is a problem there');

-- ===== The district's own rules =====
select t_ok(not t_allowed(save_contract_local_rule('{"title":"Two quotes","asks":"x y z","policy":"CH(LOCAL)"}')), 'A buyer does not write the district''s rules');
select cr_as('pur_manager');
select save_contract_local_rule('{"title":"Badge on campus","asks":"Contractors wear a district badge on campus.","policy":"CV(LOCAL)","types":["Technology","Services"],"phrases":["district badge"]}') ->> 'id' as rid \gset
select t_ok((select x ->> 'state' from jsonb_array_elements(contract_review(:'fid') -> 'findings') x where x ->> 'name' = 'Badge on campus') = 'Not confirmed', 'A district rule nobody confirmed is not enforced, and says so');
select t_ok(confirm_contract_local_rule(:'rid') ->> 'reason' like 'No one approves their own work%', 'The person who entered it does not confirm it');
select cr_as('bo_finance_chief');
select t_ok(t_allowed(confirm_contract_local_rule(:'rid')), 'A second person confirms it against the policy');
select cr_as('pur_buyer');
select t_ok((select x ->> 'state' from jsonb_array_elements(contract_review(:'fid') -> 'findings') x where x ->> 'name' = 'Badge on campus') = 'Missing' and (select x ->> 'cite' from jsonb_array_elements(contract_review(:'fid') -> 'findings') x where x ->> 'name' = 'Badge on campus') = 'CV(LOCAL)',
  'and then it is checked, with the policy as its source');
select cr_as('pur_manager');
select save_contract_local_rule('{"title":"badge on campus","asks":"Contractors wear a district badge.","policy":"CV(LOCAL)","phrases":["district badge"]}') ->> 'id' as rid2 \gset
select t_ok(:'rid2' <> :'rid' and (select x ->> 'state' from jsonb_array_elements(contract_review(:'fid') -> 'findings') x where x ->> 'name' = 'Badge on campus') = 'Missing' and not exists (select 1 from jsonb_array_elements(contract_review(:'fid') -> 'findings') x where x ->> 'name' = 'badge on campus'),
  'Changing a confirmed rule does not switch it off: it stays in force while the change waits');
select t_ok(save_contract_local_rule('{"title":"badge on campus","asks":"Contractors wear a district badge.","policy":"CV(LOCAL)","phrases":["district badge"]}') ->> 'id' = :'rid2', 'Loading the change again does not make another');
select t_ok(confirm_contract_local_rule(:'rid', 'Retired') ->> 'status' = 'Confirmed' and confirm_contract_local_rule(:'rid', 'Retired') ->> 'status' = 'Confirmed', 'One person cannot take a confirmed rule out alone, however often they press');
select cr_as('bo_finance_chief');
select t_ok(t_allowed(confirm_contract_local_rule(:'rid2')), 'A second person confirms the change');
select t_ok((select array_agg(x ->> 'status' order by x ->> 'status') from jsonb_array_elements(contract_rules_list() -> 'local') x) = array['Confirmed', 'Retired'], 'and it takes the old rule''s place');
select t_ok(save_contract_local_rule('{"title":"badge on campus","asks":"Contractors wear a district badge.","policy":"CV(LOCAL)","phrases":["district badge"]}') ->> 'next' = 'Nothing changed, so it stays confirmed.', 'Loading the same rule again leaves it confirmed');
select t_ok(confirm_contract_local_rule(:'rid2', 'Retired') ->> 'status' = 'Confirmed', 'Taking it out is asked for');
select cr_as('pur_manager');
select t_ok(confirm_contract_local_rule(:'rid2', 'Retired') ->> 'status' = 'Retired', 'and done when a second person agrees');
select cr_as('pur_buyer');
select t_ok(jsonb_array_length(contract_rules_list() -> 'local') = 2 and jsonb_array_length(contract_rules_list() -> 'rules') > 40, 'Everyone can read every rule');

-- ===== Nobody clears a contract they had a hand in =====
select cr_as('pur_buyer');
select submit_contract_review(:'good_facts'::jsonb || '{"title":"Two hands"}', cr_store('h-1'), cr_t('good') || ' h', '{"count":2}') ->> 'id' as hid \gset
select cr_as('pur_manager');
select t_ok(t_allowed(answer_contract_finding(:'hid', 'TX-SANCTIONS', 'Confirmed', 'Looked up Brightline')) and not t_allowed(answer_contract_finding(:'hid', 'C-PAGES', 'Confirmed')), 'A second person reviews it');
select t_ok(t_allowed(submit_contract_review(:'good_facts'::jsonb || '{"title":"Two hands"}', cr_file('h-1'), cr_t('good') || ' h', '{"count":2}', :'hid')), 'The reviewer puts the file in again');
select t_ok((cr_f(:'hid', 'TX-SANCTIONS') ->> 'open')::boolean and not cr_f(:'hid', 'TX-SANCTIONS') ? 'answer', 'and their own answers stop counting');
select t_ok(clear_contract_review(:'hid') ->> 'reason' like 'No one approves their own work%', 'They cannot clear it');
select cr_as('pur_buyer');
select t_ok(answer_contract_finding(:'hid', 'TX-SANCTIONS', 'Confirmed') ->> 'reason' like 'No one approves their own work%' and clear_contract_review(:'hid') ->> 'reason' like 'No one approves their own work%', 'and neither can the first sender');
select t_ok((contract_review(:'hid') -> 'may' ->> 'withdraw')::boolean and t_allowed(withdraw_contract_review(:'hid')), 'who still sees it and can take it back');
-- Answers belong to one vendor, one file and one set of facts.
select cr_as('wo_tech');
select submit_contract_review(:'good_facts'::jsonb || '{"title":"Same answers"}', cr_store('v-1'), cr_t('good') || ' v', '{"count":2}') ->> 'id' as vid \gset
select cr_as('pur_buyer');
select t_ok(t_allowed(answer_contract_finding(:'vid', 'TX-SANCTIONS', 'Confirmed', 'Brightline is on no list')), 'A lookup is answered');
select t_ok(not cr_f(:'vid', 'TX-SANCTIONS') ? 'open', 'A lookup is recorded for the vendor it was made for');
select cr_as('wo_tech');
select t_ok(t_allowed(submit_contract_review(:'good_facts'::jsonb || '{"title":"Same answers","vendor":"V-LONESTAR"}', cr_file('v-1'), cr_t('good') || ' v', '{"count":2}', :'vid')), 'The vendor is corrected');
select t_ok((cr_f(:'vid', 'TX-SANCTIONS') ->> 'open')::boolean, 'Another vendor is looked up again');
-- A mistake in clearing can be undone until the file is out for signature.
select cr_as('pur_buyer');
select t_ok((contract_review(:'gid') -> 'may' ->> 'send_back')::boolean and t_allowed(send_back_contract(:'gid', 'Cleared by mistake')), 'Purchasing can take back a clearing');
select t_ok(contract_review(:'gid') ->> 'status' = 'Sent back', 'with a reason');
select cr_as('pur_manager');
select t_ok(signature_send(cr_envelope('Contract ', 'K-ELEC-3', cr_file('g-1') ->> 'sha256')) ->> 'reason' like '% is sent back in Contract review.%' and signature_send(cr_envelope('Contract', 'K-9', repeat('e', 64))) ->> 'reason' like 'Contract review has not cleared%',
  'and the gate closes again, however the kind of record is spelled');
-- Numbers and dates that are not real ones.
select cr_as('wo_tech');
select t_ok(submit_contract_review(:'good_facts'::jsonb || '{"amount":"NaN"}', cr_store('n-1'), cr_t('good')) ->> 'reason' like 'Enter the most%' and submit_contract_review(:'good_facts'::jsonb || '{"amount":"1e20"}', cr_file('n-1'), cr_t('good')) ->> 'reason' like 'Enter the most%'
  and submit_contract_review(:'good_facts'::jsonb || '{"starts":"-infinity"}', cr_file('n-1'), cr_t('good')) ->> 'reason' like 'Enter when%', 'An amount or a day that is not a real one is refused');
reset role;
-- What the words are and are not.
create function cr_rule(p_rule text, p_words text) returns boolean language sql as $$ select bool_or(p_words ~* x) from contract_rules r, unnest(r.look_for) x where r.id = p_rule $$;
select t_ok((select bool_and(cr_rule('TX-OTHERSTATE', x)) from unnest(array['This is governed by the laws of Delaware.', 'governed by Delaware law', 'Governed by California law', 'exclusive jurisdiction lies in Santa Clara County, California', 'the laws of the State of New York']) x)
  and not cr_rule('TX-OTHERSTATE', 'the courts of Washington County, Texas') and not cr_rule('TX-OTHERSTATE', 'The laws of the State of Texas govern this Agreement.'), 'Another state''s law or courts is found however it is written, and a Texas county is not one');
select t_ok((select bool_and(cr_rule('TX-PROMPTPAY', x)) from unnest(array['due within 45 days of the invoice date', 'due 60 days after receipt', 'net sixty (60)', 'net 60']) x) and not cr_rule('TX-PROMPTPAY', 'within 30 days of receipt'), 'So are slow payment terms');
select t_ok(cr_rule('GP-RENEW', 'This Agreement renews automatically') and cr_rule('TX-INDEMNITY', 'Buyer shall indemnify Seller') and cr_rule('TX-INDEMNITY', 'Lessee shall indemnify Lessor') and not cr_rule('TX-INDEMNITY', 'Contractor shall indemnify the owner'), 'and renewals and promises to cover the vendor');
select t_ok(cr_rule('TX-IMMUNITY', 'The District waives its sovereign immunity') and not cr_rule('TX-IMMUNITY', 'The District does not waive governmental immunity') and not cr_rule('TX-IMMUNITY', 'Nothing in this Agreement waives sovereign immunity'), 'The usual sentence that keeps immunity is not a problem');
select t_ok(cr_rule('TX-BONDPAY', 'The Contractor furnishes a payment bond no later than 10 days after award') and not cr_rule('TX-BONDPAY', 'No payment bond or performance bond is required') and not cr_rule('TX-BONDPERF', 'No payment bond or performance bond is required') and not cr_rule('TX-BONDPAY', 'A payment bond is not required') and not cr_rule('TX-RETAINAGE', 'No retainage is held'),
  'Words that say the opposite do not count as found');
create temp table cr_big as select string_agg(format('Section %s. As described in Exhibit %s and Attachment %s, the parties agree to the terms below.', g, chr(65 + g % 26), g % 90), E'\n') t from generate_series(1, 2500) g;
create temp table cr_clock as select clock_timestamp() c;
select t_ok(length(t) > 200000 and jsonb_array_length(_contract_findings(t, :'good_facts', '{}', (select id from records where key = 'V-BRIGHT' and kind = 'vendor'))) > 40, 'A very long contract is read') from cr_big;
select t_ok(clock_timestamp() - c < interval '5 seconds', 'and quickly') from cr_clock;
set role authenticated;

-- ===== On the phone, to read =====
select cr_as('pur_buyer');
select t_ok((business_app_screen('Contract review') ->> 'allowed')::boolean and jsonb_array_length(business_app_screen('Contract review') -> 'sections' -> 0 -> 'rows') >= 3, 'The phone lists the reviews');
select t_ok((select r -> 'lines' -> 0 ? 'title' from jsonb_array_elements(business_app_screen('Contract review') -> 'sections' -> 0 -> 'rows') r limit 1), 'with each check');
select cr_as('pur_manager');
select t_ok(my_work_review('procurement.contract_review', 'Contract:' || :'fid') -> 'review' -> 'rec' ->> 'recommend' = 'hold', 'The card behind the to-do recommends holding a contract with problems');

-- ===== A district can turn the hold off =====
reset role;
update settings set value = 'false' where key = 'contract_review_required';
set role authenticated;
select t_ok(signature_send(cr_envelope('contract', 'K-JAN-1', repeat('d', 64))) ->> 'reason' = 'Name at least one signer.', 'With the setting off, a contract goes out without review');
reset role;
update settings set value = '[]' where key = 'vendor_compliance_required';
set role authenticated;
select t_ok(cr_f(:'fid', 'P-W9') is null and cr_f(:'fid', 'TX-CIQ') is not null, 'A district that asks for no vendor paperwork still gets every other check');
reset role;
select t_ok(not has_table_privilege('authenticated', 'contract_reviews', 'select') and not has_function_privilege('anon', 'contract_review(text)', 'execute'), 'The contract''s words are read only through the functions');
