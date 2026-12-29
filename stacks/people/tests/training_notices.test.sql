-- 0809: people are told about required training when it is asked of them, before it is due and once when it is past due; a supervisor hears
-- each week who of their staff is past due. Everyone here is made up; no message leaves the database.
\i stacks/people/tests/hr_group_setup.sql
reset role;
select set_config('k12.org', :'A', false);
select (now() at time zone _tz())::date as today \gset
update people set email = lower(split_part(full_name, ' ', 1)) || '@example.org' where id in (:'PRIN', :'TINA', :'NED', :'OTTO');
delete from training_records; delete from training_requirements;
update hr_employees set hire_date = :'today'::date - 400;
-- Tina and Ned report to Pat by position; Otto's role names nobody
create function pg_temp.said(p uuid, t text) returns text language sql as $$ select coalesce(string_agg(title || ' | ' || body, ' || ' order by created_at, title), '') from notifications where person = p and topic = t $$;
create function pg_temp.due(d int) returns table(m int, dd int) language sql as $$ select extract(month from current_date + d)::int, extract(day from current_date + d)::int $$;

-- ===== What was asked for before is not announced again =====
insert into training_requirements (id, title, audience, due_month, due_day, renews) select 'OLD', 'Old training', 'Teachers', m, least(dd, 28), 'Once' from pg_temp.due(-40);
select _daily_training_notices();
select t_ok(pg_temp.said(:'TINA', 'people.training_due') = '' and pg_temp.said(:'TINA', 'people.training_assigned') = '', 'A training that was past due before this went live sends the person nothing');

-- ===== Asked for today =====
-- the dates are moved through the function that works them out, so the test holds on any day of the year
create or replace function _training_rows(p_person uuid default null) returns table(person uuid, name text, job text, email text, id text, title text, basis text, renews text, due date, completed_on date, source text, status text)
language sql stable security definer set search_path = public as $$
  select p.id, p.full_name, p.title, p.email, r.id, r.title, r.basis, r.renews, d.due, x.completed_on, x.source,
         case when x.completed_on is not null then 'Complete' when d.due < (now() at time zone _tz())::date then 'Overdue' when d.due <= (now() at time zone _tz())::date + 30 then 'Due soon' else 'To do' end
    from people p join hr_employees h on h.person = p.id join training_requirements r on r.active and (r.audience = 'All staff' or (r.audience = 'Teachers' and p.title = 'Teacher'))
    cross join lateral (select (current_setting('my.due')::jsonb ->> r.id)::date as due) d
    left join lateral (select t.completed_on, t.source from training_records t where t.person = p.id and t.requirement = r.id limit 1) x on true
   where p.active and d.due is not null and (p_person is null or p.id = p_person) $$;
delete from notifications; delete from training_notices; delete from training_requirements;
set role authenticated; select pg_temp.as_(:'SPEC');
select save_training_requirement('T-far', 'Bus safety', 'District policy', 'Teachers', 5, 1, 'Yearly');
select save_training_requirement('T-near', 'First aid', 'District policy', 'Teachers', 5, 1, 'Yearly');
reset role;
select set_config('my.due', jsonb_build_object('T-far', :'today'::date + 90, 'T-near', :'today'::date + 10)::text, false);
select _daily_training_notices();
select t_ok(pg_temp.said(:'TINA', 'people.training_assigned') = format('Required training for you: 2 trainings | First aid, due %s. Bus safety, due %s. Open My day to start.', to_char(:'today'::date + 10, 'FMMonth FMDD'), to_char(:'today'::date + 90, 'FMMonth FMDD')), 'Someone given two trainings gets one message with both dates');
select t_ok(pg_temp.said(:'OTTO', 'people.training_assigned') = '', 'and nobody it isn''t for');
select t_ok((select link = '#/campus/my-day' from notifications where person = :'TINA' limit 1), 'It opens My day');
select _daily_training_notices();
select t_ok((select count(*) from notifications where person = :'TINA') = 1, 'The next morning says nothing more');

