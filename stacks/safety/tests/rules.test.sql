-- Safety and Security Stack, phase 1 (0260): what Texas asks, as universal data with the day each source was read.
-- Run: core/tests/run.sh stacks/safety/tests/rules.test.sql
\set STF '00000000-0000-0000-0000-0000000000e1'
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id) values (:'STF');
insert into people (id, auth_user_id, full_name, title, level, email) values
  (:'STF', :'STF', 'Sam Ortiz', 'Safety Clerk', 1, 'sam@district.example');

select t_ok((select count(*) from information_schema.tables where table_schema = 'public' and table_name in ('ss_sources', 'ss_requirements', 'ss_retention')) = 3
            and (select count(*) from information_schema.columns where table_name in ('ss_sources', 'ss_requirements', 'ss_retention') and column_name = 'org_id') = 0,
            'The rule tables are universal: none holds a district');
select t_ok((select bool_and(relrowsecurity) from pg_class where relname in ('ss_sources', 'ss_requirements', 'ss_retention')),
            'Row level security is on for all three');
select t_ok((select name from stack_catalog where app_id = 'safety') = 'Safety and Security Stack'
            and (select default_chief from stack_catalog where app_id = 'safety') = 'coo'
            and exists (select 1 from catalog_departments where department_id = 'safety' and app_id = 'safety'),
            'The stack is in the catalog as Safety and Security, under the COO until a district moves it');

-- every source says how it stands, and a source that was not read says so
select t_ok(not exists (select 1 from ss_sources where read_on is not null and coalesce(read, '') = ''),
            'A source with a day read says what was read and how');
select t_ok(not exists (select 1 from ss_sources where read_on is null and says not like 'NOT READ.%'),
            'A source that was not read opens with NOT READ');
select t_ok(not exists (select 1 from ss_sources where read_on > date '2026-12-17'),
            'No source claims a day after the design read it');
select t_ok((select count(*) from ss_sources where kind = 'Statute' and read_on is not null) >= 7
            and (select count(*) from ss_sources where kind = 'Regulation' and read_on is not null) >= 5
            and (select count(*) from ss_sources where kind = 'Agency guidance' and read_on is not null) >= 6
            and (select count(*) from ss_sources where kind = 'Records schedule' and read_on is not null) = 1,
            'Statutes, rules, agency guidance and the records schedule are each recorded with the day read');
select t_ok((select count(*) from ss_sources where read_on is null) >= 5,
            'The sources nobody read are listed too, so nothing is taken on trust');
select t_ok(not exists (select 1 from ss_sources where kind = 'Statute' and read_on is not null and read not ilike '%unofficial%'),
            'Every statute read says it came from an unofficial copy');
select t_ok((select kind from ss_sources where id = 'txssc-audit') = 'Agency guidance'
            and (select kind from ss_sources where id = 'tasb-armed') = 'Other guidance',
            'Guidance is stored as guidance, never as law');

-- every item names its source; nothing rests on a source that was not read
select t_ok((select count(*) from ss_requirements) >= 45, 'The items are loaded');
select t_ok(not exists (select 1 from ss_requirements r join ss_sources s on s.id = r.source where s.read_on is null),
            'No item rests on a source that was not read');
select t_ok(not exists (select 1 from ss_requirements r join ss_sources s on s.id = r.source
                         where s.kind in ('Agency guidance', 'Other guidance') and r.confirm is null),
            'An item from guidance always says what to confirm');
select t_ok(not exists (select 1 from ss_requirements r join ss_sources s on s.id = r.source
                         where s.kind = 'Statute' and r.confirm not like '%unofficial copy last verified May 26, 2025%'),
            'An item from a statute says the copy was unofficial and when it was last verified');
select t_ok(not exists (select 1 from ss_requirements r join ss_sources s on s.id = r.source
                         where (s.kind = 'Statute') <> (r.standing = 'Law') and s.kind in ('Statute', 'Agency guidance', 'Other guidance')),
            'Law comes only from a statute, and a statute is never filed as guidance');
select t_ok(not exists (select 1 from ss_requirements r join ss_sources s on s.id = r.source where s.kind = 'Regulation' and r.standing <> 'Rule'),
            'An item from the commissioner''s rules is filed as a rule');
