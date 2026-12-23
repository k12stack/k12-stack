-- 0524: payroll with Human Resources in another program (work order 2026-12-23, start a district; findings in
-- alone/business_office.json).
--
-- What was wrong: payroll hears of people, pay and hours only from the Human Resource Stack. In a district without it, a pay run
-- had nobody in it and no sheet could add anyone.
--
-- What is built, only while Human Resource is off: a People and pay sheet and an Hours sheet. Nobody in a People and pay file is
-- paid until a second person approves it, and whoever sent the file can't release the first check of anyone in it, the same rule
-- a new hire has. Neither sheet has a column for a Social Security number or a bank account.

create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception 'payroll alone: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

create table payroll_people_waiting (
  id uuid primary key default gen_random_uuid(),
  file uuid not null, filename text,
  person uuid not null references people(id) on delete cascade deferrable,
  pay_type text not null check (pay_type in ('Salaried', 'Hourly')),
  check_amount numeric(12,2), checks int, hourly_rate numeric(10,4), pay_group text, account uuid, starts date, ends date, trs_eligible boolean, their_reference text,
  status text not null default 'Waiting' check (status in ('Waiting', 'Approved', 'Returned')),
  entered_by uuid references people(id) on delete set null deferrable, entered_at timestamptz not null default now(),
  decided_by uuid references people(id) on delete set null deferrable, decided_at timestamptz, decision_note text
);
select _org_table('payroll_people_waiting');
create unique index payroll_people_waiting_one on payroll_people_waiting (org_id, person) where status = 'Waiting';
create index payroll_people_waiting_file on payroll_people_waiting (file) where status = 'Waiting';
revoke all on payroll_people_waiting from anon, authenticated;   -- pay amounts: read through payroll_people_files()
alter table payroll_people add column from_file boolean not null default false;

insert into authority_rules (org_id, action, role_min, note)
  select org_id, 'payroll.people.approve', 'Manager', 'Payroll: approve a file of people and pay when Human Resource is off (never whoever sent it)'
    from authority_rules r where action = 'payroll.adjust.approve' and not exists (select 1 from authority_rules x where x.org_id = r.org_id and x.action = 'payroll.people.approve')
   group by org_id;

create function _load_payroll_person(r jsonb) returns text language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); who people; a jsonb; pt text := initcap(coalesce(_cell(r, 'pay_type'), 'Salaried')); amt numeric := _cell(r, 'check_amount')::numeric; n int := _cell(r, 'checks_left')::int;
        hr numeric := _cell(r, 'hourly_rate')::numeric; acct uuid; g pay_groups; f uuid := coalesce(nullif(current_setting('k12.load', true), '')::uuid, gen_random_uuid()); trs boolean; st text := initcap(coalesce(_cell(r, 'status'), 'Active')); had payroll_people;