-- ===== Before the date, once =====
select set_config('my.due', jsonb_build_object('T-far', :'today'::date + 14, 'T-near', :'today'::date + 10)::text, false);
update training_notices set told = jsonb_set(told, '{T-far,due}', to_jsonb(:'today'::date + 14));   -- time has passed
select _daily_training_notices(); select _daily_training_notices();
select t_ok(pg_temp.said(:'TINA', 'people.training_due') = format('A required training is due soon | Bus safety, due %s. If you finished it somewhere else, send Human Resources the certificate.', to_char(:'today'::date + 14, 'FMMonth FMDD')), 'Two weeks before the date they are reminded, once');
select t_ok(exists (select 1 from email_outbox where to_email = 'tina@example.org' and kind = 'notification:people.training_due'), 'by email too');

-- ===== Finished, or past due =====
insert into training_records (person, requirement, completed_on) values (:'TINA', 'T-near', :'today'::date);
select set_config('my.due', jsonb_build_object('T-far', :'today'::date - 1, 'T-near', :'today'::date - 2)::text, false);
update training_notices set told = jsonb_set(jsonb_set(told, '{T-far,due}', to_jsonb(:'today'::date - 1)), '{T-near,due}', to_jsonb(:'today'::date - 2));
delete from notifications;
select _daily_training_notices();
select t_ok(pg_temp.said(:'TINA', 'people.training_due') like '1 required training is past due | Bus safety, was due %' and pg_temp.said(:'TINA', 'people.training_due') !~ 'First aid', 'Past due is said for the one still owed, not the one that is done');
select t_ok(pg_temp.said(:'NED', 'people.training_due') like '2 required trainings are past due | First aid, was due % Bus safety, was due %', 'Someone who owes both hears of both in one message');

-- ===== The supervisor, once a week =====
select t_ok(pg_temp.said(:'PRIN', 'people.training_team') = '2 people on your staff are past due on required training | Ned Newhire (2 trainings), Tina Teacher. Ask them to finish it this week.', 'The principal hears who of their own staff is past due');
select t_ok((select count(*) from notifications where topic = 'people.training_team') = 1, 'and nobody else does');
delete from notifications;
select _daily_training_notices();
select t_ok(not exists (select 1 from notifications), 'The next day neither says it again');
update training_notices set told = told || '{"*week": "2026-01-05"}' where person = :'PRIN';
select _daily_training_notices();
select t_ok((select count(*) = 1 and min(topic) = 'people.training_team' from notifications), 'The next week the supervisor hears again; the person doesn''t');

-- ===== A new year's date, a wider group, someone new =====
delete from notifications;
delete from training_records;
select set_config('my.due', jsonb_build_object('T-near', :'today'::date + 5)::text, false);
select _daily_training_notices();
select t_ok(pg_temp.said(:'TINA', 'people.training_due') like 'A required training is due soon | First aid,%', 'A new date is a new reminder');
set role authenticated; select pg_temp.as_(:'SPEC');
select save_training_requirement('T-near', 'First aid', 'District policy', 'All staff', 5, 1, 'Yearly');
reset role; delete from notifications;
select set_config('my.due', jsonb_build_object('T-near', :'today'::date + 5)::text, false);
select _daily_training_notices();
select t_ok(pg_temp.said(:'OTTO', 'people.training_assigned') like 'Required training for you: 1 training | First aid,%' and pg_temp.said(:'TINA', 'people.training_assigned') = '', 'Asked of more people, it is new only to the ones who hadn''t it');
delete from notifications;
insert into training_requirements (id, title, audience, due_month, due_day) values ('T-std', 'Safety basics', 'All staff', 5, 1);
update hr_employees set hire_date = :'today'::date - 1 where person = :'NED';
select set_config('my.due', jsonb_build_object('T-std', :'today'::date + 60)::text, false);
select _daily_training_notices();
select t_ok((select count(*) = 1 and min(person::text) = :'NED' from notifications), 'A new hire is told what is asked of them; the others already know');

-- ===== Off =====
delete from notifications; delete from training_notices;
update settings set value = 'false' where org_id = :'A' and key = 'training_notices_on';
select t_ok(_daily_training_notices() = 0 and not exists (select 1 from notifications), 'With the switch off nobody is told anything');
select t_ok(not has_function_privilege('authenticated', '_daily_training_notices()', 'execute') and not has_table_privilege('authenticated', 'training_notices', 'select'), 'Nobody signed in can run it or read what was sent');
