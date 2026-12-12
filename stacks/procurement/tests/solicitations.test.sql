-- BF-13 Quotes, bids and proposals (0131). Law: Tex. Educ. Code § 44.031 (TEC-44/SOURCE.md).
-- Run: core/tests/run.sh stacks/procurement/tests/solicitations.test.sql
\set TOM  '00000000-0000-0000-0000-000000000011'
\set PIA  '00000000-0000-0000-0000-000000000015'
\set PAUL '00000000-0000-0000-0000-000000000010'
\set MIKE '00000000-0000-0000-0000-000000000006'
\set CFO  '00000000-0000-0000-0000-000000000003'
\set ANA  '00000000-0000-0000-0000-000000000012'
set role authenticated;

-- A purchase held for a procurement.
select set_config('request.jwt.claim.sub', :'TOM', false);
select submit_requisition('Second compressor', 'maintenance', 'SUP', 'V-COASTAL', 60000) ->> 'id' as held \gset
select t_ok((select status from requisitions where id = :'held') = 'Held: procurement needed', 'A purchase is held for a procurement');

-- ===== Starting one =====
select t_ok(not t_allowed(start_solicitation('Compressors', 'Invitation for bids', :'held')), 'Only purchasing starts a procurement');
select set_config('request.jwt.claim.sub', :'PIA', false);
select t_ok(not t_allowed(start_solicitation('Compressors', '  ', :'held')), 'A procurement needs a method, in the district''s words');
select start_solicitation('RTU compressors, district-wide', 'Invitation for bids', :'held') ->> 'id' as sol \gset
select t_ok(:'sol' like 'SOL-%', 'Purchasing starts a procurement for the held requisition');
select t_ok((select solicitation from requisitions where id = :'held') = :'sol', 'and the requisition points to it');
select t_ok(not t_allowed(start_solicitation('Again', 'Invitation for bids', :'held')), 'A held requisition is answered by one procurement');

-- ===== Timeline (shown, not enforced) =====
select save_solicitation_timeline(:'sol', current_date - 20, current_date - 18, now() - interval '10 days', now() - interval '10 days') as tl \gset
select t_ok(t_allowed(:'tl'::jsonb) and (:'tl'::jsonb -> 'notes' ->> 0) like '%44.031(g)%', 'Notices two days apart are saved, with a note citing § 44.031(g)');
select t_ok(t_allowed(save_solicitation_timeline(:'sol', current_date - 30, current_date - 23, now() - interval '10 days', now() - interval '10 days')), 'and corrected');

-- ===== Responses and scores =====
select t_ok(t_allowed(record_solicitation_response(:'sol', 'V-COASTAL', 38500, now() - interval '11 days')), 'A response is recorded');
select t_ok(t_allowed(record_solicitation_response(:'sol', 'V-LONESTAR', 41200, now() - interval '11 days')), 'and another');
select t_ok((record_solicitation_response(:'sol', 'V-GCPAPER', 30000, now()) ->> 'late')::boolean, 'A response after the deadline is marked late');
select t_ok(not t_allowed(record_solicitation_response(:'sol', 'V-NOBODY', 1)), 'An unknown vendor is refused');

-- ===== Bids stay with Purchasing and the committee until award (0223) =====
select set_config('request.jwt.claim.sub', :'MIKE', false);
select t_ok((select count(*) from solicitation_responses where solicitation = :'sol') = 0, 'Before award, someone off the committee reads no responses');
select t_ok(not t_allowed(score_solicitation_response(:'sol', 'V-COASTAL', 'Quality', 85)), 'and cannot score');
select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok((select count(*) from solicitations where id = :'sol') = 1, 'The requester sees the procurement for their requisition');
select t_ok((select count(*) from solicitation_responses where solicitation = :'sol') = 0, 'but not the bids before award');
select set_config('request.jwt.claim.sub', :'ANA', false);
select t_ok((select count(*) from solicitations where id = :'sol') = 0 and (select count(*) from solicitation_responses where solicitation = :'sol') = 0,
  'Accounts Payable reads neither the procurement nor its bids before award');
select t_ok(not t_allowed(add_solicitation_evaluator(:'sol', :'MIKE')), 'Only purchasing sets the committee');
select set_config('request.jwt.claim.sub', :'PIA', false);
select t_ok(t_allowed(add_solicitation_evaluator(:'sol', :'MIKE')), 'Purchasing adds an evaluator from another department');
select t_ok(not t_allowed(add_solicitation_evaluator(:'sol', '00000000-0000-0000-0000-000000000009')), 'Someone with no department role cannot sit on it');
select set_config('request.jwt.claim.sub', :'MIKE', false);
select t_ok((select count(*) from solicitation_responses where solicitation = :'sol') = 3, 'The evaluator reads the responses');
select t_ok((select count(*) from solicitation_evaluators where solicitation = :'sol') = 1, 'and their own seat on the committee');

select set_config('request.jwt.claim.sub', :'PAUL', false);
select t_ok(t_allowed(score_solicitation_response(:'sol', 'V-COASTAL', 'Purchase price', 90)), 'The purchasing manager scores');
select t_ok(t_allowed(score_solicitation_response(:'sol', 'V-LONESTAR', 'Purchase price', 80)), 'each response');
select t_ok(not t_allowed(score_solicitation_response(:'sol', 'V-OLDCO', 'Purchase price', 50)), 'Only a vendor that responded is scored');