begin
  if _stack_on('people') then raise exception 'Human Resource is on here, so people and pay come from it. Use its Pay rates sheet.'; end if;
  select * into who from people where employee_id = _cell(r, 'employee_id') and active and level < 6;
  a := authorize('payroll.setup', 'payroll', null, array_remove(array[who.id], null));
  if not (a ->> 'allowed')::boolean then raise exception '%', a ->> 'reason'; end if;
  if who.id is null then raise exception 'There is no active person with employee id %. Load Staff and accounts first.', _cell(r, 'employee_id'); end if;
  if pt not in ('Salaried', 'Hourly') then raise exception 'Pay type is Salaried or Hourly.'; end if;
  if st not in ('Active', 'Left') then raise exception 'Status is Active or Left.'; end if;
  if pt = 'Salaried' and (coalesce(amt, 0) <= 0 or coalesce(n, 0) not between 1 and 53) then raise exception 'Someone on salary needs the amount of each check and how many checks are left, from 1 to 53.'; end if;
  if pt = 'Hourly' and coalesce(hr, 0) <= 0 then raise exception 'Someone paid by the hour needs an hourly rate.'; end if;
  if st = 'Left' and _cell(r, 'last_day') is null then raise exception 'Give the last day for someone who left.'; end if;
  select * into g from pay_groups where id = upper(_cell(r, 'pay_group'));
  if g.id is null then raise exception 'There is no pay group %. Load Pay groups first.', coalesce(_cell(r, 'pay_group'), '(blank)'); end if;
  if g.pay_type is distinct from pt then raise exception 'Pay group % is for % staff.', g.id, lower(g.pay_type); end if;
  if _cell(r, 'account_key') is not null then
    select id into acct from records where kind = 'account_code' and key = _cell(r, 'account_key');
    if acct is null then raise exception 'There is no account code %.', _cell(r, 'account_key'); end if;
  end if;
  trs := case when _cell(r, 'trs_member') is null then null else _yes(r, 'trs_member') end;
  select * into had from payroll_people where person = who.id;
  if had.person is not null and had.pay_type = pt and had.check_amount is not distinct from (case when pt = 'Salaried' then amt end) and had.hourly_rate is not distinct from (case when pt = 'Hourly' then hr end)
     and had.pay_group = g.id and (acct is null or had.account = acct) and had.status = (case when st = 'Left' then 'Ended' else 'Active' end) then return 'Already on file'; end if;
  insert into payroll_people_waiting (file, person, pay_type, check_amount, checks, hourly_rate, pay_group, account, starts, ends, trs_eligible, their_reference, entered_by)
    values (f, who.id, pt, case when pt = 'Salaried' then amt end, case when pt = 'Salaried' then n end, case when pt = 'Hourly' then hr end, g.id, acct, _cell(r, 'starts')::date, case when st = 'Left' then _cell(r, 'last_day')::date end, trs, _cell(r, 'their_reference'), me)
    on conflict (org_id, person) where status = 'Waiting' do update set file = excluded.file, pay_type = excluded.pay_type, check_amount = excluded.check_amount, checks = excluded.checks, hourly_rate = excluded.hourly_rate,
      pay_group = excluded.pay_group, account = excluded.account, starts = excluded.starts, ends = excluded.ends, trs_eligible = excluded.trs_eligible, their_reference = excluded.their_reference,
      entered_by = excluded.entered_by, entered_at = now();
  return format('%s, waiting for a second person to approve it', _cell(r, 'employee_id'));
end $$;

create function payroll_people_files() returns jsonb language plpgsql stable security definer set search_path = public as $$
begin
  if not payroll_staff() then return jsonb_build_object('allowed', false, 'reason', 'Payroll staff and the chief over Payroll see this.'); end if;
  return jsonb_build_object('allowed', true, 'here', not _stack_on('people'),   -- people and pay come from a sheet: Human Resource is off
    'files', (select coalesce(jsonb_agg(jsonb_build_object('file', x.file, 'filename', x.filename, 'by', x.by_, 'when', x.at_, 'waiting', x.n, 'salaried', x.sal, 'hourly', x.hrly, 'lowest', x.lo, 'highest', x.hi, 'a_payday', x.total,
                'no', check_authority(current_person_id(), 'payroll.people.approve', 'payroll', null, array[x.who]),
                'people', x.people) order by x.at_ desc), '[]')
      from (select w.file, b.filename, p.full_name by_, w.entered_by who, min(w.entered_at) at_, count(*) n, count(*) filter (where w.pay_type = 'Salaried') sal, count(*) filter (where w.pay_type = 'Hourly') hrly,
                   min(w.check_amount) lo, max(w.check_amount) hi, sum(w.check_amount) total,
                   (select jsonb_agg(y) from (select e.full_name as name, v.pay_type, v.pay_group as "group", case when v.pay_type = 'Hourly' then money_text(v.hourly_rate) || ' an hour' else money_text(v.check_amount) || ' × ' || v.checks end as pay,
                           case when o.pay_type = 'Hourly' then money_text(o.hourly_rate) || ' an hour' when o.check_amount is not null then money_text(o.check_amount) || ' × ' || o.checks end as before, v.ends as last_day
                      from payroll_people_waiting v join people e on e.id = v.person left join payroll_people o on o.person = v.person where v.file = w.file and v.status = 'Waiting' order by e.full_name limit 200) y) people
              from payroll_people_waiting w left join import_batches b on b.id = w.file left join people p on p.id = w.entered_by
             where w.status = 'Waiting' group by w.file, b.filename, p.full_name, w.entered_by) x));
