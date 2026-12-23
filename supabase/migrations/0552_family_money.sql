-- 0552: fees, fines and lunch money (docs/work-orders/2026-12-23-families-and-students.md). Module `student`.
--
-- What a student owes, what is in their lunch account, and a way for a parent to pay. No real money moves here:
--   - No payment company is connected, and no card number is asked for, sent or kept anywhere in K12 Stack.
--   - family_payments can hold practice payments only (a check on the table), and only the demo or a practice copy can make one.
--   - In a real district the family sees what is owed and is told to pay at the campus. The district decides the payment company, who
--     holds the account and who pays the card fee before that changes.
--   - Nothing here is posted to the ledger, and nothing is refunded here. Refunds and releases stay on the website, by the business office.
-- Who sees it: a parent whose right to be told things is open, family invited to see fees, the campus office, and a student of 18.
-- A student under 18 is not shown money. A student is never blocked from anything here because of what is owed.
-- FREE AND REDUCED-PRICE MEALS: K12 Stack keeps no meal benefit status. There is no column for it, the file that loads balances has
-- none, and there is no list of meals, so nothing here can show it or hint at it.
-- What a district may charge for, and what it may do about a debt: UNVERIFIED — LEGAL REVIEW REQUIRED.

insert into capabilities (key, app_id, area, label, description, sensitive, sort, record_class) values
  ('sis.fees.manage', 'student_records', 'Fees and lunch', 'Keep fees, fines and lunch balances', 'Add a fee or fine, take back a mistake, record one paid at the office, and see lunch balances, at your own campuses.', true, 96, 'student'),
  ('sis.fees.waive', 'student_records', 'Fees and lunch', 'Waive a fee or fine', 'Let a family off a fee or fine that someone else added, with the reason.', true, 97, 'student'),
  ('sis.events.manage', 'student_records', 'Calendar', 'Keep the school events families see', 'Add, change and take off events at your own campuses.', false, 98, null)
on conflict (key) do nothing;
insert into sis_role_defaults (base, capability)
  select b, 'sis.fees.manage' from unnest(array['Administrative Assistant', 'Assistant Principal', 'Principal', 'Specialist', 'Manager', 'Assistant Director', 'Director']) b
  union all select b, 'sis.fees.waive' from unnest(array['Assistant Principal', 'Principal', 'Assistant Director', 'Director']) b
  union all select b, 'sis.events.manage' from unnest(array['Administrative Assistant', 'Assistant Principal', 'Principal', 'Specialist', 'Manager', 'Assistant Director', 'Director']) b
on conflict do nothing;
insert into sis_setting_defaults (key, value, basis, category, label, value_type, owner) values
  ('family_fees_view', 'true', 'District choice.', 'Parent portal', 'Families see fees, fines and lunch balances', 'boolean', 'department:student_services'),
  ('family_lunch_most', '200', 'District choice.', 'Parent portal', 'The most lunch money a family may add at one time, in dollars', 'number', 'department:student_services')
on conflict (key) do nothing;
select _sis_setup(id) from organizations;
select set_config('k12.org', '', false);

