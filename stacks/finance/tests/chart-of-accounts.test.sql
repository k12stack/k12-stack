-- BF-01 Chart of accounts: every account carries its FASRG segments, and a segment the state does not define
-- is refused with the rule that refused it.
-- Run: core/tests/run.sh stacks/finance/tests/chart-of-accounts.test.sql
--
-- There is no approval step in BF-01, so the definition of done's "self-approval test" has nothing to apply to:
-- saving an account code is a one-person action, checked against finance.account.save. The wrong-role tests
-- below are the authority tests for this task.
-- Tom: Maintenance, Clerk. Ana: Accounts Payable, Clerk. Ray: Accounts Payable, Specialist.
\set TOM  '00000000-0000-0000-0000-000000000011'
\set ANA  '00000000-0000-0000-0000-000000000012'
\set RAY  '00000000-0000-0000-0000-000000000014'
set role authenticated;

-- ----- The edition is recorded, not assumed -----
select t_ok(fasrg_edition() = 'v20', 'The district''s account codes are checked against a named FASRG edition');
select t_ok((select title from fasrg_editions where edition = 'v20') = 'Financial Accountability System Resource Guide, Update 20',
            'The edition records the title as printed on the primary source');
select t_ok((select read_on from fasrg_editions where edition = 'v20') is not null,
            'The edition records the day someone read the primary source');

-- ----- Authority -----
select set_config('request.jwt.claim.sub', :'ANA', false);
select t_ok(not t_allowed(save_account_code('AP-CLERK', 'Clerk tries the chart of accounts', '199', '41', '6219', '999', '99')),
            'A clerk in Accounts Payable cannot change the chart of accounts');
select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok(not t_allowed(save_account_code('WRONG-DEPT', 'Maintenance tries the chart of accounts', '199', '51', '6319', '999', '99')),
            'A clerk in another department cannot change the chart of accounts');
-- The audit log is not a clerk's to read, so this one assertion steps out of the signed-in role.
reset role;
select t_ok(exists (select 1 from audit_log where action = 'finance.account.save' and outcome = 'Denied'),
            'Refusals are written to the audit log');
set role authenticated;
select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok(not exists (select 1 from records where kind = 'account_code' and key in ('AP-CLERK', 'WRONG-DEPT')),
            'Nothing was saved by either refusal');

-- ----- A valid account -----
select set_config('request.jwt.claim.sub', :'RAY', false);
select save_account_code('T-GOOD', 'Testing supplies', '199', '51', '6319', '999', '99', '03') as good \gset
select t_ok(t_allowed(:'good'::jsonb), 'A Specialist in Accounts Payable saves an account');
select t_ok((:'good'::jsonb) ->> 'class' = 'expenditure', 'The object code''s first digit classifies the account');
select t_ok((:'good'::jsonb) ->> 'code' = '199-51-6319.03-999-' || right(fiscal_year()::text, 1) || '99',
            'The full state account code is built from the segments and the budget year');
select t_ok(((:'good'::jsonb) ->> 'combination_checked')::boolean is false,
            'The answer says the combination of segments was not checked (Appendix B is unverified)');
select t_ok((fasrg_check((select data -> 'fasrg' from records where kind = 'account_code' and key = 'T-GOOD'))) ->> 'combination_note' is not null,
            'fasrg_check always returns the pause-and-confirm note about combinations');

