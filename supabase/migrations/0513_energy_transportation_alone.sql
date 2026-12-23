-- 0513: Energy Management and Transportation, each by itself.
--
-- Energy alone: a bill could never be sent for payment, because the vendor and the account code live in a stack that is off;
-- and readings for many meters had to be loaded one meter at a time.
-- Transportation alone: there could be no riders at all, since students come from Student Records; nobody could ask for a trip
-- bus without an account code only Finance can add; naming a credential made every driver Not ready with no way to show one;
-- and depots, bell times and the inspection checklist had to be typed.

create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception 'energy and transportation alone: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

-- ===================================================================== Energy: paying a bill in another program
alter table utility_bills add column paid_on date, add column payment_reference text;
alter table utility_bills drop constraint utility_bills_status_check;
alter table utility_bills add constraint utility_bills_status_check check (status in ('Received', 'Flagged', 'Reviewed', 'Payment requested', 'Paid'));

do $do$
begin
  -- With Finance off the vendor and the account are the other program's numbers, kept as they are for the file that goes there
  perform pg_temp.swap('save_utility_provider(text,text[],text,text,text)', $x$  if nullif(trim(p_vendor_key), '') is not null and not exists$x$, $x$  if nullif(trim(p_vendor_key), '') is not null and _stack_on('finance') and not exists$x$);
  perform pg_temp.swap('save_utility_account(text,text,text,text,text,integer,text,text)', $x$  if nullif(trim(p_ledger_account), '') is not null and not exists$x$, $x$  if nullif(trim(p_ledger_account), '') is not null and _stack_on('finance') and not exists$x$);
  perform pg_temp.swap('request_bill_payment(uuid)', $x$  if p.vendor_key is null then return refuse$x$, $x$  if b.status in ('Payment requested', 'Paid') then return refuse('energy.bill.request_payment', 'This bill was already sent for payment.'); end if;
  if b.amount <= 0 then return refuse('energy.bill.request_payment', 'Nothing is due on this bill.'); end if;
  if not _stack_on('finance') then
    -- 0513: no requisition in a stack nobody here can open. The bill waits in Bills to pay until its payment is recorded
    update utility_bills set status = 'Payment requested' where id = p_bill;
    perform _publish('energy.bill.payment_requested', jsonb_build_object('bill', p_bill, 'amount', b.amount), null);
    return jsonb_build_object('allowed', true, 'status', 'Payment requested', 'outside', true);
  end if;
  if p.vendor_key is null then return refuse$x$);
  perform pg_temp.swap('energy_bills_overview()', $x$'ready', p.vendor_key is not null and a.ledger_account is not null,$x$, $x$'ready', not _stack_on('finance') or (p.vendor_key is not null and a.ledger_account is not null),
                  'vendor_key', p.vendor_key, 'ledger_account', a.ledger_account, 'service_address', a.service_address, 'paid_on', b.paid_on, 'payment_reference', b.payment_reference,$x$);
  perform pg_temp.swap('energy_bills_overview()', $x$'me', current_person_id(),$x$, $x$'me', current_person_id(), 'pays_here', _stack_on('finance'),$x$);
end $do$;

