-- Transportation Stack, phase 1 (0231): what the rules ask, as universal data with the day each source was read.
-- Run: core/tests/run.sh stacks/transportation/tests/rules.test.sql
\set STF '00000000-0000-0000-0000-0000000000e1'
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id) values (:'STF');
insert into people (id, auth_user_id, full_name, title, level, email) values
  (:'STF', :'STF', 'Tess Rowe', 'Transportation Clerk', 1, 'tess@district.example');

select t_ok((select count(*) from information_schema.tables where table_schema = 'public' and table_name in ('tr_sources', 'tr_requirements')) = 2
            and (select count(*) from information_schema.columns where table_name in ('tr_sources', 'tr_requirements') and column_name = 'org_id') = 0,
            'The rule tables are universal: neither holds a district');
select t_ok((select bool_and(relrowsecurity) from pg_class where relname in ('tr_sources', 'tr_requirements')),
            'Row level security is on for both');

-- every source says how it stands, and a source that was not read says so
select t_ok(not exists (select 1 from tr_sources where read_on is not null and coalesce(read, '') = ''),
            'A source with a day read says what was read and how');
select t_ok(not exists (select 1 from tr_sources where read_on is null and says not like 'NOT READ.%'),
            'A source that was not read opens with NOT READ');
select t_ok(not exists (select 1 from tr_sources where read_on > date '2026-12-13'),
            'No source claims a day after this build read it');
select t_ok((select count(*) from tr_sources where kind = 'Statute' and read_on is not null) >= 5
            and (select count(*) from tr_sources where kind = 'Regulation' and read_on is not null) >= 2
            and (select count(*) from tr_sources where kind = 'Agency guidance' and read_on is not null) >= 1
            and (select count(*) from tr_sources where kind = 'Provider terms' and read_on is not null) = 3,
            'Statutes, rules, guidance and the map providers'' terms are each recorded with the day read');
select t_ok((select read_on from tr_sources where id = 'tec-34') = date '2026-12-13'
            and (select read_on from tr_sources where id = 'tec-48.151') = date '2026-12-13'
            and (select read_on from tr_sources where id = 'tc-547.701') = date '2026-12-13'
            and (select read_on from tr_sources where id = 'tc-521.022') = date '2026-12-13'
            and (select read_on from tr_sources where id = 'tac-37-14') = date '2026-12-13',
            'Educ. Code ch. 34 and 48.151, Trans. Code 547.701 and 521.022 and 37 TAC ch. 14 were read on 2026-12-13');
select t_ok((select kind from tr_sources where id = 'tea-handbook-2023') = 'Agency guidance',
            'The TEA handbook is stored as guidance, never as law');

-- every item names its source; nothing rests on a source that was not read
select t_ok((select count(*) from tr_requirements) >= 40, 'The items are loaded');
select t_ok(not exists (select 1 from tr_requirements r join tr_sources s on s.id = r.source where s.read_on is null),
            'No item rests on a source that was not read');
select t_ok(not exists (select 1 from tr_requirements r join tr_sources s on s.id = r.source
                         where s.kind in ('Agency guidance', 'Provider terms') and r.confirm is null),
            'An item from guidance or a provider''s terms always says what to confirm');
select t_ok(not exists (select 1 from tr_requirements r join tr_sources s on s.id = r.source where s.read like '%summar%' and r.confirm is null),
            'An item read through a summary always says what to confirm');
select t_ok(not exists (select 1 from tr_requirements where asks ~ '\$\s?[0-9]' and confirm is null),
            'An item that states a dollar figure always says Pause and confirm');
select t_ok((select count(distinct topic) from tr_requirements) = 6, 'Items are filed under six topics');
select t_ok(exists (select 1 from tr_requirements where code = 'elig.two_miles' and cite = '48.151(b)(1)' and asks like '%two or more miles%shortest route%public roads%'),
            'The two-mile rule is recorded as 48.151(b)(1) reads');
select t_ok(exists (select 1 from tr_requirements where code = 'report.seat_belts_once' and cite = '547.701(f)' and confirm is not null),
            'The one-time seat belt report of 547.701(f) is recorded, for a person to confirm');
select t_ok(exists (select 1 from tr_requirements where code = 'driver.points' and confirm like '%tables%'),
            'The driver penalty point tables were not read, and the item says so');
select t_ok(not exists (select 1 from tr_requirements where asks ilike '%compliant%' or label ilike '%compliant%'),
            'No item says compliant');

-- reads and writes: signed-in people read; nobody writes; a visitor reads nothing
set role authenticated;
select set_config('request.jwt.claim.sub', :'STF', false);
select t_ok((select count(*) from tr_sources) > 0 and (select count(*) from tr_requirements) > 0, 'A signed-in person reads the rules');
do $$ begin
  begin insert into tr_sources (id, citation, title, kind, url, says) values ('x', 'x', 'x', 'Statute', 'https://example.org', 'x');
        raise exception 'FAIL - a signed-in person wrote a source';
  exception when insufficient_privilege then raise notice 'ok - A signed-in person cannot add a source'; end;
  begin update tr_requirements set asks = 'x'; raise exception 'FAIL - a signed-in person changed an item';
  exception when insufficient_privilege then raise notice 'ok - A signed-in person cannot change an item'; end;
end $$;
reset role;
set role anon;
do $$ begin
  begin perform 1 from tr_sources; raise exception 'FAIL - a visitor read the sources';
  exception when insufficient_privilege then raise notice 'ok - A visitor who is not signed in reads nothing'; end;
end $$;
reset role;