-- ----- Every class the state defines -----
select t_ok(fasrg_class('{"fund":"199","function":"00","object":"1110","org":"999","pic":"99"}') = 'asset', 'A 1xxx object is an asset');
select t_ok(fasrg_class('{"fund":"199","function":"00","object":"2110","org":"999","pic":"99"}') = 'liability', 'A 2xxx object is a liability');
select t_ok(fasrg_class('{"fund":"199","function":"00","object":"3410","org":"999","pic":"99"}') = 'fund_balance', 'A 3xxx object is fund balance');
select t_ok(fasrg_class('{"fund":"199","function":"00","object":"4110","org":"999","pic":"99"}') = 'clearing', 'A 4xxx object is a clearing account');
select t_ok(fasrg_class('{"fund":"199","function":"00","object":"5744","org":"999","pic":"99"}') = 'revenue', 'A 5xxx object is revenue');
select t_ok(fasrg_class('{"fund":"199","function":"51","object":"6319","org":"999","pic":"99"}') = 'expenditure', 'A 6xxx object is an expenditure');
select t_ok(fasrg_class('{"fund":"199","function":"00","object":"7911","org":"999","pic":"99"}') = 'other_source', 'A 7xxx object is another resource');
select t_ok(fasrg_class('{"fund":"199","function":"81","object":"8911","org":"999","pic":"99"}') = 'other_use', 'An 8xxx object is another use');

-- ----- Segment by segment, each refusal naming its rule -----
select t_ok(not t_allowed(save_account_code('T-FUND', 'Fund 150 is in no group', '150', '51', '6319', '999', '99')),
            'A fund outside every group the state defines is refused');
select t_ok(((fasrg_check('{"fund":"150","function":"51","object":"6319","org":"999","pic":"99"}') -> 'refusals' -> 0) ->> 'rule') like '%A.2%',
            'The fund refusal cites A.2');

select t_ok(not t_allowed(save_account_code('T-FN', 'Function 15 is not a function code', '199', '15', '6319', '999', '99')),
            'A function code that is not in the state''s list is refused');
select t_ok(((fasrg_check('{"fund":"199","function":"15","object":"6319","org":"999","pic":"99"}') -> 'refusals' -> 0) ->> 'rule') like '%A.3%',
            'The function refusal cites A.3');

select t_ok(not t_allowed(save_account_code('T-FN92', 'Function 92 is unavailable', '199', '92', '6319', '999', '99')),
            'An unavailable function code is refused');
select t_ok(((fasrg_check('{"fund":"199","function":"92","object":"6319","org":"999","pic":"99"}') -> 'refusals' -> 0) ->> 'rule') like '%A.3.1%',
            'The unavailable-function refusal cites A.3.1, where it is marked unavailable');

select t_ok(not t_allowed(save_account_code('T-OBJ9', 'A 9xxx object is unavailable', '199', '51', '9319', '999', '99')),
            'An object code starting with 9 is refused: A.4.9 keeps that range unavailable');
select t_ok(not t_allowed(save_account_code('T-OBJ0', 'A 0xxx object is unavailable', '199', '51', '0319', '999', '99')),
            'An object code starting with 0 is refused');

select t_ok(not t_allowed(save_account_code('T-PIC30', 'Program intent 30 is unavailable in v20', '199', '11', '6399', '101', '30')),
            'A program intent code that Version 20 marks unavailable is refused');
select t_ok(((fasrg_check('{"fund":"199","function":"11","object":"6399","org":"101","pic":"30"}') -> 'refusals' -> 0) ->> 'rule') like '%A.8.5%',
            'The unavailable program intent refusal cites A.8.5');
select t_ok(not t_allowed(save_account_code('T-PIC50', 'Program intent 50 is reserved', '199', '11', '6399', '101', '50')),
            'A program intent code reserved for future state definition is refused');
select t_ok(not t_allowed(save_account_code('T-PIC75', 'Program intent 75 is for service centers', '199', '11', '6399', '101', '75')),
            'A program intent code reserved for Education Service Centers is refused for a district');
select t_ok(t_allowed(save_account_code('T-PIC24', 'Compensatory education', '211', '11', '6399', '101', '24')),
            'Program intent 24, compensatory education and accelerated instruction, is allowed');

