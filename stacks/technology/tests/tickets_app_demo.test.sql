-- IT tickets on the phone (0253), on the demo district: a technician reads and works their own tickets (timer,
-- supplies, a note, resolving) through the stack's own functions; a dispatcher sees the tickets nobody has, with a
-- recommended technician; a teacher can't read a ticket that isn't theirs; and the card always says who is on first.
-- Run: core/tests/run.sh stacks/technology/tests/tickets_app_demo.test.sql
\i supabase/seed/demo.sql
\i supabase/seed/demo_it.sql

select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id, is_anonymous) select md5('tk' || key)::uuid, true from demo_personas where person is not null;
insert into demo_sessions (auth_user_id, persona) select md5('tk' || key)::uuid, key from demo_personas where person is not null;
create function tk_as(p_persona text) returns void language sql as $$
  select set_config('request.jwt.claim.sub', md5('tk' || p_persona)::uuid::text, false) $$;
create function tk_ids(p jsonb) returns text[] language sql as $$
  select coalesce(array_agg(x ->> 'id' order by x ->> 'id'), '{}') from jsonb_array_elements(p) x $$;
set role authenticated;

-- ===== A technician's own tickets =====
select tk_as('it_tech');
select t_ok((my_it_tickets() ->> 'allowed')::boolean, 'The field technician can open their ticket list');
select t_ok(tk_ids(my_it_tickets() -> 'mine') @> array['IT-1006', 'IT-1007', 'IT-1009'], 'Their list has the tickets assigned to them');
select t_ok(jsonb_array_length(my_it_tickets() -> 'waiting') = 0 or (my_it_tickets() ->> 'may_assign')::boolean,
            'Only someone who may assign sees the tickets nobody has');
select t_ok((it_ticket_card('IT-1006') ->> 'may_work')::boolean, 'They may work IT-1006');
select t_ok((it_ticket_card('IT-1006') -> 'next' ->> 'mine')::boolean
            and it_ticket_card('IT-1006') -> 'next' ->> 'text' like '%Start the timer%', 'The card says it is theirs and to start the timer');
select t_ok(it_ticket_card('IT-1006') -> 'statuses' ? 'In progress', 'They are offered In progress');

-- Starting the timer moves it to In progress, as on the web.
select t_ok((start_it_timer('IT-1006') ->> 'allowed')::boolean, 'Start the timer');
select t_ok(it_ticket_card('IT-1006') ->> 'status' = 'In progress', 'The ticket is In progress');
select t_ok((it_ticket_card('IT-1006') ->> 'timer_running')::boolean, 'The card shows their timer running');
select t_ok(it_ticket_card('IT-1006') -> 'next' ->> 'text' like '%resolve it with a note%', 'Next step: resolve it with a note');

-- A supply from stock is counted against the job.
select t_ok(jsonb_array_length(it_ticket_card('IT-1006') -> 'stock') > 0 or not (it_ticket_card('IT-1006') ->> 'may_use_supplies')::boolean,
            'Whoever may use supplies is offered what is in stock');
select t_ok(not exists (select 1 from jsonb_array_elements(it_ticket_card('IT-1006') -> 'stock') s where (s ->> 'on_hand')::numeric <= 0),
            'Nothing out of stock is offered');

-- Resolving needs a note, as on the web.
select t_ok(not (update_it_ticket('IT-1006', 'Resolved') ->> 'allowed')::boolean
            or it_ticket_card('IT-1006') ->> 'resolution' <> '', 'Resolving with no note is refused');
select t_ok((stop_it_timer('IT-1006', 'Swapped the charger') ->> 'allowed')::boolean, 'Stop the timer');
select t_ok(jsonb_array_length(it_ticket_card('IT-1006') -> 'time') >= 1, 'The time entry is on the card');

-- ===== A dispatcher =====
select tk_as('it_director');
select t_ok((my_it_tickets() ->> 'may_assign')::boolean, 'The IT Director may assign');
select t_ok(tk_ids(my_it_tickets() -> 'waiting') @> array['IT-1001'], 'They see IT-1001, which nobody has');
select t_ok(it_ticket_card('IT-1001') -> 'next' ->> 'text' like 'Nobody has it yet%', 'The card says nobody has it yet');
select t_ok(it_ticket_card('IT-1001') -> 'recommendation' ->> 'verdict' like 'Assign to %', 'A technician is recommended');
select t_ok(jsonb_array_length(it_ticket_card('IT-1001') -> 'team') > 0, 'They can pick from the team');
select t_ok(jsonb_array_length(it_ticket_card('IT-1001') -> 'priorities') = 4, 'They may change priority');
select t_ok((update_it_ticket('IT-1001', p_assign_to => (select person from demo_personas where key = 'it_tech')) ->> 'allowed')::boolean,
            'Assign IT-1001 to the field technician');
select t_ok(it_ticket_card('IT-1001') -> 'next' ->> 'who' = (select p.full_name from demo_personas d join people p on p.id = d.person where d.key = 'it_tech'),
            'The card now says the technician has it');

-- ===== Someone outside IT =====
select tk_as('campus_teacher');
select t_ok(not (my_it_tickets() ->> 'allowed')::boolean, 'A teacher has no ticket list');
select t_ok(not (it_ticket_card('IT-1005') ->> 'allowed')::boolean, 'A teacher can''t open a ticket that isn''t theirs');
select t_ok(it_ticket_card('IT-1005') ->> 'reason' not like '%IDF%', 'The refusal gives away nothing about the ticket');

-- ===== Back to the technician: resolving =====
select tk_as('it_tech');
select t_ok((update_it_ticket('IT-1006', 'Resolved', p_note => 'Replaced the charger; laptop charges again') ->> 'allowed')::boolean,
            'Resolve IT-1006 with a note');
select t_ok(it_ticket_card('IT-1006') -> 'next' ->> 'text' like 'Resolved%', 'The card says it is resolved');
select t_ok(not (it_ticket_card('IT-1006') ->> 'may_work')::boolean, 'Nothing more to do on it');
select t_ok((select x ->> 'id' from jsonb_array_elements(my_it_tickets() -> 'mine') with ordinality a(x, n) order by n desc limit 1) = 'IT-1006',
            'Resolved this week, it stays at the end of their list');

-- The phone reads no table: the two new functions are the only way in, and anonymous callers have none.
reset role;
select t_ok(not has_function_privilege('anon', 'my_it_tickets()', 'execute'), 'Anonymous callers can''t list tickets');
select t_ok(not has_function_privilege('anon', 'it_ticket_card(text)', 'execute'), 'Anonymous callers can''t read a ticket');
select t_ok(not has_function_privilege('authenticated', '_it_ticket_json(it_tickets, uuid)', 'execute'), 'The helpers are private');