end $$;

-- Up to 200 at a time; the screen asks again until none is left. The approver's own row stays for someone else
create function decide_payroll_people(p_file uuid, p_approve boolean, p_note text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); by_ uuid; a jsonb; w payroll_people_waiting; done int := 0; left_ int;
begin
  select entered_by into by_ from payroll_people_waiting where file = p_file and status = 'Waiting' limit 1;
  if not found then return refuse('payroll.people.approve', 'Nothing in this file is waiting.', p_file::text); end if;
  a := authorize('payroll.people.approve', 'payroll', null, array[by_]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_approve and _stack_on('people') then return refuse('payroll.people.approve', 'Human Resource is on now, so people and pay come from it. Return this file.', p_file::text); end if;
  if not p_approve and length(trim(coalesce(p_note, ''))) < 3 then return refuse('payroll.people.approve', 'Say why you are returning it.', p_file::text); end if;
  for w in select * from payroll_people_waiting where file = p_file and status = 'Waiting' and person <> me order by entered_at, id limit 200 for update loop
    if p_approve then
      perform _payroll_person(w.person);
      update payroll_people p set employee_id = (select employee_id from people where id = w.person), pay_type = w.pay_type, check_amount = w.check_amount, checks = w.checks, last_check = null,
             hourly_rate = w.hourly_rate, pay_group = w.pay_group, account = coalesce(w.account, p.account), starts = coalesce(w.starts, p.starts), ends = w.ends, status = case when w.ends is null then 'Active' else 'Ended' end,
             trs_eligible = coalesce(w.trs_eligible, p.trs_eligible), hired_by = w.entered_by, from_file = true, first_check = greatest(w.starts, _access_today()), trace = null, updated_at = now()
       where p.person = w.person;
    end if;
    update payroll_people_waiting set status = case when p_approve then 'Approved' else 'Returned' end, decided_by = me, decided_at = now(), decision_note = nullif(trim(p_note), '') where id = w.id;
    done := done + 1;
  end loop;
  select count(*) into left_ from payroll_people_waiting where file = p_file and status = 'Waiting' and person <> me;
  return a || jsonb_build_object('decided', done, 'left', left_, 'own', exists (select 1 from payroll_people_waiting where file = p_file and status = 'Waiting' and person = me));
end $$;

-- A week the other time clock already approved. The pay run lists every hour, and a second person still approves the run.
create function _load_payroll_hours(r jsonb) returns text language plpgsql security definer set search_path = public as $$
declare who uuid; a jsonb; p payroll_people; we date := _cell(r, 'week_end')::date; reg numeric := coalesce(_cell(r, 'regular_hours')::numeric, 0); ot numeric := coalesce(_cell(r, 'overtime_hours')::numeric, 0); ts uuid; acct uuid; was pay_hours; rt numeric;
begin
  if _stack_on('people') then raise exception 'Human Resource is on here, so hours come from its time clock. Use its Punches sheet.'; end if;
  select id into who from people where employee_id = _cell(r, 'employee_id') and level < 6 order by active desc limit 1;
  a := authorize('payroll.setup', 'payroll', null, array_remove(array[who], null));
  if not (a ->> 'allowed')::boolean then raise exception '%', a ->> 'reason'; end if;
  select * into p from payroll_people where person = who;
  if p.person is null then raise exception 'Payroll has nobody with employee id %. Load People and pay first, and have a second person approve it.', _cell(r, 'employee_id'); end if;
  if p.pay_type is distinct from 'Hourly' then raise exception '% is paid a salary, so hours are not paid here. Enter an adjustment for extra pay.', _cell(r, 'employee_id'); end if;
  if we > _access_today() then raise exception 'A week is loaded after it ends.'; end if;
  if reg < 0 or ot < 0 or reg + ot <= 0 or reg + ot > 168 then raise exception 'Hours for a week are more than 0 and at most 168.'; end if;
  if reg > 40 then raise exception 'More than 40 regular hours in one week. Put the hours over 40 under overtime_hours.'; end if;
  if _cell(r, 'account_key') is not null then
    select id into acct from records where kind = 'account_code' and key = _cell(r, 'account_key');
    if acct is null then raise exception 'There is no account code %.', _cell(r, 'account_key'); end if;
  end if;
  rt := coalesce(_cell(r, 'overtime_rate')::numeric, round(p.hourly_rate * 1.5, 4));
  if ot > 0 and rt < round(p.hourly_rate * 1.5, 4) then raise exception 'Overtime is paid at no less than one and a half times the hourly rate.'; end if;
  ts := md5('hours/' || current_org()::text || '/' || who::text || '/' || we::text || '/' || coalesce(_cell(r, 'account_key'), ''))::uuid;   -- the same week again replaces itself
  select * into was from pay_hours where timesheet = ts limit 1;
  if was.paid_run is not null then
    if was.regular_hours = reg and was.overtime_hours = ot then return 'Already paid'; end if;
    raise exception 'That week was already paid. Enter an adjustment for the difference.';
  end if;
  delete from pay_hours where timesheet = ts;
  insert into pay_hours (timesheet, person, week_start, week_end, regular_hours, overtime_hours, regular_rate, overtime_rate, account, status)
    values (ts, who, we - 6, we, reg, ot, p.hourly_rate, rt, acct, 'Approved');
  return format('%s, week ending %s: %s hours', _cell(r, 'employee_id'), we, trim_scale(reg + ot));
end $$;

do $do$ begin
  perform pg_temp.swap('_import_row(text,jsonb)', $x$  case p_kind
  when 'planning_lines' then$x$, $x$  case p_kind
  when 'payroll_people' then return _load_payroll_person(r);
  when 'payroll_hours' then return _load_payroll_hours(r);
  when 'planning_lines' then$x$);
  -- A pay stub line says where the number came from
  perform pg_temp.swap('_payroll_build(text)', $x$                format('Regular pay: check %s of %s, the amount HR approved (pay rate, event %s).', n_paid + 1, pp.checks, pp.trace));$x$,
$x$                case when pp.from_file then format('Regular pay: check %s of %s, the amount in the People and pay file a second person approved.', n_paid + 1, pp.checks)
                     else format('Regular pay: check %s of %s, the amount HR approved (pay rate, event %s).', n_paid + 1, pp.checks, pp.trace) end);$x$);
  perform pg_temp.swap('_payroll_build(text)', $x$             format('%s: %s hours at %s, from the weeks HR approved%s.',$x$, $x$             format(case when pp.from_file then '%s: %s hours at %s, from the Approved hours file%s.' else '%s: %s hours at %s, from the weeks HR approved%s.' end,$x$);
  perform pg_temp.swap('_payroll_build(text)', $x$'Whether this person is a TRS member has not come from HR. Pause and confirm.'$x$, $x$case when pp.from_file then 'Nobody has said whether this person is a TRS member. Pause and confirm.' else 'Whether this person is a TRS member has not come from HR. Pause and confirm.' end$x$);
  -- Once Human Resource is on, its word replaces the file's
  perform pg_temp.swap('payroll_on_pay_rate(bigint)', $x$first_check = (p ->> 'first_check')::date,$x$, $x$from_file = false, first_check = (p ->> 'first_check')::date,$x$);
  -- Messages that send people to an HR that is not here
  perform pg_temp.swap('assign_pay_group(uuid,text)', $x$'Payroll has nothing for this person yet. HR hires them and approves their pay first.'$x$, $x$case when _stack_on('people') then 'Payroll has nothing for this person yet. HR hires them and approves their pay first.' else 'Payroll has nothing for this person yet. Load the People and pay sheet first.' end$x$);
  perform pg_temp.swap('set_trs_membership(uuid,boolean)', $x$'Payroll has nothing for this person yet. HR hires them first.'$x$, $x$case when _stack_on('people') then 'Payroll has nothing for this person yet. HR hires them first.' else 'Payroll has nothing for this person yet. Load the People and pay sheet first.' end$x$);
  perform pg_temp.swap('load_payroll_ytd(text,int,text,numeric)', $x$format('Payroll has no employee %s. HR hires them first.', p_employee_id)$x$, $x$format(case when _stack_on('people') then 'Payroll has no employee %s. HR hires them first.' else 'Payroll has no employee %s. Load the People and pay sheet first, and have a second person approve it.' end, p_employee_id)$x$);
end $do$;
-- sheets: payroll_people payroll_hours
insert into import_kinds (kind, title, description, who, columns, sort, in_pieces) values
  ('payroll_people', 'People and pay', 'Who payroll pays and how much, when Human Resources is in another program. Load Staff and accounts and Pay groups first. Nobody is paid from this file until a second person approves it on Payroll setup. Never put a Social Security or bank account number in any column.', 'Payroll (Specialist and above); someone else approves the file', '[{"name": "employee_id", "required": true, "type": "text", "help": "HR id, as on Staff and accounts.", "example": "E10442"}, {"name": "pay_group", "required": true, "type": "pay group id", "help": "", "example": "MONTHLY"}, {"name": "pay_type", "required": false, "type": "Salaried | Hourly", "help": "Blank means Salaried.", "example": "Salaried"}, {"name": "check_amount", "required": false, "type": "money", "help": "For salaried staff: the gross amount of each check.", "example": "4875.00"}, {"name": "checks_left", "required": false, "type": "number", "help": "For salaried staff: how many of those checks are still to be paid.", "example": "8"}, {"name": "hourly_rate", "required": false, "type": "money", "help": "For hourly staff.", "example": ""}, {"name": "account_key", "required": false, "type": "account code", "help": "Where their pay is charged.", "example": "SAL-TCH"}, {"name": "trs_member", "required": false, "type": "yes | no", "help": "Blank leaves it to be confirmed.", "example": "yes"}, {"name": "starts", "required": false, "type": "date YYYY-MM-DD", "help": "First day at this pay. Blank means today.", "example": "2027-01-04"}, {"name": "status", "required": false, "type": "Active | Left", "help": "Blank means Active.", "example": "Active"}, {"name": "last_day", "required": false, "type": "date YYYY-MM-DD", "help": "For someone who left.", "example": ""}, {"name": "their_reference", "required": false, "type": "text", "help": "The number in the other program.", "example": ""}]'::jsonb, 106, true),
  ('payroll_hours', 'Approved hours', 'Hours another time clock already approved, one row for each person and week, when Human Resources is in another program. Load People and pay first. The same week again replaces the row until it is paid. A second person still approves the pay run.', 'Payroll (Specialist and above)', '[{"name": "employee_id", "required": true, "type": "text", "help": "HR id.", "example": "E20318"}, {"name": "week_end", "required": true, "type": "date YYYY-MM-DD", "help": "The last day of the week.", "example": "2027-01-09"}, {"name": "regular_hours", "required": true, "type": "number", "help": "At most 40.", "example": "38.5"}, {"name": "overtime_hours", "required": false, "type": "number", "help": "Hours over 40.", "example": "0"}, {"name": "overtime_rate", "required": false, "type": "money", "help": "Blank means one and a half times their rate.", "example": ""}, {"name": "account_key", "required": false, "type": "account code", "help": "Blank means the account on their pay.", "example": ""}]'::jsonb, 107, true)
on conflict (kind) do update set title = excluded.title, description = excluded.description, who = excluded.who, columns = excluded.columns, sort = excluded.sort, in_pieces = excluded.in_pieces;
-- end sheets
insert into app_stack_imports (stack, kind) values
  ('business_office', 'payroll_people'), ('business_office', 'payroll_hours'), ('business_office', 'bank_statement_lines')
on conflict do nothing;

revoke all on function _load_payroll_person(jsonb), _load_payroll_hours(jsonb) from public, anon, authenticated;
revoke all on function payroll_people_files(), decide_payroll_people(uuid, boolean, text) from public, anon;
grant execute on function payroll_people_files(), decide_payroll_people(uuid, boolean, text) to authenticated;
select _hand_functions_to_app();