-- ----- Widths (Exhibit A.1) -----
select t_ok(not t_allowed(save_account_code('T-W1', 'Two-digit fund', '19', '51', '6319', '999', '99')), 'A fund code that is not three digits is refused');
select t_ok(not t_allowed(save_account_code('T-W2', 'Three-digit object', '199', '51', '631', '999', '99')), 'An object code that is not four digits is refused');
select t_ok(not t_allowed(save_account_code('T-W3', 'Letters in the organization', '199', '51', '6319', '99A', '99')), 'An organization code with a letter in it is refused');
select t_ok(not t_allowed(save_account_code('T-W4', 'Three-digit sub-object', '199', '51', '6319', '999', '99', '123')), 'A sub-object longer than local option code 1 allows is refused');
select t_ok(t_allowed(save_account_code('T-NOSUB', 'No sub-object at all', '199', '51', '6319', '999', '99')),
            'The sub-object is optional: local option codes are optional and of variable width');
select t_ok((select data -> 'fasrg' ? 'sub' from records where kind = 'account_code' and key = 'T-NOSUB') is false,
            'An account saved without a sub-object does not carry an empty one');

-- ----- The function code is for a cost (Exhibit A.1) -----
select t_ok(not t_allowed(save_account_code('T-COST', 'An expenditure with no function', '199', '00', '6319', '999', '99')),
            'An expenditure cannot carry function 00: the function code identifies the purpose of a cost');
select t_ok(t_allowed(save_account_code('T-REV', 'Rental revenue', '199', '00', '5744', '999', '99')),
            'Revenue is not a cost, so it may carry function 00');

-- ----- The organization code is checked for its width and nothing more (UNVERIFIED) -----
select t_ok(t_allowed(save_account_code('T-ORG', 'An organization code nobody verified', '199', '11', '6399', '742', '11')),
            'Any three-digit organization code is accepted: the state-defined list is UNVERIFIED, so nothing is enforced');

-- ----- No path can get around the requirement -----
-- As the table owner, which is stronger than as a signed-in user: not even trusted code can write an account
-- code without its segments, so a seed or a migration cannot either.
reset role;
do $$ begin
  insert into records (kind, key, name, owner_stack) values ('account_code', 'T-RAW', 'Straight into the table', 'finance');
  raise exception 'FAIL - an account code was inserted without its state account code';
exception when check_violation then
  raise notice 'ok - A direct insert with no segments is refused at the table, not only in the function';
end $$;
do $$ begin
  insert into records (kind, key, name, data, owner_stack)
    values ('account_code', 'T-RAW2', 'Bad fund, straight into the table',
            '{"fasrg":{"fund":"150","function":"51","object":"6319","org":"999","pic":"99"}}', 'finance');
  raise exception 'FAIL - an account code with an undefined fund was inserted';
exception when check_violation then
  raise notice 'ok - A direct insert with a fund the state does not define is refused at the table';
end $$;
do $$ begin
  update records set data = '{}'::jsonb where kind = 'account_code' and key = 'T-GOOD';
  raise exception 'FAIL - an account code''s segments were removed by an update';
exception when check_violation then
  raise notice 'ok - An update cannot strip the segments off an account that has them';
end $$;
select t_ok(not exists (select 1 from records where kind = 'account_code' and key in ('T-RAW', 'T-RAW2')),
            'Neither direct insert left a row behind');
set role authenticated;
select set_config('request.jwt.claim.sub', :'RAY', false);

-- Another kind of record is untouched by any of this
select t_ok(t_allowed(save_record('location', 'T-LOC', 'A location needs no account code')),
            'The guard applies to account codes only');

-- ----- Every account the stacks ship with passes -----
select t_ok(not exists (
  select 1 from records r where r.kind = 'account_code' and not (fasrg_check(r.data -> 'fasrg') ->> 'ok')::boolean),
  'Every account code in the test district passes the validator');
select t_ok((select count(*) from records where kind = 'account_code' and data -> 'fasrg' ? 'fund') >= 4,
            'The shared fixture''s accounts carry their segments');