create function record_bill_paid(p_bill uuid, p_reference text, p_paid_on date default null, p_amount numeric default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('energy.bill.request_payment', 'energy'); b utility_bills; d date := coalesce(p_paid_on, _access_today());
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into b from utility_bills where id = p_bill for update;
  if not found then return refuse('energy.bill.paid', 'No such bill.'); end if;
  if _stack_on('finance') then return refuse('energy.bill.paid', 'Business and Finance pays this bill. Its requisition says where it is.'); end if;
  if b.status = 'Paid' then
    if b.payment_reference = trim(p_reference) then return a || jsonb_build_object('already', true); end if;
    return refuse('energy.bill.paid', 'This bill is already marked paid.'); end if;
  if b.status = 'Flagged' then return refuse('energy.bill.paid', 'This bill is flagged. Someone other than the person who entered it reviews it first.'); end if;
  if coalesce(trim(p_reference), '') = '' then return refuse('energy.bill.paid', 'Give the check, voucher or payment number.'); end if;
  if d > _access_today() or d < b.period_start then return refuse('energy.bill.paid', 'Check the day it was paid.'); end if;
  if p_amount is not null and p_amount <> b.amount then return refuse('energy.bill.paid', format('The bill is for $%s and the payment is $%s. Ask finance which is right first.', to_char(b.amount, 'FM999,999,990.00'), to_char(p_amount, 'FM999,999,990.00'))); end if;
  update utility_bills set status = 'Paid', paid_on = d, payment_reference = trim(p_reference) where id = b.id;
  return a || jsonb_build_object('already', false);
end $$;
create function _load_bill_payment(r jsonb) returns text language plpgsql security definer set search_path = public as $$
declare n int; bid uuid; res jsonb; acct text := _cell(r, 'account_number'); inv text := _cell(r, 'invoice_number'); e date := _cell(r, 'period_end')::date;
begin
  if inv is null and e is null then raise exception 'Give the invoice number or the last day of the service period.'; end if;
  select count(*), min(b.id::text)::uuid into n, bid from utility_bills b join utility_accounts a on a.id = b.account
   where a.account_no = acct and (inv is null or b.invoice_number = inv) and (e is null or b.period_end = e);
  if n = 0 then raise exception 'There is no such bill for account %.', acct; end if;
  if n > 1 then raise exception 'More than one bill for account % fits. Give the last day of the service period too.', acct; end if;
  res := _ok(record_bill_paid(bid, _cell(r, 'reference'), _cell(r, 'paid_on')::date, _cell(r, 'amount')::numeric));
  return 'Bill ' || acct || case when (res ->> 'already')::boolean then ' was already marked paid' else ' is paid' end;
end $$;

-- ===================================================================== Transportation: riders with no Student Records
-- The rider is still one student record, the only kind there is (principle 1). With Student Records off, nobody else keeps it,
-- so a Transportation Manager or above loads the few facts a ride needs: number, name, grade, campus. No birth date, address,
-- guardian or plan is asked for. Turning Student Records on ends this at once, and it finds the same students by number.
insert into authority_rules (org_id, action, role_min, note)
  select id, 'transportation.rider.load', 'Manager', 'Transportation Manager and above load who rides, while Student Records is off' from organizations;
update authority_rules set department = 'transportation' where action = 'transportation.rider.load'
   and exists (select 1 from org_units u where u.org_id = authority_rules.org_id and u.id = 'transportation');
alter table students alter column birth_date drop not null;      -- save_student still asks for it
comment on column students.birth_date is 'Null only for a rider Transportation loaded while Student Records was off (0513)';

create function tr_load_rider(p_student_id text, p_first text, p_last text, p_grade text, p_campus text, p_status text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('transportation.rider.load', 'transportation'); s students; loc uuid; no text := trim(coalesce(p_student_id, '')); gone boolean := lower(trim(coalesce(p_status, ''))) ~ '^(withdrawn|inactive|left|moved|graduated|no)'; new_ boolean := false; why text;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if _stack_on('student') then return refuse('transportation.rider.load', 'Student Records keeps who is enrolled. Press Bring in enrolled students.'); end if;
  if no = '' then return refuse('transportation.rider.load', 'Give the student''s number.'); end if;
  select * into s from students where local_id = no for update;
  if gone then
    if s.id is null then return a || jsonb_build_object('gone', true); end if;
    if not _stack_on('learning') then update students set status = 'withdrawn', withdrawn_on = coalesce(withdrawn_on, _tr_today()) where id = s.id; end if;
    perform _tr_rider_gone(current_org(), s.id, null);
    return a || jsonb_build_object('gone', true);
  end if;
  begin loc := _find_place(p_campus); exception when raise_exception then why := sqlerrm; end;
  if why is not null then return refuse('transportation.rider.load', why); end if;
  if loc is null then return refuse('transportation.rider.load', 'Give the campus the student goes to.'); end if;
  if not _tr_campus_ok(loc) then return refuse('transportation.rider.load', format('%s is not on the org chart as a campus yet. Load it on Schools and buildings.', (select name from records where id = loc))); end if;
  if s.id is null then
    if coalesce(trim(p_first), '') = '' or coalesce(trim(p_last), '') = '' then return refuse('transportation.rider.load', 'Give the first and last name of a new rider.'); end if;
    insert into students (local_id, first_name, last_name, grade, campus, status, created_by)
      values (no, left(trim(p_first), 80), left(trim(p_last), 80), nullif(trim(p_grade), ''), loc, 'enrolled', current_person_id()) returning * into s;
    new_ := true;
  elsif not _stack_on('learning') then      -- where Teaching and Learning keeps the student, only the ride changes
    update students set first_name = coalesce(left(nullif(trim(p_first), ''), 80), first_name), last_name = coalesce(left(nullif(trim(p_last), ''), 80), last_name), grade = coalesce(nullif(trim(p_grade), ''), grade),
      campus = loc, status = 'enrolled', withdrawn_on = null where id = s.id;
  else loc := s.campus;
  end if;
  perform _tr_rider_seen(current_org(), s.id, loc, null);
  return a || jsonb_build_object('id', (select id from tr_riders where student = s.id), 'new', new_);   -- never a name in the answer or the log
end $$;

do $do$
begin
  -- Student Records decides who else reads a student. With it off, Transportation reads the riders it loaded and nobody else
  perform pg_temp.swap('student_share(text,jsonb)', $x$  if not coalesce(on_, s.default_on) then return$x$, $x$  if not coalesce(on_, s.default_on) and not (on_ is null and p_key = 'transportation.riders' and not _stack_on('student')) then return$x$);
  perform pg_temp.swap('student_share(text,jsonb)', $x$  insert into sensitive_access_log$x$, $x$  if not coalesce(on_, s.default_on) then
    select coalesce(jsonb_agg(x), '[]') into out from jsonb_array_elements(out) x where exists (select 1 from tr_riders r where r.student::text = x ->> 'student');
  end if;
  insert into sensitive_access_log$x$);
  perform pg_temp.swap('tr_sync_riders()', $x$  sh := student_share('transportation.riders', '{}');$x$, $x$  if not _stack_on('student') then return refuse('transportation.route.manage', 'Student Records is off, so there is no list to bring in. Load Bus riders from your student system on Import, or press Add a rider.'); end if;
  sh := student_share('transportation.riders', '{}');$x$);
  perform pg_temp.swap('tr_save_driver(uuid,uuid,uuid,text,text)', $x$'A driver is a person who works in the Transportation department. Human Resource adds the person; then name them here.'$x$,
    $x$'A driver is a person who works in the Transportation department. ' || case when _stack_on('people') then 'Human Resource' else 'A System Architect' end || ' adds the person; then name them here.'$x$);

  -- ---------- credentials with no Human Resource: a name the district lists and nobody has on file is Missing, not a fault in a list no one can open
  perform pg_temp.swap('_tr_driver_check(uuid,date)', $x$case when ct.id is null then 'Not in Human Resource''s list'$x$, $x$case when ct.id is null and _stack_on('people') then 'Not in Human Resource''s list'$x$);

  -- ---------- a trip's account as plain text, when there is no chart of accounts here
  alter table tr_trips alter column account drop not null;
  alter table tr_trips add column account_text text;
  alter table tr_trips add constraint tr_trips_one_account check ((account is null) <> (nullif(trim(account_text), '') is null));
  perform pg_temp.swap('tr_request_trip(jsonb)', $x$  if acct is null then return refuse$x$, $x$  if acct is null and not _stack_on('finance') then
    if length(trim(coalesce(f ->> 'account', ''))) not between 2 and 100 then return refuse('transportation.trip.request', 'Give the budget account that pays for the trip, as your finance office writes it.'); end if;
  elsif acct is null then return refuse$x$);
  perform pg_temp.swap('tr_request_trip(jsonb)', $x$wheelchair, miles, account, requested_by)$x$, $x$wheelchair, miles, account, account_text, requested_by)$x$);
  perform pg_temp.swap('tr_request_trip(jsonb)', $x$wcn, mi, acct, me)$x$, $x$wcn, mi, acct, case when acct is null then trim(f ->> 'account') end, me)$x$);
  perform pg_temp.swap('_tr_trip_row(tr_trips)', $x$'account_name', (select name from records where id = t.account),$x$, $x$'account_name', coalesce((select name from records where id = t.account), t.account_text),$x$);
  perform pg_temp.swap('tr_decide_trip(text,boolean,text)', $x$'account', t.account,$x$, $x$'account', coalesce(t.account::text, t.account_text),$x$);
  perform pg_temp.swap('tr_cancel_trip(text,text)', $x$'account', t.account,$x$, $x$'account', coalesce(t.account::text, t.account_text),$x$);
  perform pg_temp.swap('tr_complete_trip(text,numeric,numeric,text)', $x$'account', t.account,$x$, $x$'account', coalesce(t.account::text, t.account_text),$x$);
