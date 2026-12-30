-- 0872: what a new hire, Human Resources and the people named for the I-9 hear, once each, and what the message never says. Everyone is made up.
\i stacks/people/tests/hr_group_setup.sql
\set NIA '00000000-0000-0000-0000-000000000041'
reset role;
select set_config('k12.sis_key', repeat('k', 40), false), set_config('k12.numbers_key', repeat('n', 40), false);
update organizations set kind = 'sandbox' where id = :'A';
insert into auth.users (id) values (:'NIA');
insert into people (id, auth_user_id, full_name, title, level, employee_id, email) values (:'NIA', :'NIA', 'Nia Start', 'Teacher', 1, 'E-41', 'nia@example.com');
select (now() at time zone _tz())::date as today \gset
insert into hr_employees (person, hire_date) values (:'NIA', :'today'::date + 7);
delete from onboarding_items; delete from notifications;
insert into i9_people (person) values (:'SPEC');
select t_ok(_daily_newhire_notices() = 0, 'With nobody new there is nothing to say');
select _hire_papers(:'NIA', :'today'::date + 7);
create function pg_temp.said(p uuid, t text) returns table (title text, body text) language sql as $$ select title, body from notifications where person = p and topic = t order by created_at desc, id $$;
select t_ok(_daily_newhire_notices() = 1 and (select count(*) = 1 and bool_and(body ~ 'before your first day') from pg_temp.said(:'NIA', 'people.newhire_ready')), 'She hears once that her papers are ready');
select t_ok(_daily_newhire_notices() = 0, 'and not again the next morning');
update onboarding_items set due = :'today'::date + 1 where person = :'NIA' and paper = 'i9_1';
select t_ok(_daily_newhire_notices() = 1 and (select title ~ '1 new hire paper is due soon' and body ~ 'section 1' from pg_temp.said(:'NIA', 'people.newhire_due') limit 1), 'Two days before one is due she is reminded');
update onboarding_items set due = :'today'::date - 1 where person = :'NIA' and paper in ('i9_1', 'i9_2');
select t_ok(_daily_newhire_notices() >= 2 and exists (select 1 from pg_temp.said(:'NIA', 'people.newhire_due') where title ~ 'late'), 'and once when it is late');
select t_ok((select title ~ '2 new hire papers are late' and body ~ 'Nia Start' from pg_temp.said(:'SPEC', 'people.newhire_team')) and exists (select 1 from pg_temp.said(:'MONA', 'people.newhire_team')) and not exists (select 1 from pg_temp.said(:'CLERK', 'people.newhire_team')), 'Human Resources hears who is late');
select t_ok(_daily_newhire_notices() = 0, 'once');

-- ===== The I-9 =====
select id as f from i9_forms where person = :'NIA' \gset
select _i9_keep(x, 'Section 1', '{"status":"authorized"}', 'Nia Start', 'website') from i9_forms x where id = :'f';
update i9_forms set first_day = :'today'::date - 5 where id = :'f';
select t_ok(_daily_newhire_notices() = 1 and (select title = '1 Form I-9 needs a look' and body !~ 'Nia' and body ~ 'doesn''t say' from pg_temp.said(:'SPEC', 'people.form_look')), 'The person named hears a form needs a look, with no name and no reason');
select _i9_keep(x, 'Section 2', '{"papers":[]}', 'Sid Specialist', 'website') from i9_forms x where id = :'f';
update i9_forms set look_again_by = :'today'::date + 80 where id = :'f'; delete from notifications;
select _daily_newhire_notices(), _daily_newhire_notices();
select t_ok((select count(*) = 1 from notifications) and (select bool_and(title || body !~* 'permission|authoriz|expire|Nia') from notifications), 'Ninety days before an end date, once, and it never says what it is about');
update i9_forms set look_again_by = :'today'::date + 20 where id = :'f';
select t_ok(_daily_newhire_notices() = 1 and _daily_newhire_notices() = 0, 'again at thirty');
update settings set value = 'false' where org_id = :'A' and key = 'newhire_notices_on'; update i9_forms set look_again_by = :'today'::date - 1 where id = :'f';
select t_ok(_daily_newhire_notices() = 0, 'With the switch off nobody hears anything');
update settings set value = 'true' where org_id = :'A' and key = 'newhire_notices_on'; update organizations set kind = 'district' where id = :'A';
select t_ok(_daily_newhire_notices() = 0, 'A real district, where the I-9 is off, hears nothing of it');
select t_ok('_daily_newhire_notices' ~ '^_daily_[a-z_]+_notices$', 'The weekday morning job finds it by its name');