-- ----- Bulk load -----
-- The whole code in one column, as a district exports it
select import_rows('account_codes', jsonb_build_array(
    jsonb_build_object('key', 'IMP-1', 'name', 'Imported by whole code', 'code', '199-11-6399.00-101-711'),
    jsonb_build_object('key', 'IMP-2', 'name', 'Imported by segments', 'fund', '199', 'function', '23',
                       'object', '6399', 'sub', '00', 'organization', '101', 'pic', '11')), true, 'test.csv') as imp \gset
select t_ok(t_allowed(:'imp'::jsonb), 'A chart of accounts loads in bulk');
select t_ok((select data -> 'fasrg' ->> 'pic' from records where kind = 'account_code' and key = 'IMP-1') = '11',
            'The program intent is read off the end of a whole state code');
select t_ok((select data -> 'fasrg' ->> 'object' from records where kind = 'account_code' and key = 'IMP-1') = '6399',
            'The object code is read out of a whole state code');
select t_ok((select data -> 'fasrg' ->> 'function' from records where kind = 'account_code' and key = 'IMP-2') = '23',
            'Segment columns load too');

-- A bad row stops the whole file, and the message says which segment and which rule
select import_rows('account_codes', jsonb_build_array(
    jsonb_build_object('key', 'IMP-3', 'name', 'Fine', 'code', '199-11-6399.00-101-711'),
    jsonb_build_object('key', 'IMP-4', 'name', 'Function 15 does not exist', 'code', '199-15-6399.00-101-711')), true, 'bad.csv') as badimp \gset
select t_ok(not t_allowed(:'badimp'::jsonb), 'A file with one bad account code is rejected');
select t_ok(((:'badimp'::jsonb) -> 'results' -> 1 ->> 'message') like '%A.3%', 'The rejected row names the rule it broke');
select t_ok(not exists (select 1 from records where kind = 'account_code' and key in ('IMP-3', 'IMP-4')),
            'Nothing from a rejected file is loaded, not even its good rows');
select t_ok((select status from import_batches where filename = 'bad.csv') = 'Rejected',
            'The rejected file is recorded as a batch, so there is a record of the attempt');

-- An unparseable code is a plain message, not a crash
select import_rows('account_codes', jsonb_build_array(
    jsonb_build_object('key', 'IMP-5', 'name', 'Not a code at all', 'code', 'GENERAL FUND SUPPLIES')), true, 'junk.csv') as junk \gset
select t_ok(not t_allowed(:'junk'::jsonb), 'A code that is not a state account code is rejected');
select t_ok(((:'junk'::jsonb) -> 'results' -> 0 ->> 'message') like '%fund-function-object%',
            'The message says what shape the code should be');

reset role;

-- ===== 0100: the guard refuses an entry, but never a copy =====
-- A district whose chart predates BF-01 has accounts with no state segments. The guard fired while _clone_org was
-- copying them, so no sandbox could be made -- and because opening any stack in the demo makes a sandbox first,
-- every stack in the product broke with a finance error. A clone is not an entry.
reset role;
do $$ begin
  begin
    insert into records (kind, key, name, data, owner_stack, org_id)
    values ('account_code', 'NO-SEGMENTS', 'Pre-BF-01 account', '{}', 'finance', 'a0000000-0000-0000-0000-000000000001');
    raise exception 'FAIL - an account with no state segments was entered';
  exception when check_violation then raise notice 'ok - An account with no state segments is still refused on entry';
  end;
end $$;
do $$ begin
  perform set_config('k12.cloning', 'on', true);
  insert into records (kind, key, name, data, owner_stack, org_id)
  values ('account_code', 'NO-SEGMENTS', 'Pre-BF-01 account', '{}', 'finance', 'a0000000-0000-0000-0000-000000000001');
  perform set_config('k12.cloning', '', true);
  raise notice 'ok - but the same row copies into a sandbox, so one old account cannot break every stack';
  delete from records where kind = 'account_code' and key = 'NO-SEGMENTS';
exception when others then
  perform set_config('k12.cloning', '', true);
  raise exception 'FAIL - a clone could not copy a pre-BF-01 account: %', sqlerrm;
end $$;
set role authenticated;
