-- A district that signs itself up names its CFO before Business and Finance turns on, and only the CFO changes the finance
-- settings there (0549). The districts that were here before keep theirs.
\i supabase/seed/demo.sql
\i supabase/seed/demo_it.sql
\i supabase/seed/demo_hiring.sql
\i supabase/seed/demo_campus.sql
\i supabase/seed/demo_students.sql
\i supabase/seed/demo_learning.sql
\i supabase/seed/demo_sis.sql
\i supabase/seed/demo_payroll.sql
\i supabase/seed/demo_governance.sql
select set_config('k12.org', '', false);
create function pg_temp.google(p text) returns void language plpgsql as $$ declare u uuid := md5(p)::uuid; begin
  insert into auth.users (id, email) values (u, p) on conflict do nothing;
  perform set_config('request.jwt.claims', format('{"sub": "%s", "role": "authenticated", "is_anonymous": false, "app_metadata": {"provider": "google"}, "email": "%s"}', u, p), false), set_config('request.jwt.claim.sub', u::text, false), set_config('k12.org', '', false); end $$;
create function pg_temp.hat(p int) returns boolean language sql as $$ select t_allowed(switch_hat((select h.person_id from account_hats h join people p on p.id = h.person_id where h.auth_user_id = auth.uid() and h.org_id = current_org() and p.level = $1))) $$;
create function pg_temp.on_(p text) returns boolean language sql as $$ select exists (select 1 from org_stacks s join catalog_departments c on c.stack_id = s.stack_id where s.org_id = current_org() and c.app_id = p) $$;
create function pg_temp.is_(p uuid) returns void language plpgsql as $$ begin insert into account_hats (auth_user_id, person_id, label, active) values (auth.uid(), p, 'test', false) on conflict do nothing; perform _ok(switch_hat(p)); end $$;

-- ===== Finance stays off with no CFO named =====
select pg_temp.google('start@one.example');
select create_organization('One ISD', array['work_orders', 'business_office'], true) as r \gset
select t_ok(t_allowed(:'r'::jsonb) and pg_temp.on_('work_orders'), 'A district starts, and what it picked besides finance is on');
select t_ok(not pg_temp.on_('business_office'), 'Business and Finance stays off with no CFO named');
select t_ok(setup_board() -> 'cfo' = '{"name": null, "waits": true}', 'and the setup board says what it waits for');
select t_ok(add_stacks(array['business_office']) ->> 'needs_cfo' = 'true' and add_stacks(array['energy', 'business_office']) ->> 'needs_cfo' = 'true' and not pg_temp.on_('business_office') and not pg_temp.on_('energy'), 'Adding it again is refused, alone or with another stack');
select t_ok(not exists (select 1 from org_units where org_id = current_org() and id in ('accounts_payable', 'purchasing', 'payroll')), 'None of its offices exist yet');
select pg_temp.hat(3);
select t_ok(set_setting('prompt_pay_days', '30') ->> 'reason' = 'Only the CFO changes this, and your district has not named one yet.', 'and nobody changes a finance setting');
select pg_temp.hat(6);
update org_units set head_person = (select id from people where level = 3 and org_id = current_org()) where id = 'cfo' and org_id = current_org();
select t_ok(_cfo() is null and add_stacks(array['business_office']) ->> 'needs_cfo' = 'true', 'A Director at the head of the office is not a CFO');

-- ===== Naming one =====
select t_ok(not t_allowed(name_cfo()) and not t_allowed(name_cfo('Rae Ortiz', 'not an email')), 'A CFO has a name and a work email');
select t_ok(not t_allowed(name_cfo('Rae Ortiz', 'start@one.example')), 'and is not the System Architect''s own sign-in under another name');
select name_cfo('Rae Ortiz', 'rae@one.example') as r \gset
select t_ok((:'r'::jsonb ->> 'turned_on')::boolean and pg_temp.on_('business_office'), 'Naming the CFO turns Business and Finance on');
select t_ok(setup_board() -> 'cfo' ->> 'name' = 'Rae Ortiz' and (setup_board() -> 'cfo' ->> 'waits') = 'false', 'and the board says who it is');
select t_ok((select level = 4 and title = 'Chief Financial Officer' from people where id = _cfo()), 'They are a chief');

