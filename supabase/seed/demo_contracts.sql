-- Contract review demo (0311). Synthetic. Load after demo.sql and demo_signatures.sql; never run in a real district.
--   * a software agreement that is not ready, waiting on Purchasing: blanks, no board action, clauses for counsel;
--   * an electrical services agreement Purchasing cleared, ready to send for signature;
--   * two of the district's own rules: one confirmed against its policy, one nobody has confirmed yet.
-- The papers are app/samples/sample-contract-draft.docx and sample-contract.pdf (scripts/build-doc-samples.py); the words
-- below are what K12 Stack reads from them.
do $$
declare o uuid := 'a0000000-0000-0000-0000-000000000001'; buyer uuid; boss uuid; cfo uuid; asker uuid; d1 uuid := 'c7000000-0000-4000-8000-000000000001'; d2 uuid := 'c7000000-0000-4000-8000-000000000002'; x contract_reviews;
begin
  perform set_config('k12.org', o::text, true);
  if exists (select 1 from contract_reviews where org_id = o) then return; end if;   -- once only
  select person into boss from demo_personas where key = 'pur_manager'; select person into buyer from demo_personas where key = 'pur_buyer';
  select person into cfo from demo_personas where key = 'bo_finance_chief'; select person into asker from demo_personas where key = 'pur_requester';

  insert into contract_local_rules (title, asks, policy, types, phrases, fix, status, entered_by, entered_at, confirmed_by, confirmed_at) values
    ('Certificate before work starts', 'A contractor gives the district its insurance certificate before anyone starts work.', 'CV(LOCAL) (demo)', array['Services', 'Construction or repair'], array['certificate before work starts'],
     'Add that the certificate is due before work starts.', 'Confirmed', boss, now() - interval '40 days', cfo, now() - interval '38 days');
  insert into contract_local_rules (title, asks, policy, types, min_amount, fix, entered_by, entered_at) values
    ('Data stays in the United States', 'A software vendor keeps district data in the United States.', 'CQ(LOCAL) (demo)', array['Technology'], 0, 'Ask the vendor where the data is kept.', boss, now() - interval '3 days');

  insert into documents (id, title, kind, sha256, storage_path, links, created_by, created_at) values
    (d1, 'Contract, Classroom ordering software (demo)', 'contract', 'dc01fbe521b4e548e6f1be8105e9820bcb58ba6538b76ddb94c89d676e69d4ae', 'sample:sample-contract-draft.docx', '[{"kind":"vendor","id":"V-LONESTAR"}]', asker, now() - interval '1 day'),
    (d2, 'Contract, On-call electrical services (demo)', 'contract', '52d155f1c009832e55ea3b1636acc53589d2326822923e564bddfba8e7a8a24f', 'sample:sample-contract.pdf', '[{"kind":"vendor","id":"V-BRIGHT"}]', asker, now() - interval '6 days');

  insert into contract_reviews (title, vendor, facts, document, sha256, file_ext, words, pages, sent_by, submitters, sent_at, history) values
    ('Classroom ordering software (demo)', record_id('vendor', 'V-LONESTAR'),
     '{"type":"Technology","amount":148500,"starts":"2027-01-04","ends":"2030-01-03","method":"Not chosen yet","vendor_kind":"Not sure","employees":"Not sure","federal":"Not sure","students":"No"}',
     d1, 'dc01fbe521b4e548e6f1be8105e9820bcb58ba6538b76ddb94c89d676e69d4ae', 'docx', $w$SOFTWARE SUBSCRIPTION AGREEMENT
This Agreement is between Lone Star School Supply ("Provider") and [INSERT CUSTOMER NAME] ("Customer").
1. Services. Provider shall provide a hosted classroom ordering system described in Exhibit B.
2. Fees. The total contract price is $148,500.00 for the initial term. The total annual fee is $52,000.00. Provider may increase its fees at any time. Fees are not refundable.
3. Payment. Customer shall pay each invoice net 60. Late amounts bear interest at 1.5% per month.
4. Renewal. This Agreement shall automatically renew for successive one-year terms unless Customer gives notice.
5. Indemnity. Customer shall indemnify, defend and hold harmless Provider from any claim arising from use of the service.
6. Governing law. This Agreement is governed by the laws of the State of Delaware, and the courts of Delaware have exclusive jurisdiction.
7. Claims. Any action must be brought within one year after the cause arises.
Provider will store student records to run the service.
Provider: By: ______________________$w$, '{"count":1,"unread":0,"tracked":1,"comments":0}', asker, array[asker], now() - interval '1 day',
     jsonb_build_array(jsonb_build_object('what', 'Sent in', 'by', (select full_name from people where id = asker), 'at', now() - interval '1 day')));
  insert into contract_reviews (title, vendor, facts, document, sha256, file_ext, words, pages, sent_by, submitters, sent_at, history) values
    ('On-call electrical services (demo)', record_id('vendor', 'V-BRIGHT'),
     '{"type":"Services","amount":120000,"starts":"2027-01-04","ends":"2028-01-03","method":"Competitive sealed proposals","vendor_kind":"Company","employees":"Yes","federal":"No","students":"Yes","board_action":"MIN-DEMO item 15"}',
     d2, '52d155f1c009832e55ea3b1636acc53589d2326822923e564bddfba8e7a8a24f', 'pdf', $w$ON-CALL ELECTRICAL SERVICES AGREEMENT
This Agreement is entered into by and between Demo Independent School District (the "District")
and Brightline Electrical (the "Contractor"). Effective date: January 4, 2027.
1. Scope of work. The Contractor shall provide on-call electrical repair and preventive
maintenance at District campuses, as described in Exhibit A.
2. Term. The term of this Agreement begins January 4, 2027 and ends January 3, 2028. It does
not renew without a new written agreement.
3. Price. The District pays the hourly rates in Exhibit A. The total amount shall not exceed
$120,000.00.
4. Payment. The Contractor invoices monthly. The District pays each correct invoice within 30
days of receipt, as Chapter 2251, Government Code, requires.
5. Termination. The District may terminate this Agreement for cause on 10 days written notice, or
for convenience on 30 days written notice, and pays for work done to that day.
6. Insurance. The Contractor keeps the insurance the District requires and gives a certificate
before work starts.
7. People on campus. Each worker with continuing duties and direct contact with students has a
national criminal history review before starting. The District runs the review unless the Contractor
is a qualified school contractor and certifies its own.
8. State law verifications. The Contractor does not boycott Israel and will not boycott Israel during
the term of the contract. The Contractor does not boycott energy companies and will not boycott
energy companies during the term of the contract. The Contractor does not have a practice, policy,
guidance, or directive that discriminates against a firearm entity or firearm trade association, and
will not discriminate during the term of the contract against a firearm entity or firearm trade
association.
Made-up sample for the K12 Stack demo.   Page 1 of 2
9. Felony notice. The Contractor states that no owner or operator has been convicted of a felony.
10. Governing law. The laws of the State of Texas govern this Agreement. Venue is in the county
where the District is located.
IN WITNESS WHEREOF, the parties sign below.
Demo Independent School District
By: ______________________
Name: ____________________ Title: ___________________
Brightline Electrical
By: ______________________
Name: ____________________ Title: ___________________
Exhibit A
Hourly rates: journeyman $78.00, apprentice $46.00, emergency call $135.00.
Made-up sample for the K12 Stack demo.   Page 2 of 2$w$, '{"count":2,"unread":0}', asker, array[asker], now() - interval '6 days',
     jsonb_build_array(jsonb_build_object('what', 'Sent in', 'by', (select full_name from people where id = asker), 'at', now() - interval '6 days'))) returning * into x;
  insert into contract_review_answers (review, finding, mark, answer, note, answered_by, answered_at)
    select x.id, y ->> 'id', y ->> 'mark', 'Confirmed', case when y ->> 'state' = 'A person decides' then 'Checked today' else 'Received from the vendor; it is with this contract' end, buyer, now() - interval '4 days'
      from jsonb_array_elements(_contract_marked(x)) y where (y ->> 'open')::boolean;
  update contract_reviews r set status = 'Cleared', decided_by = buyer, decided_at = now() - interval '4 days', result = _contract_marked(r),
         history = history || jsonb_build_array(jsonb_build_object('what', 'Cleared for signature', 'by', (select full_name from people where id = buyer), 'at', now() - interval '4 days')) where r.id = x.id;
  update contract_reviews r set result = _contract_marked(r) where r.result is null;
end $$;