end $do$;

-- What a driver holds, while there is no Human Resource to keep it. The same record HR would keep, so turning Human Resource
-- on finds it there. Managers name who drives already; they may not do this once Human Resource is on. No licence number is asked for
create function tr_save_driver_credential(p_driver uuid, p_credential text, p_expires date default null, p_issued date default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('transportation.driver.manage', 'transportation'); d tr_drivers; t text := trim(coalesce(p_credential, '')); k text;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if _stack_on('people') then return refuse('transportation.driver.manage', 'Human Resource keeps credentials. Ask them to record it.'); end if;
  select * into d from tr_drivers where id = p_driver;
  if not found then return refuse('transportation.driver.manage', 'No such driver.'); end if;
  if t = '' then return refuse('transportation.driver.manage', 'Name the credential.'); end if;
  if p_issued > _tr_today() or p_expires <= p_issued then return refuse('transportation.driver.manage', 'Check the dates: it was issued before today and expires after that.'); end if;
  select id into k from credential_types where lower(t) in (lower(id), lower(name)) limit 1;
  if k is null then
    k := trim(both '-' from left(upper(regexp_replace(t, '[^A-Za-z0-9]+', '-', 'g')), 30));
    if k !~ '^[A-Z0-9][A-Z0-9_-]{1,30}$' then return refuse('transportation.driver.manage', 'Give the credential a longer name.'); end if;
    insert into credential_types (id, name, kind, basis) values (k, left(t, 120), 'License', 'Entered by Transportation. A district choice.') on conflict do nothing;
  end if;
  if exists (select 1 from employee_credentials where person = d.person and credential_type = k and expires is not distinct from p_expires) then return a || jsonb_build_object('type', k, 'already', true); end if;
  insert into employee_credentials (person, credential_type, issued, expires, entered_by) values (d.person, k, p_issued, p_expires, current_person_id());
  return a || jsonb_build_object('type', k, 'already', false);
end $$;
create function _load_driver_credential(r jsonb) returns text language plpgsql security definer set search_path = public as $$
declare d uuid; res jsonb;
begin
  select dr.id into d from tr_drivers dr join people p on p.id = dr.person where p.employee_id = _cell(r, 'employee_id');
  if d is null then raise exception 'There is no driver with employee id %. Load Bus drivers first.', _cell(r, 'employee_id'); end if;
  res := _ok(tr_save_driver_credential(d, _cell(r, 'credential'), _cell(r, 'expires')::date, _cell(r, 'issued')::date));
  return _cell(r, 'employee_id') || ': ' || (res ->> 'type') || case when (res ->> 'already')::boolean then ' was already on file' else ' on file' end;
end $$;

do $do$
begin
  perform pg_temp.swap('_import_row(text,jsonb)', $x$  when 'transportation_riders' then return _load_rider(r);$x$, $x$  when 'transportation_riders' then
    if not _stack_on('student') then
      res := _ok(tr_load_rider(_cell(r,'student_id'), _cell(r,'first_name'), _cell(r,'last_name'), _cell(r,'grade'), _cell(r,'campus_key'), _cell(r,'status')));
      if (res ->> 'gone')::boolean then return 'Student ' || _cell(r,'student_id') || ' no longer rides'; end if;
      if _cell(r,'run') is null and _cell(r,'stop') is null then return 'Student ' || _cell(r,'student_id') || ' is a rider, with no run yet'; end if;
    end if;
    if _cell(r,'run') is null or _cell(r,'stop') is null then raise exception 'Give the run and the stop.'; end if;
    return _load_rider(r);
  when 'driver_credentials' then return _load_driver_credential(r);
  when 'transportation_depots' then
    perform _ok(tr_save_depot((select id from tr_depots where lower(name) = lower(_cell(r,'name'))), _cell(r,'name'), _cell(r,'address'), _cell(r,'latitude')::numeric, _cell(r,'longitude')::numeric));
    return 'Depot ' || _cell(r,'name');
  when 'transportation_bell_times' then
    perform _ok(tr_save_tier((select id from tr_tiers where lower(name) = lower(_cell(r,'tier'))), _cell(r,'tier'), _cell(r,'morning_bell'), _cell(r,'afternoon_bell'),
      (select array_agg(_find_place(c)) from unnest(string_to_array(_cell(r,'campuses'), ';')) c where trim(c) <> ''), _cell(r,'note')));
    return 'Bell times ' || _cell(r,'tier');
  when 'transportation_checklist' then
    v := (select id from tr_inspection_items where lower(kind) = lower(_cell(r,'kind')) and lower(label) = lower(_cell(r,'item')));
    perform _ok(tr_save_inspection_item(v, initcap(split_part(_cell(r,'kind'), '-', 1)) || '-trip', _cell(r,'item'), coalesce(_yes(r,'critical'), false), _cell(r,'order')::int));
    return _cell(r,'kind') || ': ' || _cell(r,'item');
  when 'utility_bill_payments' then return _load_bill_payment(r);
  when 'meter_readings' then
    perform _ok(load_meter_readings(_cell(r,'meter_number'), jsonb_build_array(jsonb_strip_nulls(jsonb_build_object('at', _cell(r,'read_at')::timestamp at time zone tz, 'value', _cell(r,'value'), 'demand', _cell(r,'demand'))))));
    return 'Meter ' || _cell(r,'meter_number') || ' at ' || _cell(r,'read_at');$x$);
end $do$;

-- The sheets, as scripts/import_spec.py has them: transportation_riders driver_credentials transportation_depots transportation_bell_times transportation_checklist utility_bill_payments meter_readings
insert into import_kinds (kind, title, description, who, columns, sort) values
  ('transportation_riders', 'Bus riders', 'Which run and stop each student rides. Load the runs first. A student has one morning and one afternoon run; a new row for the same direction replaces the old one. Where Student Records is on, bring the riders list from it first and leave the names blank. Where it is off, this sheet also says who the riders are: give the name, the grade and the campus, and nothing else about a student.', 'Transportation (Specialist and above). Where Student Records is off, Manager and above', '[{"name": "student_id", "required": true, "type": "text", "help": "The district''s student number.", "example": "S100245"}, {"name": "run", "required": false, "type": "run name", "help": "Blank for a rider with no run yet, where Student Records is off.", "example": "Riverbend north, morning"}, {"name": "route", "required": false, "type": "route name", "help": "Only needed when two runs share a name.", "example": ""}, {"name": "stop", "required": false, "type": "stop name", "help": "A stop the run makes.", "example": "Elm and 3rd"}, {"name": "starts_on", "required": false, "type": "date YYYY-MM-DD", "help": "Blank means today.", "example": "2026-08-12"}, {"name": "first_name", "required": false, "type": "text", "help": "Only where Student Records is off.", "example": ""}, {"name": "last_name", "required": false, "type": "text", "help": "Only where Student Records is off.", "example": ""}, {"name": "grade", "required": false, "type": "text", "help": "Only where Student Records is off.", "example": ""}, {"name": "campus_key", "required": false, "type": "location key or name", "help": "Only where Student Records is off.", "example": ""}, {"name": "status", "required": false, "type": "Enrolled | Withdrawn", "help": "Only where Student Records is off. Withdrawn ends the ride.", "example": ""}]'::jsonb, 95),
  ('driver_credentials', 'Driver credentials', 'What each driver holds and when it runs out, such as a licence or a physical. Load Bus drivers first. Then name the ones a driver must have in Settings. No licence number is asked for. Where Human Resource is on, it keeps these.', 'Transportation (Manager and above), where Human Resource is off', '[{"name": "employee_id", "required": true, "type": "text", "help": "HR id.", "example": "E20318"}, {"name": "credential", "required": true, "type": "text", "help": "The name you use for it.", "example": "School bus certificate"}, {"name": "expires", "required": false, "type": "date YYYY-MM-DD", "help": "Blank for one that does not run out.", "example": "2027-05-31"}, {"name": "issued", "required": false, "type": "date YYYY-MM-DD", "help": "", "example": ""}]'::jsonb, 108),
  ('transportation_depots', 'Bus depots', 'Where the buses are kept.', 'Transportation (Specialist and above)', '[{"name": "name", "required": true, "type": "text", "help": "", "example": "North yard"}, {"name": "address", "required": false, "type": "text", "help": "", "example": "1200 Depot Road"}, {"name": "latitude", "required": false, "type": "number", "help": "Both or neither.", "example": "29.7601"}, {"name": "longitude", "required": false, "type": "number", "help": "", "example": "-95.3701"}]'::jsonb, 109),
  ('transportation_bell_times', 'Bell times', 'Groups of campuses that start and end together.', 'Transportation (Specialist and above)', '[{"name": "tier", "required": true, "type": "text", "help": "A name for the group.", "example": "Elementary"}, {"name": "morning_bell", "required": false, "type": "time 07:30", "help": "Give one bell or both.", "example": "07:45"}, {"name": "afternoon_bell", "required": false, "type": "time 15:30", "help": "", "example": "15:05"}, {"name": "campuses", "required": true, "type": "location keys or names", "help": "Put semicolons between them.", "example": "RBE;CPE"}, {"name": "note", "required": false, "type": "text", "help": "", "example": ""}]'::jsonb, 110),
  ('transportation_checklist', 'Bus inspection checklist', 'What a driver checks before and after a trip. A critical item that fails takes the bus out of service.', 'Transportation (Specialist and above)', '[{"name": "kind", "required": true, "type": "Pre-trip | Post-trip", "help": "", "example": "Pre-trip"}, {"name": "item", "required": true, "type": "text", "help": "", "example": "Brakes hold"}, {"name": "critical", "required": false, "type": "yes | no", "help": "Blank means no.", "example": "yes"}, {"name": "order", "required": false, "type": "number", "help": "", "example": "10"}]'::jsonb, 111),
  ('utility_bill_payments', 'Utility bills paid', 'The bills your finance office has paid. Each is marked Paid here, so it is not sent twice.', 'Energy Management (Specialist and above), where Business and Finance is off', '[{"name": "account_number", "required": true, "type": "utility account number", "help": "", "example": "100045-2"}, {"name": "invoice_number", "required": false, "type": "text", "help": "This, the last day of service, or both.", "example": "INV-8841"}, {"name": "period_end", "required": false, "type": "date YYYY-MM-DD", "help": "The last day of the service period.", "example": ""}, {"name": "reference", "required": true, "type": "text", "help": "The check, voucher or payment number.", "example": "CK-90112"}, {"name": "paid_on", "required": false, "type": "date YYYY-MM-DD", "help": "Blank means today.", "example": "2026-11-18"}, {"name": "amount", "required": false, "type": "money", "help": "Checked against the bill.", "example": ""}]'::jsonb, 112),
  ('meter_readings', 'Meter readings', 'Readings for many meters at once. A reading for the same meter and time replaces the one on file.', 'Energy Management (Clerk and above)', '[{"name": "meter_number", "required": true, "type": "meter number", "help": "", "example": "M-55120"}, {"name": "read_at", "required": true, "type": "date and time YYYY-MM-DD HH:MM", "help": "In the district''s own time.", "example": "2026-11-04 14:00"}, {"name": "value", "required": true, "type": "number", "help": "", "example": "42.5"}, {"name": "demand", "required": false, "type": "number", "help": "", "example": ""}]'::jsonb, 113)
on conflict (kind) do update set title = excluded.title, description = excluded.description, who = excluded.who, columns = excluded.columns, sort = excluded.sort;
insert into app_stack_imports (stack, kind) values ('transportation', 'driver_credentials'), ('transportation', 'transportation_depots'), ('transportation', 'transportation_bell_times'), ('transportation', 'transportation_checklist'),
  ('energy', 'utility_bill_payments'), ('energy', 'meter_readings') on conflict do nothing;
update import_kinds set in_pieces = true where kind in ('transportation_riders', 'driver_credentials', 'transportation_depots', 'transportation_bell_times', 'transportation_checklist', 'utility_bill_payments', 'meter_readings');

select _hand_functions_to_app();