-- ================================================================== tables
create table student_charges (
  id uuid primary key default gen_random_uuid(), student uuid not null references students(id), campus uuid not null references records(id),
  kind text not null check (kind in ('Fee', 'Fine', 'Lost item', 'Damaged item')), what text not null check (length(trim(what)) between 1 and 120),
  amount numeric(10, 2) not null check (amount > 0 and amount <= 5000), due_on date, loss uuid references checkout_losses(id), ref text check (length(ref) <= 60),
  status text not null default 'Open' check (status in ('Open', 'Paid', 'Waived', 'Taken back')),
  added_by uuid references people(id), added_at timestamptz not null default now(),
  closed_by uuid references people(id), closed_at timestamptz, closed_why_enc bytea, paid_how text check (paid_how in ('Cash', 'Check', 'Another system', 'Practice payment')),
  check ((status = 'Open') = (closed_at is null)), check ((status = 'Paid') = (paid_how is not null))
);
comment on column student_charges.what is 'What the family reads, such as "Library book, late". Not a note about the student.';
create table lunch_accounts (
  student uuid primary key references students(id), balance numeric(10, 2) not null default 0, loaded numeric(10, 2), loaded_as_of timestamptz, updated_at timestamptz not null default now()
);
comment on table lunch_accounts is 'The balance the lunch system sent, plus what was added here since. No meal benefit status, on purpose (0552).';
create table family_payments (
  id uuid primary key default gen_random_uuid(), no int not null, guardian uuid not null references guardians(id), student uuid not null references students(id), total numeric(10, 2) not null check (total > 0),
  status text not null default 'Started' check (status in ('Started', 'Paid', 'Declined', 'Stopped')), practice boolean not null default true,
  mark text not null, started_at timestamptz not null default now(), ended_at timestamptz,
  constraint family_payments_practice_only check (practice), check ((status = 'Started') = (ended_at is null))
);
comment on constraint family_payments_practice_only on family_payments is 'No real payment can be stored until the district connects a payment company. Taking this off is a new migration and the owner''s decision.';
create table family_payment_lines (
  id uuid primary key default gen_random_uuid(), payment uuid not null references family_payments(id), charge uuid references student_charges(id), lunch boolean not null default false, what text not null, amount numeric(10, 2) not null check (amount > 0),
  check (lunch = (charge is null))
);
create table lunch_entries (
  id uuid primary key default gen_random_uuid(), student uuid not null references students(id), kind text not null check (kind in ('Balance from the lunch system', 'Added by family')), amount numeric(10, 2) not null, balance numeric(10, 2) not null,
  payment uuid references family_payments(id), at timestamptz not null default clock_timestamp(), entered_by uuid references people(id)
);
do $$ declare t text; begin
  foreach t in array array['student_charges', 'lunch_accounts', 'family_payments', 'family_payment_lines', 'lunch_entries'] loop
    perform _org_table(t::regclass); perform _legal_hold_guard_on(t::regclass);
  end loop;
end $$;
revoke all on student_charges, lunch_accounts, family_payments, family_payment_lines, lunch_entries from public, anon, authenticated;
create index on student_charges (org_id, student, status);
create unique index on student_charges (org_id, loss) where status <> 'Taken back' and loss is not null;
create unique index on student_charges (org_id, ref) where ref is not null;
create unique index on family_payments (org_id, no);
create unique index on family_payments (org_id, guardian, mark);
create unique index on family_payments (org_id, guardian, student) where status = 'Started';
create index on lunch_entries (org_id, student, at desc);
create index on family_payment_lines (payment);