-- ===== Only the CFO changes the finance settings =====
insert into people (full_name, title, level, email) values ('Lee Finance', 'Director of Finance', 3, 'lee@one.example'), ('Kim Chief', 'Chief Operations Officer', 4, 'kim@one.example'), ('Sam Super', 'Superintendent', 5, 'sam@one.example');
insert into role_assignments (person_id, department_id, role) select p.id, d, 'Director' from people p, unnest(array['accounts_payable', 'purchasing', 'payroll']) d where p.email = 'lee@one.example';
insert into authority_rules (action, person_id) select 'finance.settings.set', id from people where email in ('lee@one.example', 'sam@one.example');
insert into authority_rules (action, role_min) values ('finance.settings.set', 'Director'), ('finance.board_threshold.set', 'Director');
insert into delegations (from_person, to_person, starts, ends, reason) select _cfo(), id, current_date, current_date + 5, 'Away' from people where email = 'lee@one.example';
do $$ declare e text; begin
  foreach e in array array['lee@one.example', 'kim@one.example', 'sam@one.example'] loop
    perform pg_temp.is_((select id from people where email = e));
    if set_setting('prompt_pay_days', '31') ->> 'reason' is distinct from 'Only the CFO changes this.' or check_authority(current_person_id(), 'finance.board_threshold.set') is null then raise exception 'FAIL - % changed a finance setting', e; end if;
  end loop;
  perform t_ok(true, 'Another finance role, another chief and the Superintendent do not, whatever an approval path or a stand-in says');
end $$;
select t_ok((select value from settings where org_id = current_org() and key = 'prompt_pay_days') <> '31', 'and the setting is as it was');
select pg_temp.hat(6);
select t_ok(not t_allowed(set_setting('prompt_pay_days', '31')) and not t_allowed(set_setup_choice('prompt_pay_days', '31')), 'Nor does the System Architect, there or on the setup board');
select pg_temp.is_(_cfo());
select t_ok(t_allowed(set_setting('prompt_pay_days', '31')), 'The CFO does');
select pg_temp.hat(6);
select name_cfo(p_person => (select id from people where email = 'kim@one.example'));
select t_ok(_cfo() = (select id from people where email = 'kim@one.example'), 'A new CFO is named from the staff list');
select t_ok(check_authority((select id from people where email = 'rae@one.example'), 'finance.settings.set') = 'Only the CFO changes this.', 'and the one before no longer changes them');
update people set active = false where email = 'kim@one.example';
select t_ok(_cfo() is null and pg_temp.on_('business_office'), 'When the CFO leaves, the work goes on and the settings wait for the next one');
delete from account_hats where person_id = (select id from people where email = 'lee@one.example');
select pg_temp.google('lee@one.example');
update people set auth_user_id = auth.uid() where email = 'lee@one.example';
select t_ok(current_level() = 3 and not t_allowed(name_cfo('Lee Finance', 'lee@one.example')), 'Only the System Architect, or whoever started the district, names a CFO');

-- ===== A district that starts with something else =====
select pg_temp.google('start@two.example');
select create_organization('Two ISD', array['work_orders'], true) as r \gset
select t_ok(setup_board() -> 'cfo' = '{"name": null, "waits": false}', 'A district that starts with Work Orders is not held up');
select name_cfo(p_me => true) as r \gset
select t_ok((:'r'::jsonb ->> 'turned_on') = 'false' and not pg_temp.on_('business_office'), 'It names its CFO later, here the person who set it up, and nothing it did not pick turns on');
select add_stacks(array['business_office']);
select t_ok(pg_temp.on_('business_office'), 'Then it adds Business and Finance');
select set_setup_choice('prompt_pay_days', '29');
select t_ok((select value = '29' and set_by = _cfo() from settings where org_id = current_org() and key = 'prompt_pay_days'), 'Someone who is the CFO too takes a suggested choice, and it is on file as the CFO''s');
select t_ok(current_level() = 6, 'They are back in the role they had');

-- ===== A practice district =====
insert into auth.users (id, is_anonymous) values (md5('v')::uuid, true) on conflict do nothing;
select set_config('request.jwt.claims', format('{"sub": "%s", "role": "authenticated", "is_anonymous": true}', md5('v')::uuid), false), set_config('request.jwt.claim.sub', md5('v')::uuid::text, false), set_config('k12.org', '', false);
select start_practice('Practice', array['business_office']);
select t_ok(not pg_temp.on_('business_office'), 'A practice district waits for a CFO the same way');
select name_cfo('A Real Person', 'real@person.example') as r \gset
select t_ok(:'r'::jsonb ->> 'name' = 'Casey Moreno (made up)' and pg_temp.on_('business_office'), 'Its CFO is made up');
select t_ok(not exists (select 1 from people where full_name like '%Real Person%' or email = 'real@person.example') and not exists (select 1 from audit_log where detail::text like '%Real Person%'), 'and a name a visitor types is not kept');
select t_ok(t_allowed(set_setup_choice('prompt_pay_days', '28')), 'The visitor acts as the CFO on the setup board');

-- ===== Districts that were here before =====
select t_ok(not exists (select 1 from organizations where kind in ('demo') and cfo_required), 'The demo keeps its own finance chief and rules');
select set_config('request.jwt.claims', '', false), set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
select t_ok(check_authority((select person_id from authority_rules where action = 'finance.settings.set' and person_id is not null limit 1), 'finance.settings.set') is null, 'and its CFO still changes them');