select t_ok(not exists (select 1 from ss_requirements where asks ~ '\$\s?[0-9]' and confirm is null),
            'An item that states a dollar figure always says what to confirm');
select t_ok((select count(distinct topic) from ss_requirements) = 7, 'Items are filed under seven topics');
select t_ok(not exists (select 1 from ss_requirements where (cadence is null) <> (times is null) or (cadence is not null and scope is null)),
            'A dated duty says how often, how many times and whether it is the campus''s or the district''s');
select t_ok((select cadence || '/' || times || '/' || scope from ss_requirements where code = 'door.weekly') = 'Each week/1/Campus'
            and (select cadence || '/' || times || '/' || scope from ss_requirements where code = 'door.maintenance') = 'Twice a year/1/Campus'
            and (select cadence || '/' || times from ss_requirements where code = 'drill.lockdown') = 'Each semester/1'
            and (select cadence || '/' || times from ss_requirements where code = 'drill.fire') = 'Each semester/2'
            and (select cadence || '/' || times || '/' || scope from ss_requirements where code = 'audit.cycle') = 'Every three years/1/District'
            and (select cadence from ss_requirements where code = 'committee.meets') = 'Each semester and summer',
            'Doors weekly and twice a year, a lockdown drill each semester, the audit every three years, the committee each semester and summer');
select t_ok((select confirm from ss_requirements where code = 'drill.fire') ilike '%fire%',
            'The fire drill count says to confirm it with the local fire authority');
select t_ok(not exists (select 1 from ss_requirements where asks ilike '%compliant%' or label ilike '%compliant%' or confirm ilike '%compliant%')
            and not exists (select 1 from ss_sources where says ilike '%compliant%'),
            'No item or source says compliant');

-- retention: only what the schedule or the statute says; the rest waits for counsel
select t_ok((select period from ss_retention where record = 'fire_drill') = '3 years.'
            and (select series_number from ss_retention where record = 'fire_drill') = 'SD3525-02'
            and (select period from ss_retention where record = 'fire_inspection') = '5 years.',
            'Fire drill and fire inspection records carry the period the state schedule gives');
select t_ok((select count(*) from ss_retention where period = 'UNVERIFIED — LEGAL REVIEW REQUIRED') >= 5
            and not exists (select 1 from ss_retention where series_number is null and period <> 'UNVERIFIED — LEGAL REVIEW REQUIRED' and record <> 'threat_log'),
            'A record with no series in the schedule reads UNVERIFIED — LEGAL REVIEW REQUIRED');
select t_ok((select basis from ss_retention where record = 'threat_log') like '%37.115%',
            'The threat log''s period comes from the statute and says so');

-- reads and writes: signed-in people read; nobody writes; a visitor reads nothing
set role authenticated;
select set_config('request.jwt.claim.sub', :'STF', false);
select t_ok((select count(*) from ss_sources) > 0 and (select count(*) from ss_requirements) > 0 and (select count(*) from ss_retention) > 0,
            'A signed-in person reads the rules');
do $$ begin
  begin insert into ss_sources (id, citation, title, kind, url, says) values ('x', 'x', 'x', 'Statute', 'https://example.org', 'x');
        raise exception 'FAIL - a signed-in person wrote a source';
  exception when insufficient_privilege then raise notice 'ok - A signed-in person cannot add a source'; end;
  begin update ss_requirements set asks = 'x'; raise exception 'FAIL - a signed-in person changed an item';
  exception when insufficient_privilege then raise notice 'ok - A signed-in person cannot change an item'; end;
  begin update ss_retention set period = '1 day.'; raise exception 'FAIL - a signed-in person changed a retention period';
  exception when insufficient_privilege then raise notice 'ok - A signed-in person cannot change a retention period'; end;
end $$;
reset role;
set role anon;
do $$ begin
  begin perform 1 from ss_sources; raise exception 'FAIL - a visitor read the sources';
  exception when insufficient_privilege then raise notice 'ok - A visitor who is not signed in reads nothing'; end;
end $$;
reset role;