-- ================================================================== who may see and pay
-- 'pay', 'view' or null. A parent whose right to be told things is open may do both; invited family only what the parent ticked.
create function _family_money_right(p_student uuid, p_guardian uuid) returns text language plpgsql stable security definer set search_path to 'public' as $$
declare g family_access_grants; st students;
begin
  if p_guardian is null or not coalesce((select (value #>> '{}')::boolean from settings where key = 'family_fees_view'), true) then return null; end if;
  if exists (select 1 from student_guardians where student = p_student and guardian = p_guardian and active) then
    return case when coalesce((_parent_permissions(p_student, p_guardian) -> 'permissions' -> 'receive_information' ->> 'access')::boolean, false) then 'pay' end;
  end if;
  select * into st from students where id = p_student;
  select * into g from family_access_grants where student = p_student and guardian = p_guardian and active order by created_at desc limit 1;
  if g.id is null or (_age_on(st.birth_date) >= 18 and g.student_confirmed_at is null)
     or exists (select 1 from student_restricted_contacts c join guardians x on lower(x.email) = c.email where c.student = p_student and c.active and x.id = p_guardian) then return null; end if;
  return case when 'fees_pay' = any (g.scopes) then 'pay' when 'fees_view' = any (g.scopes) then 'view' end;
end $$;

-- 'practice' in the demo and in a visitor's or district's practice copy; 'off' everywhere else
create function _family_pay_mode() returns text language sql stable security definer set search_path to 'public' as $$
  select case when exists (select 1 from organizations where id = current_org() and (kind in ('demo', 'sandbox') or practice)) then 'practice' else 'off' end
$$;

create function _fees_staff(p_student uuid, p_cap text default 'sis.fees.manage') returns boolean language sql stable security definer set search_path to 'public' as $$
  select coalesce(_student_staff(p_student, p_cap), false)
$$;

-- ================================================================== the family pays
create function start_family_payment(p_student uuid, p_charges uuid[] default '{}', p_lunch numeric default null, p_mark text default null) returns jsonb language plpgsql security definer set search_path to 'public' as $$
declare me uuid := current_guardian_id(); p family_payments; c student_charges; total numeric := 0; ids uuid[] := coalesce(p_charges, '{}'); most numeric; mk text := nullif(trim(coalesce(p_mark, '')), '');
begin
  if me is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in to the family portal.'); end if;
  if coalesce(_family_money_right(p_student, me), '') <> 'pay' then
    return refuse('student.payment.start', 'You can''t pay for this student here. Contact the campus office.', format('guardian %s, student %s', me, p_student)); end if;
  if _family_pay_mode() <> 'practice' then return jsonb_build_object('allowed', false, 'reason', 'Your district doesn''t take payments here yet. You can pay at the campus office.'); end if;
  if mk is null or length(mk) > 80 then return jsonb_build_object('allowed', false, 'reason', 'Open the screen again and pay from there.'); end if;
  select * into p from family_payments where guardian = me and mark = mk;
  if p.id is not null then return jsonb_build_object('allowed', true, 'payment', p.id, 'total', p.total, 'again', true); end if;
  if p_lunch is not null and (p_lunch <= 0 or p_lunch <> round(p_lunch, 2)) then return jsonb_build_object('allowed', false, 'reason', 'Enter an amount in dollars and cents.'); end if;
  most := coalesce((select (value #>> '{}')::numeric from settings where key = 'family_lunch_most'), 200);
  if p_lunch > most then return jsonb_build_object('allowed', false, 'reason', format('You can add up to %s at one time.', _gc_money(most))); end if;
  if p_lunch is not null and not exists (select 1 from students where id = p_student and status = 'enrolled') then return jsonb_build_object('allowed', false, 'reason', 'This student isn''t enrolled, so lunch money can''t be added.'); end if;
  if array_length(ids, 1) is null and p_lunch is null then return jsonb_build_object('allowed', false, 'reason', 'Choose what to pay.'); end if;
  if exists (select 1 from unnest(ids) i left join student_charges x on x.id = i and x.student = p_student and x.status = 'Open' where x.id is null) then
    return jsonb_build_object('allowed', false, 'reason', 'Something here was paid or changed already. Look at the list again.'); end if;
  -- One payment at a time for each child: starting again puts the unfinished one away
  update family_payments set status = 'Stopped', ended_at = now() where guardian = me and student = p_student and status = 'Started';
  perform pg_advisory_xact_lock(hashtext('family_payments' || current_org()::text));
  select coalesce(sum(amount), 0) + coalesce(p_lunch, 0) into total from student_charges where id = any (ids);
  insert into family_payments (no, guardian, student, total, mark) values ((select coalesce(max(no), 1000) + 1 from family_payments), me, p_student, total, mk) returning * into p;
  insert into family_payment_lines (payment, charge, what, amount) select p.id, x.id, x.what, x.amount from student_charges x where x.id = any (ids);
  if p_lunch is not null then insert into family_payment_lines (payment, lunch, what, amount) values (p.id, true, 'Lunch money', p_lunch); end if;
  perform write_audit('student.payment.start', 'Allowed', format('practice payment %s by guardian %s', p.no, me));
  return jsonb_build_object('allowed', true, 'payment', p.id, 'total', p.total);
end $$;

-- What the payment company's answer will do one day, done by hand for practice: paid, declined, or stopped.
create function finish_practice_payment(p_payment uuid, p_answer text) returns jsonb language plpgsql security definer set search_path to 'public' as $$
declare me uuid := current_guardian_id(); p family_payments; l record; b numeric;
begin
  select * into p from family_payments where id = p_payment and guardian = me for update;
  if me is null or p.id is null then return refuse('student.payment.finish', 'That payment isn''t yours, or it is no longer there.', p_payment::text); end if;
  if p_answer is null or p_answer not in ('Paid', 'Declined', 'Stopped') then return jsonb_build_object('allowed', false, 'reason', 'Choose how the practice payment ends.'); end if;
  if p.status <> 'Started' then
    if p.status = p_answer then return jsonb_build_object('allowed', true, 'status', p.status, 'again', true); end if;
    return jsonb_build_object('allowed', false, 'reason', 'That payment is already finished.'); end if;
  if _family_pay_mode() <> 'practice' then return jsonb_build_object('allowed', false, 'reason', 'Practice payments are only for the demo.'); end if;
  if p_answer = 'Paid' then
    if coalesce(_family_money_right(p.student, me), '') <> 'pay' then return refuse('student.payment.finish', 'You can''t pay for this student here. Contact the campus office.', p.id::text); end if;
    if p.started_at < now() - interval '30 minutes' then
      update family_payments set status = 'Stopped', ended_at = now() where id = p.id;
      return jsonb_build_object('allowed', false, 'reason', 'That took too long, so nothing was paid. Start again.'); end if;
    perform 1 from student_charges c join family_payment_lines x on x.charge = c.id where x.payment = p.id order by c.id for update of c;
    if exists (select 1 from family_payment_lines x left join student_charges c on c.id = x.charge where x.payment = p.id and not x.lunch and (c.status is distinct from 'Open' or c.amount <> x.amount))
       or p.total <> (select sum(amount) from family_payment_lines where payment = p.id) then
      update family_payments set status = 'Stopped', ended_at = now() where id = p.id;
      return jsonb_build_object('allowed', false, 'reason', 'Something in this payment was paid or changed while you were here. Nothing was paid. Look at the list again.'); end if;
    update student_charges set status = 'Paid', paid_how = 'Practice payment', closed_at = now() where id in (select charge from family_payment_lines where payment = p.id and charge is not null);
    for l in select * from family_payment_lines where payment = p.id and lunch loop
      insert into lunch_accounts (student, balance) values (p.student, l.amount) on conflict (student) do update set balance = lunch_accounts.balance + excluded.balance, updated_at = now() returning balance into b;
      insert into lunch_entries (student, kind, amount, balance, payment) values (p.student, 'Added by family', l.amount, b, p.id);
    end loop;
  end if;
  update family_payments set status = p_answer, ended_at = now() where id = p.id;
  perform write_audit('student.payment.finish', 'Allowed', format('practice payment %s: %s', p.no, lower(p_answer)));
  return jsonb_build_object('allowed', true, 'status', p_answer, 'say', case p_answer when 'Paid' then format('Practice payment %s is done. No real money moved.', p.no) when 'Declined' then 'That is what a declined card looks like. Nothing was paid.' else 'Stopped. Nothing was paid.' end);
end $$;

-- ================================================================== the campus office
create function add_student_charge(p_student uuid, p_kind text, p_what text, p_amount numeric, p_due date default null, p_loss uuid default null) returns jsonb language plpgsql security definer set search_path to 'public' as $$
declare s students; l checkout_losses; id_ uuid;
begin
  select * into s from students where id = p_student;
  if s.id is null or not _fees_staff(s.id) then return refuse('student.charge.add', 'You keep fees for students at your own campuses.', p_student::text); end if;
  if p_kind is null or p_kind not in ('Fee', 'Fine', 'Lost item', 'Damaged item') then return jsonb_build_object('allowed', false, 'reason', 'Choose what kind it is.'); end if;
  if nullif(trim(coalesce(p_what, '')), '') is null or length(trim(p_what)) > 120 then return jsonb_build_object('allowed', false, 'reason', 'Say what it is for, in a few words the family will read.'); end if;
  if p_amount is null or p_amount <= 0 or p_amount > 5000 or p_amount <> round(p_amount, 2) then return jsonb_build_object('allowed', false, 'reason', 'Enter an amount between 1 cent and $5,000.'); end if;
  if p_loss is not null then
    select * into l from checkout_losses where id = p_loss and student = s.id and status = 'Recorded';
    if l.id is null then return jsonb_build_object('allowed', false, 'reason', 'That lost or damaged item was taken back.'); end if;
    if exists (select 1 from student_charges where loss = p_loss and status <> 'Taken back') then return jsonb_build_object('allowed', false, 'reason', 'The family has been asked to pay for that already.'); end if;
  end if;
  insert into student_charges (student, campus, kind, what, amount, due_on, loss, added_by) values (s.id, s.campus, p_kind, trim(p_what), p_amount, p_due, p_loss, current_person_id()) returning id into id_;
  perform write_audit('student.charge.add', 'Allowed', format('%s for student %s', lower(p_kind), s.local_id));
  return jsonb_build_object('allowed', true, 'id', id_);
end $$;

create function close_student_charge(p_id uuid, p_as text, p_why text default null, p_how text default null) returns jsonb language plpgsql security definer set search_path to 'public' as $$
declare c student_charges; me uuid := current_person_id(); w text := nullif(trim(coalesce(p_why, '')), '');
begin
  select * into c from student_charges where id = p_id for update;
  if c.id is null or not _fees_staff(c.student, case when p_as = 'Waived' then 'sis.fees.waive' else 'sis.fees.manage' end) then
    return refuse('student.charge.close', case when p_as = 'Waived' then 'A principal waives a fee or fine.' else 'You keep fees for students at your own campuses.' end, p_id::text); end if;
  if c.status <> 'Open' then return jsonb_build_object('allowed', false, 'reason', format('That one is already %s.', lower(c.status))); end if;
  if p_as is null or p_as not in ('Paid', 'Waived', 'Taken back') then return jsonb_build_object('allowed', false, 'reason', 'Choose what happened.'); end if;
  if p_as = 'Waived' and c.added_by = me then return refuse('student.charge.close', 'You added this one, so someone else has to waive it. If it was a mistake, take it back.', p_id::text); end if;
  if p_as <> 'Paid' and w is null then return jsonb_build_object('allowed', false, 'reason', 'Say why.'); end if;
  if p_as = 'Paid' and (p_how is null or p_how not in ('Cash', 'Check', 'Another system')) then return jsonb_build_object('allowed', false, 'reason', 'Say how it was paid.'); end if;
  update student_charges set status = p_as, closed_by = me, closed_at = now(), closed_why_enc = sis_encrypt(w), paid_how = case when p_as = 'Paid' then p_how end where id = c.id;
  perform write_audit('student.charge.close', 'Allowed', format('%s: %s', c.id, lower(p_as)));
  return jsonb_build_object('allowed', true);
end $$;

-- ================================================================== loading a file
create function _fees_student(p_args jsonb) returns students language sql stable security definer set search_path to 'public' as $$
  select s.* from students s where s.local_id = _cell(p_args, 'student') and s.campus = any (student_campus_scope(current_person_id())) limit 1
$$;
create function student_lunch_balance_row(p_args jsonb) returns jsonb language plpgsql security definer set search_path to 'public' as $$
declare s students; b numeric; as_of timestamptz; since numeric;
begin
  if not has_capability(current_person_id(), 'sis.fees.manage') then return refuse('student.lunch.load', 'The campus office or Student Services loads lunch balances.'); end if;
  s := _fees_student(p_args);
  if s.id is null then return jsonb_build_object('allowed', false, 'reason', 'No student at your campuses has that number.'); end if;
  begin b := _cell(p_args, 'balance')::numeric(10, 2); as_of := coalesce(_cell(p_args, 'as_of')::timestamp at time zone _tz(), now()); exception when others then return jsonb_build_object('allowed', false, 'reason', 'Balance is a number, and the time looks like 2026-08-14 15:30.'); end;
  if b is null then return jsonb_build_object('allowed', false, 'reason', 'Enter the balance.'); end if;
  if as_of > now() + interval '1 day' then return jsonb_build_object('allowed', false, 'reason', 'The balance is dated in the future.'); end if;
  if exists (select 1 from lunch_accounts where student = s.id and loaded_as_of > as_of) then return jsonb_build_object('allowed', false, 'reason', 'A newer balance is already here for this student.'); end if;
  select coalesce(sum(amount), 0) into since from lunch_entries where student = s.id and kind = 'Added by family' and at > as_of;
  insert into lunch_accounts (student, balance, loaded, loaded_as_of) values (s.id, b + since, b, as_of) on conflict (student) do update set balance = excluded.balance, loaded = excluded.loaded, loaded_as_of = excluded.loaded_as_of, updated_at = now();
  insert into lunch_entries (student, kind, amount, balance, entered_by) values (s.id, 'Balance from the lunch system', b, b + since, current_person_id());
  return jsonb_build_object('allowed', true, 'said', s.local_id);
end $$;
create function student_charge_row(p_args jsonb) returns jsonb language plpgsql security definer set search_path to 'public' as $$
declare s students; r jsonb; rf text := left(_cell(p_args, 'ref'), 60); amt numeric; d date;
begin
  if not has_capability(current_person_id(), 'sis.fees.manage') then return refuse('student.charge.load', 'The campus office or Student Services loads fees and fines.'); end if;
  s := _fees_student(p_args);
  if s.id is null then return jsonb_build_object('allowed', false, 'reason', 'No student at your campuses has that number.'); end if;
  if rf is null then return jsonb_build_object('allowed', false, 'reason', 'Give each one your own number, so loading the file again doesn''t charge a family twice.'); end if;
  if exists (select 1 from student_charges where ref = rf) then return jsonb_build_object('allowed', true, 'said', rf || ' was already here'); end if;
  begin amt := _cell(p_args, 'amount')::numeric; d := _cell(p_args, 'due')::date; exception when others then return jsonb_build_object('allowed', false, 'reason', 'Amount is a number and due is a date like 2026-08-14.'); end;
  r := add_student_charge(s.id, coalesce((select k from unnest(array['Fee', 'Fine', 'Lost item', 'Damaged item']) k where lower(k) = lower(_cell(p_args, 'kind'))), _cell(p_args, 'kind')), _cell(p_args, 'what'), amt, d);
  if not (r ->> 'allowed')::boolean then return r; end if;
  update student_charges set ref = rf where id = (r ->> 'id')::uuid;
  return jsonb_build_object('allowed', true, 'said', rf);
end $$;

-- ================================================================== the staff screen: Fees and lunch
create function student_fees_screen(p_args jsonb) returns jsonb language plpgsql stable security definer set search_path to 'public' as $$
declare me uuid := current_person_id(); scope uuid[] := student_campus_scope(current_person_id()); s students; a lunch_accounts; waive boolean := has_capability(me, 'sis.fees.waive'); rows jsonb; done jsonb; lost jsonb; q text := lower(trim(coalesce(p_args ->> 'q', '')));
begin
  if not has_capability(me, 'sis.fees.manage') then return null; end if;
  if p_args ->> 'ref' is not null then
    select * into s from students where id::text = p_args ->> 'ref' and campus = any (scope);
    if s.id is null then return null; end if;
    select * into a from lunch_accounts where student = s.id;
    select jsonb_agg(_gc_row(jsonb_build_object('id', c.id, 'title', c.what, 'value', _gc_money(c.amount), 'detail', concat_ws(' · ', c.kind, 'Added ' || _gc_day((c.added_at at time zone _tz())::date), case when c.due_on is not null then 'Due ' || _gc_day(c.due_on) end),
        'status', case when c.due_on < _access_today() then 'Past due' end, 'tone', case when c.due_on < _access_today() then 'warn' end,
        'actions', jsonb_build_array(
          _gc_a('paid', 'Paid at the office', 'close_student_charge', jsonb_build_object('p_id', c.id, 'p_as', 'Paid'), jsonb_build_array(_gc_f('p_how', 'How', 'choice', true, 'Cash', jsonb_build_object('options', _gc_words(array['Cash', 'Check', 'Another system'])))), '{"intro":"This records that the campus has the money. It doesn''t put it in the bank or the ledger.","done":"Recorded."}'),
          _gc_a('back', 'Take it back', 'close_student_charge', jsonb_build_object('p_id', c.id, 'p_as', 'Taken back'), jsonb_build_array(_gc_f('p_why', 'What was wrong', 'text', true)), '{"done":"Taken back.","style":"destructive"}'))
          || case when waive and c.added_by is distinct from me then jsonb_build_array(_gc_a('waive', 'Waive it', 'close_student_charge', jsonb_build_object('p_id', c.id, 'p_as', 'Waived'), jsonb_build_array(_gc_f('p_why', 'Why', 'text', true)), '{"done":"Waived."}')) else '[]'::jsonb end)) order by c.due_on nulls last, c.added_at)
      into rows from student_charges c where c.student = s.id and c.status = 'Open';
    select jsonb_agg(_gc_row(jsonb_build_object('id', c.id, 'title', c.what, 'value', _gc_money(c.amount), 'status', c.status, 'detail', concat_ws(' · ', c.kind, _gc_day((c.closed_at at time zone _tz())::date), c.paid_how, _family_words(c.closed_why_enc)))) order by c.closed_at desc) into done from (select * from student_charges where student = s.id and status <> 'Open' order by closed_at desc limit 50) c;
    select jsonb_agg(_gc_row(jsonb_build_object('id', l.id, 'title', j ->> 'name', 'value', _gc_money(l.amount), 'detail', concat_ws(' · ', l.kind, l.label),
        'actions', jsonb_build_array(_gc_a('charge', 'Ask the family to pay', 'add_student_charge', jsonb_build_object('p_student', s.id, 'p_kind', l.kind || ' item', 'p_loss', l.id),
          jsonb_build_array(_gc_f('p_what', 'What the family reads', 'text', true, left(l.kind || ': ' || (j ->> 'name'), 120)), _gc_f('p_amount', 'Amount', 'number', true, l.amount::text, '{"as":"number"}'), _gc_f('p_due', 'Due', 'date')), '{"done":"Added. The family can see it."}')))) order by l.recorded_at desc) into lost
      from checkout_losses l join checkouts k on k.id = l.checkout, lateral _checkout_json(k) j where l.student = s.id and l.status = 'Recorded' and not exists (select 1 from student_charges x where x.loss = l.id and x.status <> 'Taken back');
    return jsonb_build_object('title', s.first_name || ' ' || s.last_name, 'intro', format('Grade %s, %s.', s.grade, (select name from records where id = s.campus)), 'private', true,
      'tiles', jsonb_build_array(_gc_tile('Owed', _gc_money((select coalesce(sum(amount), 0) from student_charges where student = s.id and status = 'Open'))),
        _gc_tile('Lunch account', case when a.student is null then 'None' else _gc_money(a.balance) end, null, case when a.loaded_as_of is not null then 'Balance sent ' || _gc_when(a.loaded_as_of) end)),
      'actions', jsonb_build_array(_gc_a('add', 'Add a fee or fine', 'add_student_charge', jsonb_build_object('p_student', s.id),
        jsonb_build_array(_gc_f('p_kind', 'Kind', 'choice', true, 'Fee', jsonb_build_object('options', _gc_words(array['Fee', 'Fine', 'Lost item', 'Damaged item']))), _gc_f('p_what', 'What the family reads', 'text', true, null, '{"help":"A few words, such as Library book, late. Not a note about the student."}'),
          _gc_f('p_amount', 'Amount', 'number', true, null, '{"as":"number"}'), _gc_f('p_due', 'Due', 'date')), '{"done":"Added. The family can see it.","style":"primary"}')),
      'sections', jsonb_build_array(_gc_sec('Owed now', rows, 'Nothing is owed.')) || case when lost is not null then jsonb_build_array(_gc_sec('Lost or damaged, not asked for yet', lost, null, '{"footer":"Nobody is charged until you ask the family to pay."}')) else '[]'::jsonb end
        || jsonb_build_array(_gc_sec('Closed', done, 'Nothing yet.', '{"footer":"K12 Stack doesn''t keep who gets free or reduced-price meals, so a lunch balance here says nothing about it."}')));
  end if;
  select jsonb_agg(_gc_row(jsonb_build_object('id', z.id, 'title', z.last_name || ', ' || z.first_name, 'detail', format('Grade %s · %s', z.grade, z.campus), 'value', case when z.owed > 0 then _gc_money(z.owed) end, 'status', case when z.late then 'Past due' end, 'tone', case when z.late then 'warn' end,
      'open', jsonb_build_object('screen', 'Fees and lunch', 'ref', z.id))) order by z.last_name, z.first_name) into rows
    from (select x.id, x.last_name, x.first_name, x.grade, r.name campus, coalesce(sum(c.amount), 0) owed, coalesce(bool_or(c.due_on < _access_today()), false) late
            from students x join records r on r.id = x.campus left join student_charges c on c.student = x.id and c.status = 'Open'
           where x.campus = any (scope) and case when q = '' then exists (select 1 from student_charges o where o.student = x.id and o.status = 'Open') else x.status = 'enrolled' and (lower(x.first_name || ' ' || x.last_name) like '%' || replace(replace(q, '%', ''), '_', '\_') || '%' or lower(x.local_id) = q) end
           group by x.id, r.name order by x.last_name, x.first_name limit 200) z;
  return jsonb_build_object('intro', 'What students at your campuses owe, and their lunch accounts. Families see their own on their phone.', 'private', true, 'search', jsonb_build_object('prompt', 'Find a student by name or number', 'q', p_args ->> 'q'),
    'note', case when _family_pay_mode() = 'practice' then 'Payments in this district are practice. No real money moves.' else 'Families can''t pay here yet. Your district has to choose a payment company first.' end,
    'tiles', jsonb_build_array(_gc_tile('Owed at your campuses', _gc_money((select coalesce(sum(amount), 0) from student_charges c join students x on x.id = c.student where c.status = 'Open' and x.campus = any (scope)))),
      _gc_tile('Lunch accounts below zero', (select count(*) from lunch_accounts l join students x on x.id = l.student where l.balance < 0 and x.status = 'enrolled' and x.campus = any (scope))::text, null, 'Find the student to see one')),
    'sections', jsonb_build_array(_gc_sec(case when q = '' then 'Students who owe something' else 'Students' end, rows, case when q = '' then 'No one owes anything.' else 'No student matches that.' end)));
end $$;

select _register_provider('screen', 'student.fees', 'student', 'student_fees_screen(jsonb)', 'student_records/Fees and lunch');
select _register_provider('import_row', 'student.lunch_balances', 'student', 'student_lunch_balance_row(jsonb)', 'lunch_balances');
select _register_provider('import_row', 'student.student_charges', 'student', 'student_charge_row(jsonb)', 'student_charges');
insert into app_menu_screens (stack, screen, needs) values
  ('student_records', 'Fees and lunch', array['cap:sis.fees.manage']::text[]);
select _register_app_screen('student_records', 'Fees and lunch', 'Student Records', 'Fees and lunch', 'fork.knife', '_app_menu_may(text,text)', 89);
insert into app_stack_imports (stack, kind) values ('student_records', 'lunch_balances'), ('student_records', 'student_charges') on conflict do nothing;
insert into import_kinds (kind, title, description, who, columns, sort) values
  ('lunch_balances', 'Lunch account balances', 'What is in each student''s lunch account, from your lunch system. Load it as often as you like: the newest balance is the one shown, plus anything a family added after it. There is no column for free or reduced-price meals, on purpose: K12 Stack doesn''t keep it, so leave it out of the file.', 'Campus office, for its own campus; Student Services for every campus', '[{"name": "student", "required": true, "type": "student number", "help": "", "example": "DEMO-S0101"}, {"name": "balance", "required": true, "type": "number", "help": "In dollars. Below zero if the student owes.", "example": "18.50"}, {"name": "as_of", "required": false, "type": "date and time YYYY-MM-DD HH:MM", "help": "When your lunch system wrote it. Blank means now.", "example": "2026-08-14 15:30"}]'::jsonb, 172),
  ('student_charges', 'Fees and fines', 'What families owe now. Each one has your own number, so loading the file again never charges a family twice.', 'Campus office, for its own campus; Student Services for every campus', '[{"name": "ref", "required": true, "type": "text", "help": "Your own number for this charge.", "example": "FEE-2041"}, {"name": "student", "required": true, "type": "student number", "help": "", "example": "DEMO-S0101"}, {"name": "kind", "required": true, "type": "Fee | Fine | Lost item | Damaged item", "help": "", "example": "Fee"}, {"name": "what", "required": true, "type": "text", "help": "The family reads this. A few words, and nothing about the student.", "example": "Yearbook"}, {"name": "amount", "required": true, "type": "number", "help": "In dollars.", "example": "22"}, {"name": "due", "required": false, "type": "date YYYY-MM-DD", "help": "", "example": "2026-09-30"}]'::jsonb, 173)
on conflict (kind) do update set title = excluded.title, description = excluded.description,
  who = excluded.who, columns = excluded.columns, sort = excluded.sort;
select _hand_functions_to_app();