-- ===== Award: not by the person who scored alone =====
select t_ok(not t_allowed(award_solicitation(:'sol', 'V-COASTAL', 38500)), 'Paul scored alone, so Paul cannot award');
select t_ok((award_solicitation(:'sol', 'V-COASTAL', 38500) ->> 'reason') like 'You are the only one who scored%', 'The refusal says why');
select set_config('request.jwt.claim.sub', :'MIKE', false);
select t_ok(t_allowed(score_solicitation_response(:'sol', 'V-COASTAL', 'Quality', 85)), 'A maintenance manager on the committee scores too');
select t_ok((select count(*) from solicitation_scores where solicitation = :'sol') = 1, 'Before award, an evaluator reads only their own scores');
select set_config('request.jwt.claim.sub', :'PIA', false);
select t_ok(not t_allowed(remove_solicitation_evaluator(:'sol', :'MIKE')), 'An evaluator who has scored stays on the committee');
select set_config('request.jwt.claim.sub', :'PIA', false);
select t_ok(not t_allowed(award_solicitation(:'sol', 'V-COASTAL', 38500)), 'A specialist cannot award');
select set_config('request.jwt.claim.sub', :'PAUL', false);
select t_ok(t_allowed(award_solicitation(:'sol', 'V-COASTAL', 38500, 'Lowest responsive bid')), 'With another scorer, the manager awards');
select t_ok((select status from requisitions where id = :'held') = 'Held: procurement needed', 'The award alone does not release the requisition');
select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok((select count(*) from solicitation_responses where solicitation = :'sol') = 3 and (select count(*) from solicitation_scores where solicitation = :'sol') = 3,
  'After award, the requester reads the bids and the scores');
select set_config('request.jwt.claim.sub', :'ANA', false);
select t_ok((select count(*) from solicitation_responses where solicitation = :'sol') = 3, 'and so does Business and Finance');
select set_config('request.jwt.claim.sub', :'MIKE', false);
select t_ok((select count(*) from solicitation_scores where solicitation = :'sol') = 3, 'and the evaluators read each other''s scores');
select set_config('request.jwt.claim.sub', :'CFO', false);
select t_ok((select count(*) from procurement_threshold_gates) >= 0 and (select count(*) from solicitations where id = :'sol') = 1, 'The CFO, as chief over purchasing, reads it all');
select set_config('request.jwt.claim.sub', :'PAUL', false);

-- ===== Board-approved contract releases the held requisition =====
select set_config('request.jwt.claim.sub', :'PIA', false);
select t_ok(not t_allowed(record_solicitation_contract(:'sol', 'CT-RTU', 120000, current_date, current_date + 365, '  ')), 'A contract needs the board action');
select record_solicitation_contract(:'sol', 'CT-RTU', 120000, current_date, current_date + 365, 'MIN item 12') as k \gset
select t_ok(t_allowed(:'k'::jsonb) and (:'k'::jsonb ->> 'released')::boolean, 'Recording the board-approved contract releases the held requisition');
select t_ok((select status from requisitions where id = :'held') = 'Pending approval'
        and (select contract from requisitions where id = :'held') = (select contract from solicitations where id = :'sol'), 'It is now under the new contract, waiting for approval');
select t_ok((select note from requisitions where id = :'held') like 'Released by ' || :'sol' || '.%', 'and says what released it');
select t_ok((select status from solicitations where id = :'sol') = 'Contracted', 'The procurement ends in a contract');

-- ===== Federal thresholds: the lower one applies until the gates are met =====
reset role;
update settings set value = '10000' where key = 'federal_micro_purchase';
update settings set value = '50000' where key = 'federal_micro_purchase_local';
set role authenticated;
select t_ok((federal_threshold('micro_purchase') ->> 'amount')::numeric = 10000 and (federal_threshold('micro_purchase') ->> 'which') = 'federal',
  'With no gates met, the lower (federal) figure is in force');
select t_ok((federal_threshold('micro_purchase') ->> 'why') like '%attested board policy and a recorded notice to the state%', 'and it says what is missing');
select set_config('request.jwt.claim.sub', :'PAUL', false);
select t_ok(not t_allowed(attest_threshold_policy('micro_purchase', 'CH(LOCAL) adopted 2026-11-12')), 'Only the chief over purchasing attests');
select set_config('request.jwt.claim.sub', :'CFO', false);
select t_ok(t_allowed(attest_threshold_policy('micro_purchase', 'CH(LOCAL) adopted 2026-11-12')), 'The CFO attests the board policy');
select t_ok((federal_threshold('micro_purchase') ->> 'amount')::numeric = 10000, 'One gate is not enough for the micro-purchase figure');
select t_ok(t_allowed(record_threshold_state_notice('micro_purchase', current_date, 'Letter to TEA')), 'The notice to the state is recorded');
select t_ok((federal_threshold('micro_purchase') ->> 'amount')::numeric = 50000 and (federal_threshold('micro_purchase') ->> 'which') = 'district',
  'With both gates met, the district''s figure is in force');
select t_ok((federal_threshold('simplified_acquisition') ->> 'which') = 'none', 'A threshold nobody has entered says so');
reset role;
