-- 0382 Measures for the business office, people, the Board office, records, communications, plans and grants, and the ones
-- every employee has (docs/design/goal-dashboards.md). Shape and rules: 0380.

insert into goal_library (key, module, title, sort) values
  ('finance.paid',        'finance',            'Every bill is paid right and on time', 27),
  ('procurement.quick',   'procurement',        'Schools get what they order quickly, at a fair price', 65),
  ('payroll.right',       'payroll',            'Everyone is paid the right amount, on the right day', 28),
  ('people.staffed',      'people',             'Every position has a qualified person in it', 10),
  ('employee.covered',    'employee',           'Every class has an adult in the room', 12),
  ('planning.promises',   'planning',           'We do what our improvement plans promise', 8),
  ('federal.proven',      'federal_programs',   'Grant money does what it was given for, and we can show it', 75),
  ('governance.ready',    'governance',         'The Board has what it needs to decide', 80),
  ('records.open',        'public_information', 'The public gets its records on time', 85),
  ('comms.reach',         'communications',     'Families hear from us first, in a language they read', 55),
  ('core.legal',          'core',               'The district keeps its legal promises', 90),
  ('core.ready',          'core',               'Everyone is trained, qualified and ready for the job', 95),
  ('core.setup',          'core',               'The system is safe and set up for the people who use it', 99);

insert into measure_library (id, goal, label, scope, kind, better, span, counts, control, rank, top_rank, feeds, limit_num, limit_basis, mark_num, mark_basis, mark_url) values
  -- Accounts Payable
  ('finance.payables:on_time', 'finance.paid', 'Invoices paid on time', 'unit', 'share', 'up', 'window', 'Invoices paid in the last four weeks, and how many were paid by the district''s prompt-payment day, counted from the later of the invoice date and the day it was received.', 'partly', 1, 1, null, null, null, null, null, null),
  ('finance.payables:days', 'finance.paid', 'Days to pay an invoice', 'unit', 'days', 'down', 'window', 'From the day an invoice is received to the day it is paid, on average, for those paid in the last four weeks.', 'partly', 3, 3, null, null, null,
   8.6, 'Middle district in the Council of the Great City Schools report for 2024-25 (20 large urban districts).', 'https://resources.finalsite.net/images/v1795011671/cgcsorg/sfef6dbsbmc1t6iwbmgn/ManagingforResultsKPIFullReport_2026_linkedTOC_2026-11-17.pdf'),
  ('finance.payables:overdue', 'finance.paid', 'Unpaid past the prompt-payment day', 'unit', 'count', 'down', 'now', 'Invoices not paid yet that are past the district''s prompt-payment day.', 'yes', 2, 2, null,
   0, 'Law: interest starts once a payment is overdue (Gov''t Code ch. 2251), so none should be.', null, null, null),
  ('finance.payables:stuck', 'finance.paid', 'Invoices held by a problem', 'unit', 'count', 'down', 'now', 'Invoices with a match exception, a possible duplicate, or waiting on a receipt.', 'yes', 4, null, null, null, null, null, null, null),
  ('finance.payables:reconciled', 'finance.paid', 'Bank statements reconciled', 'unit', 'share', 'up', 'now', 'Bank statements from the last 90 days, and how many have a signed reconciliation.', 'yes', 5, 4, null, null, null, null, null, null),
  ('finance.payables:my_entry_days', 'finance.paid', 'Days for me to enter an invoice', 'me', 'days', 'down', 'window', 'From the day an invoice was received to the day you entered it, on average.', 'yes', 1, null, 'finance.payables:days', null, null, null, null, null),
  ('finance.payables:my_entered', 'finance.paid', 'Invoices I entered', 'me', 'count', 'none', 'window', 'Invoices you entered in the last four weeks. A count, not a score.', 'yes', 2, null, null, null, null, null, null, null),
  ('finance.decisions:my_waiting', 'finance.paid', 'Money decisions waiting on me', 'me', 'count', 'down', 'now', 'Requisitions, invoices, payment runs, transfers and entries only you or someone in your place can move.', 'yes', 1, null, 'finance.payables:on_time', null, null, null, null, null),
  -- Purchasing
  ('procurement.orders:days', 'procurement.quick', 'Days from request to order', 'unit', 'days', 'down', 'window', 'From the day a requisition is made to the day its purchase order goes out, on average, for orders sent in the last four weeks.', 'partly', 1, 1, null, null, null, null, null, null),
  ('procurement.orders:late', 'procurement.quick', 'Orders out more than 30 days', 'unit', 'count', 'down', 'now', 'Purchase orders sent more than 30 days ago with nothing received. Blanket orders are left out.', 'partly', 2, 3, null, null, null, null, null, null),
  ('procurement.orders:paperwork', 'procurement.quick', 'Vendors with their paperwork on file', 'unit', 'share', 'up', 'now', 'Vendors we ordered from in the last year, and how many have every form the district requires, none expired.', 'yes', 3, 2, null, null, null, null, null, null),
  ('procurement.orders:contracts', 'procurement.quick', 'Contracts ending in 90 days', 'unit', 'count', 'none', 'now', 'Contracts that end in the next 90 days and need a decision.', 'yes', 4, null, null, null, null, null, null, null),
  ('procurement.orders:stock', 'procurement.quick', 'Stock items at or below their reorder point', 'unit', 'count', 'down', 'now', 'Inventory items at a location with no more on hand than their reorder point.', 'yes', 5, null, null, null, null, null, null, null),
  ('procurement.orders:my_orders', 'procurement.quick', 'Orders I sent', 'me', 'count', 'none', 'window', 'Purchase orders you issued in the last four weeks. A count, not a score.', 'yes', 2, null, null, null, null, null, null, null),
  -- Payroll
  ('people.timesheets:approved', 'payroll.right', 'Timesheets approved for last week', 'unit', 'share', 'up', 'now', 'Timesheets for the last full work week, and how many a supervisor has approved.', 'partly', 1, 7, null, null, null, null, null, null),
  ('payroll.runs:blocking', 'payroll.right', 'Problems stopping a pay run', 'unit', 'count', 'down', 'now', 'Problems on a pay run that is not released yet and that must be cleared first.', 'yes', 2, 2, null, null, null, null, null, null),
  ('payroll.runs:voids', 'payroll.right', 'Paychecks voided', 'unit', 'share', 'down', 'year', 'Paychecks issued this school year, and how many were voided. Reporting an error is right, so this is never shown for one person.', 'partly', 3, 3, null, null, null, null, null, null),
  ('payroll.runs:adjustments', 'payroll.right', 'Pay adjustments waiting for a decision', 'unit', 'count', 'down', 'now', 'One-time pay adjustments nobody has approved yet.', 'yes', 4, null, null, null, null, null, null, null),
  ('payroll.runs:my_runs', 'payroll.right', 'Pay runs I moved forward', 'me', 'count', 'none', 'window', 'Pay runs you drafted, approved or released in the last four weeks. A count, not a score.', 'yes', 3, null, null, null, null, null, null, null),
  -- Human Resource
  ('people.hr:filled', 'people.staffed', 'Positions filled', 'unit', 'share', 'up', 'now', 'Positions the district means to fill, and how many have someone in them. Frozen and closed positions are left out.', 'partly', 1, 1, null, null, null, null, null, null),
  ('people.hr:credentials', 'people.staffed', 'Credentials expired or about to expire', 'unit', 'count', 'down', 'now', 'Staff credentials that have expired or end inside the district''s critical window.', 'partly', 2, 2, null, null, null, null, null, null),
  ('people.hr:leave_waiting', 'people.staffed', 'Leave requests waiting for a decision', 'unit', 'count', 'down', 'now', 'Leave requests nobody has approved or denied. How much leave anyone takes is never a measure.', 'yes', 3, 6, null, null, null, null, null, null),
  ('people.hr:onboarding', 'people.staffed', 'New-hire steps done on time', 'unit', 'share', 'up', 'year', 'Onboarding steps that were due this school year, and how many were done by their date.', 'partly', 4, 3, null, null, null, null, null, null),
  ('people.hr:open_days', 'people.staffed', 'Days a job has been open', 'unit', 'days', 'down', 'now', 'For jobs open now: from the day the job opened to today, on average.', 'partly', 5, 4, null, null, null, null, null, null),
  ('people.hr:cleared', 'people.staffed', 'Staff with a clear background check', 'unit', 'share', 'up', 'now', 'Active employees, and how many have a cleared background check on record.', 'yes', 6, 5, null, null, null, null, null, null),
  ('people.hr:my_steps', 'people.staffed', 'New-hire steps I finished', 'me', 'count', 'none', 'window', 'Onboarding steps you completed in the last four weeks. A count, not a score.', 'yes', 2, null, 'people.hr:onboarding', null, null, null, null, null),
  ('people.hiring:my_filled', 'people.staffed', 'Positions filled at my campus', 'unit', 'share', 'up', 'now', 'Your campus''s positions, and how many have someone in them. Frozen and closed positions are left out.', 'partly', 4, null, null, null, null, null, null, null),
  ('people.hiring:my_applicants', 'people.staffed', 'Applicants waiting for my review', 'me', 'count', 'down', 'now', 'Applicants for the jobs you are hiring for that are at the manager''s step.', 'yes', 2, null, 'people.hr:open_days', null, null, null, null, null),
  -- Employee Stack
  ('employee.subs:fill', 'employee.covered', 'Absences covered by a substitute', 'unit', 'share', 'up', 'window', 'Substitute jobs that have started in the last four weeks, and how many were filled. Jobs marked as needing no substitute are left out.', 'partly', 3, 7, null, null, null,
   77.0, 'Middle district in the Council of the Great City Schools report for 2024-25 (22 large urban districts). It counts teachers'' absences by the day.', 'https://resources.finalsite.net/images/v1795011671/cgcsorg/sfef6dbsbmc1t6iwbmgn/ManagingforResultsKPIFullReport_2026_linkedTOC_2026-11-17.pdf'),
  ('employee.subs:open', 'employee.covered', 'Sub jobs still open this week', 'unit', 'count', 'down', 'now', 'Substitute jobs starting in the next seven days with nobody in them.', 'partly', 5, null, null, null, null, null, null, null),
  ('employee.subs:my_days', 'employee.covered', 'Days I covered a class', 'me', 'count', 'none', 'year', 'Substitute jobs you took this school year that have started.', 'yes', 1, null, 'employee.subs:fill', null, null, null, null, null),
  ('employee.subs:my_kept', 'employee.covered', 'Jobs I took and kept', 'me', 'share', 'up', 'year', 'Substitute jobs you accepted this school year, and how many you kept. The day of an emergency is yours to explain, and nobody else sees this number.', 'partly', 2, null, null, null, null, null, null, null),
  ('employee.subs:my_open', 'employee.covered', 'Jobs open to me now', 'me', 'count', 'none', 'now', 'Substitute jobs you have been offered that are still open.', 'yes', 3, null, null, null, null, null, null, null),
  -- Every employee
  ('core.everyone:training', 'core.ready', 'My required training done', 'me', 'share', 'up', 'now', 'The training your job requires this school year, and how much of it is on record as done.', 'yes', 20, null, null, null, null, null, null, null),
  ('core.everyone:credentials', 'core.ready', 'My credentials that are current', 'me', 'share', 'up', 'now', 'The certificates and licenses on your file, and how many have not expired.', 'yes', 21, null, 'people.hr:credentials', null, null, null, null, null),
  ('core.everyone:timesheets', 'core.ready', 'My timesheets sent on time', 'me', 'share', 'up', 'window', 'Work weeks that ended in the last four weeks, and how many of your timesheets were sent within two days.', 'yes', 22, null, 'people.timesheets:approved', null, null, null, null, null),
  ('core.everyone:tasks', 'core.ready', 'Requests on my plate past their date', 'me', 'count', 'down', 'now', 'Records requests, Board questions and other tasks assigned to you that are not finished and are past their date.', 'yes', 23, null, null, null, null, null, null, null),
  ('core.everyone:papers', 'core.ready', 'Papers waiting for my signature', 'me', 'count', 'down', 'now', 'Forms and agreements sent to you to sign that you have not signed yet.', 'yes', 25, null, null, null, null, null, null, null),
  ('core.everyone:requests', 'core.ready', 'Problems I reported that got fixed', 'me', 'share', 'up', 'year', 'Work orders and technology tickets you sent in this school year, and how many are finished. Reporting early is what gets things fixed.', 'partly', 24, null, null, null, null, null, null, null),
  -- Planning and Funding
  ('planning.objectives:objective', 'planning.promises', 'Improvement plan objective', 'unit', 'average', 'up', 'now', 'The latest measurement recorded for this objective, against where it started and the plan''s target. The plan says how it is measured.', 'partly', 2, 1, null, null, null, null, null, null),
  ('planning.objectives:actions', 'planning.promises', 'Plan steps done', 'unit', 'share', 'up', 'now', 'Action steps in the approved plans that are due by today, and how many are done.', 'yes', 1, 3, null, null, null, null, null, null),
  ('planning.objectives:reviews', 'planning.promises', 'Progress reviews filed', 'unit', 'share', 'up', 'now', 'Objective reviews in the windows that have opened, and how many are filed.', 'yes', 3, 4, null, null, null, null, null, null),
  ('planning.objectives:my_actions', 'planning.promises', 'My plan steps done', 'me', 'share', 'up', 'now', 'Action steps you own in an approved improvement plan, and how many are done.', 'yes', 5, null, 'planning.objectives:actions', null, null, null, null, null),
  ('federal_programs.proof:accepted', 'federal.proven', 'Grant requirements with accepted proof', 'unit', 'share', 'up', 'now', 'Requirements that apply to the district''s active grants, and how many have proof a second person accepted.', 'yes', 1, 2, null, null, null, null, null, null),
  ('federal_programs.proof:review', 'federal.proven', 'Files waiting for review', 'unit', 'count', 'down', 'now', 'Requirements a campus or office has sent in that nobody has reviewed.', 'yes', 2, null, null, null, null, null, null, null),
  ('federal_programs.proof:late', 'federal.proven', 'Requirements past their date', 'unit', 'count', 'down', 'now', 'Requirements past their due date with no accepted proof.', 'partly', 3, 5, null, null, null, null, null, null),
  ('federal_programs.proof:mine', 'federal.proven', 'My grant files sent in', 'me', 'share', 'up', 'now', 'Grant requirements you are responsible for, and how many you have sent in.', 'yes', 6, null, 'federal_programs.proof:accepted', null, null, null, null, null),
  -- Board and Governance
  ('governance.board:deadlines', 'governance.ready', 'Board office deadlines past due', 'unit', 'count', 'down', 'now', 'Items on the Board''s yearly calendar past their date and not done.', 'yes', 1, 1, null, null, null, null, null, null),
  ('governance.board:agenda', 'governance.ready', 'Agenda items ready for the next meeting', 'unit', 'share', 'up', 'now', 'Items on the next scheduled Board meeting, and how many are marked ready.', 'partly', 2, 2, null, null, null, null, null, null),
  ('governance.board:directives', 'governance.ready', 'Board directions past their date', 'unit', 'count', 'down', 'now', 'Directions the Board gave that are past their date and not reported back or done.', 'partly', 3, 3, null, null, null, null, null, null),
  ('governance.board:policies', 'governance.ready', 'Policies reviewed on schedule', 'unit', 'share', 'up', 'now', 'Local policies and regulations in force with a review date, and how many are not past it.', 'yes', 4, 4, null, null, null, null, null, null),
  ('governance.board:my_items', 'governance.ready', 'Board items I owe', 'me', 'count', 'down', 'now', 'Board directions and calendar items you are responsible for that are due in the next 30 days or are late.', 'yes', 1, null, 'governance.board:deadlines', null, null, null, null, null),
  -- Public Information
  ('public_information.requests:on_time', 'records.open', 'Records requests answered in time', 'unit', 'share', 'up', 'year', 'Requests received this school year whose 10th business day has been met or has passed, and how many were met.', 'yes', 1, 1, null,
   100, 'Law: records are given, or the requestor told in writing, within 10 business days (Gov''t Code 552.221, 552.301).', null, null, null),
  ('public_information.requests:open', 'records.open', 'Open records requests', 'unit', 'count', 'none', 'now', 'Requests that are not closed or withdrawn.', 'partly', 3, null, null, null, null, null, null, null),
  ('public_information.requests:searches', 'records.open', 'Department searches past their date', 'unit', 'count', 'down', 'now', 'Departments asked to search for records that are past the date they were given.', 'partly', 2, 2, null, null, null, null, null, null),
  ('public_information.requests:mine', 'records.open', 'Records searches I owe', 'me', 'count', 'down', 'now', 'Searches for public records assigned to you and not certified yet.', 'yes', 4, null, 'public_information.requests:searches', null, null, null, null, null),
  ('public_information.requests:my_requests', 'records.open', 'Requests I am coordinating', 'me', 'count', 'none', 'now', 'Open records requests you coordinate.', 'partly', 1, null, 'public_information.requests:on_time', null, null, null, null, null),
  -- Communications
  ('communications.messages:delivered', 'comms.reach', 'Messages that reached people', 'unit', 'share', 'up', 'window', 'Copies sent in the last four weeks, and how many went out. A failed or skipped copy is a family with no working address.', 'partly', 1, 1, null, null, null, null, null, null),
  ('communications.messages:languages', 'comms.reach', 'Messages sent in every district language', 'unit', 'share', 'up', 'window', 'Messages and alerts sent in the last four weeks, and how many went out in every language the district uses. Practice alerts are left out.', 'yes', 2, 2, null, null, null, null, null, null),
  ('communications.messages:waiting', 'comms.reach', 'Messages waiting for approval', 'unit', 'count', 'down', 'now', 'Messages written and waiting for someone to approve them.', 'yes', 3, 3, null, null, null, null, null, null),
  ('communications.messages:mine', 'comms.reach', 'Messages I wrote that were sent', 'me', 'count', 'none', 'window', 'Messages you wrote that went out in the last four weeks. A count, not a score.', 'yes', 2, null, 'communications.messages:delivered', null, null, null, null, null),
  -- Counsel
  ('core.legal:orders', 'core.legal', 'Court orders waiting to be read', 'unit', 'count', 'down', 'now', 'Court orders on file for a student that nobody has reviewed.', 'yes', 1, null, null, null, null, null, null, null),
  ('core.legal:holds', 'core.legal', 'Legal holds reviewed on schedule', 'unit', 'share', 'up', 'now', 'Active legal holds, and how many are not past their review date.', 'yes', 2, null, null, null, null, null, null, null),
  ('core.legal:contracts', 'core.legal', 'Contracts waiting for review', 'unit', 'count', 'down', 'now', 'Contracts sent for review before signature that nobody has decided.', 'yes', 3, null, null, null, null, null, null, null),
  -- System Architect: how the system is set up. No record of anyone's work.
  ('core.setup:sign_in', 'core.setup', 'Staff with a role in the system', 'unit', 'share', 'up', 'now', 'Active staff, and how many have a role in a department or a campus, or run one. Someone with no role sees only their own file.', 'yes', 1, null, null, null, null, null, null, null),
  ('core.setup:architects', 'core.setup', 'System Architects named', 'unit', 'count', 'up', 'now', 'People named as System Architect, so the district is never locked out. The superintendent''s backup sign-in is not counted.', 'yes', 2, null, null,
   2, 'Practice: at least two people, so one absence never locks the district out.', null, null, null),
  ('core.setup:departures', 'core.setup', 'Departures with access still to close', 'unit', 'count', 'down', 'now', 'People whose last day has passed and whose departure is not finished.', 'yes', 3, null, null, null, null, null, null, null),
  ('core.setup:backup', 'core.setup', 'Days since the last good backup', 'unit', 'average', 'down', 'now', 'Days since a backup finished and could be downloaded.', 'yes', 4, null, null, null, null, null, null, null);

update measure_library set own_target = true where id = 'planning.objectives:objective';

-- ------------------------------------------------------------------------------------------------ Accounts Payable and money decisions
create or replace function finance_payables_measures(p_args jsonb) returns table (key text, who text, num numeric, base numeric, was numeric, target numeric, label text, next text, link text)
language sql stable security definer set search_path = public as $$
  with w as (select * from _measure_window(p_args)), see as (select dept_staff(dept_for('accounts_payable')) as ok, _measure_dept('finance') as name),
       pp as (select coalesce(setting_num('prompt_pay_days'), 30)::int as n),
       paid as (select p.paid_on, greatest(i.invoice_date, coalesce(i.received, i.invoice_date)) as clock, coalesce(i.received, i.invoice_date) as got
                  from w, payments p join invoices i on i.id = p.invoice where p.status = 'Issued' and p.paid_on between w.d1 and w.d2),
       op as (select i.invoice_no, i.status, greatest(i.invoice_date, coalesce(i.received, i.invoice_date)) + pp.n as due, v.name as vendor from pp, invoices i join records v on v.id = i.vendor where i.status <> 'Paid'),
       l as (select '#/business_office/accounts-payable'::text as url)
  select 'on_time', see.name, (select count(*) from paid, pp where paid_on <= clock + pp.n), (select count(*) from paid), null::numeric, null::numeric, null::text,
         (select 'Due soonest: ' || vendor || ', by ' || to_char(due, 'FMMonth FMDD') || '.' from op where due >= current_date and status <> 'On hold' order by due limit 1), l.url from see, l where see.ok
  union all select 'days', see.name, (select sum(greatest(paid_on - got, 0)) from paid), (select count(*) from paid), null, null, null, null, l.url from see, l where see.ok
  union all select 'overdue', see.name, (select count(*) from op where due < current_date), null, null, null, null, (select 'Pay first: ' || vendor || ' invoice ' || invoice_no || '.' from op where due < current_date order by due limit 1), l.url from see, l where see.ok
  union all select 'stuck', see.name, (select count(*) from op where status in ('Match exception', 'Possible duplicate', 'Waiting on receiving')), null, null, null, null,
         (select 'Oldest: ' || vendor || ', ' || lower(status) || '.' from op where status in ('Match exception', 'Possible duplicate', 'Waiting on receiving') order by due limit 1), l.url from see, l where see.ok
  union all select 'reconciled', see.name, count(r.id) filter (where r.signed_at is not null), count(s.id), null, null, null, null, '#/business_office/bank-reconciliation'
    from see join bank_statements s on s.statement_date > current_date - 90 left join reconciliations r on r.statement = s.id where see.ok group by see.name
  union all select 'my_entry_days', null, sum(greatest((i.created_at at time zone _tz())::date - coalesce(i.received, i.invoice_date), 0)), count(*), null, null, null, null, l.url
    from l, w join invoices i on i.entered_by = w.me and i.created_at >= w.t1 and i.created_at < w.t2 where exists (select 1 from see where ok) group by l.url
  union all select 'my_entered', null, (select count(*) from invoices i where i.entered_by = w.me and i.created_at >= w.t1 and i.created_at < w.t2), null, null, null, null, null, l.url
    from l, w, see where see.ok and exists (select 1 from invoices i where i.entered_by = w.me)
$$;
revoke all on function finance_payables_measures(jsonb) from public, anon, authenticated;
select _register_provider('measure', 'finance.payables', 'finance', 'finance_payables_measures(jsonb)', 'Accounts Payable');

-- For a person who can decide something: a department's Manager or above, and the chiefs
create or replace function finance_decisions_measures(p_args jsonb) returns table (key text, who text, num numeric, base numeric, was numeric, target numeric, label text, next text, link text)
language sql stable security definer set search_path = public as $$
  select 'my_waiting', null::text, count(n.id)::numeric, null::numeric, null::numeric, null::numeric, null::text,
         (array_agg(n.kind || ': ' || n.title || '.' order by n.days_left nulls last, n.id) filter (where n.id is not null))[1], '#/business_office/overview'
    from (select 1) one left join needs_me() n on true
  having coalesce(current_level(), 0) between 1 and 4 and _measure_tier() <> 'staff'
     and (app_staff('business_office') or exists (select 1 from role_assignments a join roles r on r.name = a.role where a.person_id = current_person_id() and assignment_active(a) and r.base in ('Manager', 'Assistant Director', 'Director'))
          or chief_over(current_person_id(), null))
$$;
revoke all on function finance_decisions_measures(jsonb) from public, anon, authenticated;
select _register_provider('measure', 'finance.decisions', 'finance', 'finance_decisions_measures(jsonb)', 'Money decisions');

create or replace function procurement_measures(p_args jsonb) returns table (key text, who text, num numeric, base numeric, was numeric, target numeric, label text, next text, link text)
language sql stable security definer set search_path = public as $$
  with w as (select * from _measure_window(p_args)), see as (select dept_staff(dept_for('purchasing')) as ok, _measure_dept('procurement') as name),
       sent as (select p.*, q.created_at as asked from w, purchase_orders p join requisitions q on q.id = p.requisition where p.issued_at >= w.t1 and p.issued_at < w.t2 and p.status <> 'Cancelled'),
       late as (select p.id, p.issued_at, v.name as vendor from purchase_orders p left join records v on v.id = p.vendor where p.status = 'Issued' and not p.blanket and p.issued_at < now() - interval '30 days'),
       used as (select distinct p.vendor from purchase_orders p where p.vendor is not null and p.status <> 'Cancelled' and p.issued_at > now() - interval '1 year'),
       need as (select jsonb_array_elements_text(coalesce((select value from settings where key = 'vendor_compliance_required'), '[]')) as kind),
       ven as (select u.vendor, not exists (select 1 from need where not exists (select 1 from vendor_compliance c where c.vendor = u.vendor and c.kind = need.kind and c.status in ('On file', 'Not required') and (c.expires is null or c.expires >= current_date))) as ok from used u),
       ending as (select c.what, c.ends from contract_terms c where c.ends between current_date and current_date + 90)
  select 'days', see.name, (select sum(extract(epoch from issued_at - asked) / 86400) from sent), (select count(*) from sent)::numeric, null::numeric, null::numeric, null::text, null::text, '#/business_office/requisitions' from see where see.ok
  union all select 'late', see.name, (select count(*) from late), null, null, null, null, (select 'Call ' || coalesce(vendor, 'the vendor') || ' about ' || id || ' first.' from late order by issued_at limit 1), '#/business_office/purchase-orders' from see where see.ok
  union all select 'paperwork', see.name, count(*) filter (where ven.ok), count(*), null, null, null,
         (select 'Ask ' || n.name || ' for what is missing.' from ven v join records n on n.id = v.vendor where not v.ok order by n.name limit 1), '#/business_office/vendors' from see, ven where see.ok group by see.name
  union all select 'contracts', see.name, (select count(*) from ending), null, null, null, null, (select 'Next to end: ' || what || ', ' || to_char(ends, 'FMMonth FMDD') || '.' from ending order by ends limit 1), '#/business_office/contracts' from see where see.ok
  union all select 'stock', see.name, (select count(*) from inventory where on_hand <= reorder_point), null, null, null, null, null, '#/business_office/inventory' from see where see.ok
  union all select 'my_orders', null, (select count(*) from sent where issued_by = w.me), null, null, null, null, null, '#/business_office/purchase-orders' from w, see where see.ok and exists (select 1 from purchase_orders p where p.issued_by = w.me)
$$;
revoke all on function procurement_measures(jsonb) from public, anon, authenticated;
select _register_provider('measure', 'procurement.orders', 'procurement', 'procurement_measures(jsonb)', 'Purchasing');

create or replace function payroll_measures(p_args jsonb) returns table (key text, who text, num numeric, base numeric, was numeric, target numeric, label text, next text, link text)
language sql stable security definer set search_path = public as $$
  with w as (select * from _measure_window(p_args)), y as (select (_answer_year() ->> 'starts_on')::date as d1), see as (select dept_staff(dept_for('payroll')) as ok, _measure_dept('payroll') as name),
       b as (select x.* from pay_run_exceptions x join pay_runs r on r.id = x.run where x.blocking and r.status <> 'Released')
  select 'blocking', see.name, (select count(*) from b)::numeric, null::numeric, null::numeric, null::numeric, null::text, (select 'First: ' || message from b order by run, kind limit 1), '#/business_office/pay-runs' from see where see.ok
  union all select 'voids', see.name, count(c.id) filter (where c.status = 'Voided'), count(c.id), null, null, null, null, '#/business_office/pay-runs' from see, y left join paychecks c on c.pay_date >= y.d1 where see.ok group by see.name
  union all select 'adjustments', see.name, (select count(*) from pay_adjustments where status = 'Pending'), null, null, null, null, null, '#/business_office/payroll' from see where see.ok
  union all select 'my_runs', null, (select count(*) from pay_runs r where (r.drafted_by = w.me and r.drafted_at >= w.t1 and r.drafted_at < w.t2) or (r.approved_by = w.me and r.approved_at >= w.t1 and r.approved_at < w.t2) or (r.released_by = w.me and r.released_at >= w.t1 and r.released_at < w.t2)),
         null, null, null, null, null, '#/business_office/pay-runs' from w, see where see.ok and _measure_tier() <> 'chief' and coalesce(current_level(), 0) < 5
$$;
revoke all on function payroll_measures(jsonb) from public, anon, authenticated;
select _register_provider('measure', 'payroll.runs', 'payroll', 'payroll_measures(jsonb)', 'Payroll');

-- ------------------------------------------------------------------------------------------------ Human Resource
create or replace function people_measures(p_args jsonb) returns table (key text, who text, num numeric, base numeric, was numeric, target numeric, label text, next text, link text)
language sql stable security definer set search_path = public as $$
  with w as (select * from _measure_window(p_args)), y as (select (_answer_year() ->> 'starts_on')::date as d1), see as (select hr_staff(w.me) or coalesce(current_level(), 0) = 5 as ok, _measure_dept('people') as name from w),
       jobs as (select * from job_postings where status = 'Open'), exp as (select * from credential_status where status in ('Expired', 'Critical'))
  select 'filled', see.name, count(*) filter (where p.status = 'Filled')::numeric, count(*)::numeric, null::numeric, null::numeric, null::text,
         case when count(*) filter (where p.status = 'Vacant') > 0 then count(*) filter (where p.status = 'Vacant') || ' vacant, ' || (select count(*) from jobs) || ' posted.' end, '#/hr/positions'
    from see, positions p where see.ok and p.status in ('Filled', 'Vacant') group by see.name
  union all select 'credentials', see.name, (select count(*) from exp), null, null, null, null, (select case when status = 'Expired' then 'Expired first: ' else 'Ending first: ' end || credential || '.' from exp order by days_left limit 1), '#/hr/credentials' from see where see.ok
  union all select 'leave_waiting', see.name, (select count(*) from absences where status = 'Requested'), null, null, null, null, null, '#/hr/leave' from see where see.ok
  union all select 'onboarding', see.name, count(o.id) filter (where (o.done_at at time zone _tz())::date <= o.due), count(o.id), null, null, null,
         case when count(o.id) filter (where o.done_at is null) > 0 then count(o.id) filter (where o.done_at is null) || case when count(o.id) filter (where o.done_at is null) = 1 then ' step is' else ' steps are' end || ' past their date.' end, '#/hr/onboarding'
    from see, y left join onboarding_items o on o.due >= y.d1 and o.due < current_date where see.ok group by see.name
  union all select 'open_days', see.name, (select sum(current_date - coalesce(opens_on, created_at::date)) from jobs), (select count(*) from jobs), null, null, null,
         (select 'Open longest: ' || title || '.' from jobs order by coalesce(opens_on, created_at::date) limit 1), '#/hr/hiring' from see where see.ok
  union all select 'cleared', see.name, count(*) filter (where exists (select 1 from background_checks b where b.person = e.person and b.result = 'Cleared')), count(*), null, null, null, null, '#/hr/people'
    from see, hr_employees e where see.ok and e.status <> 'Terminated' group by see.name
  union all select 'my_steps', null, (select count(*) from onboarding_items o where o.done_by = w.me and o.done_at >= w.t1 and o.done_at < w.t2), null, null, null, null, null, '#/hr/onboarding'
    from w, see where see.ok and _measure_tier() <> 'chief'
$$;
revoke all on function people_measures(jsonb) from public, anon, authenticated;
select _register_provider('measure', 'people.hr', 'people', 'people_measures(jsonb)', 'Human Resource');

-- Timesheets are HR's records, and Payroll waits on them: both offices see how many are approved
create or replace function people_timesheet_measures(p_args jsonb) returns table (key text, who text, num numeric, base numeric, was numeric, target numeric, label text, next text, link text)
language sql stable security definer set search_path = public as $$
  with see as (select dept_staff(dept_for('payroll')) as pay, hr_staff(current_person_id()) or coalesce(current_level(), 0) = 5 as hr, _measure_dept('payroll') as name),
       wk as (select max(week_start) as d from timesheets where week_start + 7 <= current_date)
  select 'approved', coalesce(see.name, 'Payroll'), count(t.id) filter (where t.status = 'Approved')::numeric, count(t.id)::numeric, null::numeric, null::numeric, null::text,
         case when count(t.id) filter (where t.status in ('Open', 'Returned')) > 0 then count(t.id) filter (where t.status in ('Open', 'Returned')) || ' not sent in yet.'
              when count(t.id) filter (where t.status = 'Submitted') > 0 then count(t.id) filter (where t.status = 'Submitted') || ' waiting on a supervisor.' end,
         case when see.pay then '#/business_office/payroll' else '#/hr/time' end
    from see, wk left join timesheets t on t.week_start = wk.d where see.pay or see.hr group by see.name, see.pay
$$;
revoke all on function people_timesheet_measures(jsonb) from public, anon, authenticated;
select _register_provider('measure', 'people.timesheets', 'people', 'people_timesheet_measures(jsonb)', 'Timesheets');

create or replace function people_hiring_measures(p_args jsonb) returns table (key text, who text, num numeric, base numeric, was numeric, target numeric, label text, next text, link text)
language sql stable security definer set search_path = public as $$
  with me as (select current_person_id() as id, _measure_my_campuses() as campuses, _measure_tier() as tier)
  select 'my_filled', _measure_place(me.campuses), count(*) filter (where p.status = 'Filled')::numeric, count(*)::numeric, null::numeric, null::numeric, null::text,
         (array_agg('Vacant: ' || p.title || '.' order by p.title) filter (where p.status = 'Vacant'))[1], '#/hr/hiring'
    from me, positions p where me.tier = 'lead' and cardinality(me.campuses) > 0 and p.campus = any (me.campuses) and p.status in ('Filled', 'Vacant') group by me.campuses
  union all
  select 'my_applicants', null, (select count(*) from applications a join job_postings j on j.id = a.posting where j.hiring_manager = me.id and a.status = 'Manager review'), null, null, null, null, null, '#/hr/hiring'
    from me where exists (select 1 from job_postings j where j.hiring_manager = me.id and j.status = 'Open')
$$;
revoke all on function people_hiring_measures(jsonb) from public, anon, authenticated;
select _register_provider('measure', 'people.hiring', 'people', 'people_hiring_measures(jsonb)', 'Hiring');

-- ------------------------------------------------------------------------------------------------ Substitutes
create or replace function employee_sub_measures(p_args jsonb) returns table (key text, who text, num numeric, base numeric, was numeric, target numeric, label text, next text, link text)
language sql stable security definer set search_path = public as $$
  with w as (select * from _measure_window(p_args)), y as (select (_answer_year() ->> 'starts_on')::date as d1),
       office as (select _measure_office('employee') or hr_staff(current_person_id()) as ok),
       see as (select case when office.ok then _measure_dept('employee') else _measure_place(_measure_my_campuses()) end as name, office.ok as every, _measure_my_campuses() as ids from office
                where office.ok or (cardinality(_measure_my_campuses()) > 0 and (_measure_tier() = 'lead' or campus_roles(current_person_id()) && array['Administrative Assistant', 'Attendance Clerk']))),
       j as (select s.* from sub_jobs s, see where (see.every or s.campus = any (see.ids)) and s.status in ('Open', 'Filled', 'Unfilled')),
       sub as (select p.person from w, sub_profiles p where p.person = w.me)
  select 'fill', see.name, (select count(*) from j, w where j.starts between w.d1 and w.d2 and j.starts <= current_date and j.status = 'Filled')::numeric, (select count(*) from j, w where j.starts between w.d1 and w.d2 and j.starts <= current_date)::numeric, null::numeric, null::numeric, null::text,
         (select 'Still open for ' || to_char(starts, 'FMDay') || ': ' || title || '.' from j where status = 'Open' and starts between current_date and current_date + 7 order by starts limit 1), '#/campus/subs' from see
  union all select 'open', see.name, (select count(*) from j where status = 'Open' and starts between current_date and current_date + 7), null, null, null, null, null, '#/campus/subs' from see
  union all select 'my_days', null, (select count(*) from y, sub_jobs s where s.assigned_sub = sub.person and s.status = 'Filled' and s.starts >= y.d1 and s.starts <= current_date), null, null, null, null, null, '#/campus/sub-jobs' from sub
  union all select 'my_kept', null, (select count(*) from y, sub_jobs s where s.assigned_sub = sub.person and s.status = 'Filled' and s.starts >= y.d1),
         (select count(distinct s.id) from y, sub_jobs s left join sub_offers o on o.job = s.id and o.sub = sub.person and o.response = 'Cancelled' where s.starts >= y.d1 and ((s.assigned_sub = sub.person and s.status = 'Filled') or o.id is not null)), null, null, null, null, '#/campus/sub-jobs' from sub
  union all select 'my_open', null, (select count(*) from sub_offers o join sub_jobs s on s.id = o.job where o.sub = sub.person and o.response is null and s.status = 'Open' and s.starts >= current_date), null, null, null, null,
         (select 'Next: ' || s.title || ', ' || to_char(s.starts, 'FMDay, FMMonth FMDD') || '.' from sub_offers o join sub_jobs s on s.id = o.job where o.sub = sub.person and o.response is null and s.status = 'Open' and s.starts >= current_date order by s.starts limit 1), '#/campus/sub-jobs' from sub
$$;
revoke all on function employee_sub_measures(jsonb) from public, anon, authenticated;
select _register_provider('measure', 'employee.subs', 'employee', 'employee_sub_measures(jsonb)', 'Substitutes');

-- ------------------------------------------------------------------------------------------------ every employee
-- Core's own, so nobody on the staff ever opens a blank Dashboard, whichever stacks the district uses.
create or replace function core_everyone_measures(p_args jsonb) returns table (key text, who text, num numeric, base numeric, was numeric, target numeric, label text, next text, link text)
language sql stable security definer set search_path = public as $$
  with w as (select * from _measure_window(p_args)), staff as (select w.me from w where coalesce(current_level(), 0) between 1 and 5), y as (select coalesce((_answer_year() ->> 'starts_on')::date, date_trunc('year', current_date)::date) as d1),
       tr as (select t from staff, jsonb_array_elements(my_training()) t),
       cr as (select c.credential, c.status, c.days_left from staff join credential_status c on c.person = staff.me),
       hourly as (select staff.me from staff join hr_employees e on e.person = staff.me and e.pay_type = 'Hourly' and e.status <> 'Terminated'),
       ts as (select t.* from w, hourly join timesheets t on t.person = hourly.me where t.week_start + 6 between w.d1 and w.d2 and t.week_start + 8 < current_date),
       -- a task's title can name another person, so the page says only when it was due
       tk as (select k.due, a.id from staff join task_assignments a on a.assignee = staff.me and a.status = 'Assigned' join tasks k on k.id = a.task_id and k.status = 'Open'),
       pa as (select e.title, e.sent_at from staff join sig_recipients r on r.person = staff.me and r.status in ('Notified', 'Viewed') and r.role = 'Signer' join sig_envelopes e on e.id = r.envelope and e.status = 'Sent'),
       rq as (select o.status = 'Completed' as done from staff, y, work_orders o where o.created_by = staff.me and o.created_at >= y.d1
              union all select t.status in ('Resolved', 'Closed') from staff, y, it_tickets t where t.requester_person = staff.me and t.created_at >= y.d1)
  select 'training', null::text, (select count(*) from tr where t ->> 'status' = 'Complete')::numeric, (select count(*) from tr)::numeric, null::numeric, null::numeric, null::text,
         (select 'Next: ' || (t ->> 'title') || case when (t ->> 'due')::date < current_date then ', which was due ' else ', due ' end || to_char((t ->> 'due')::date, 'FMMonth FMDD') || '.' from tr where t ->> 'status' <> 'Complete' order by t ->> 'due' limit 1), '#/campus/my-day' from staff
  union all select 'credentials', null, (select count(*) from cr where status <> 'Expired'), (select count(*) from cr), null, null, null,
         (select case when status = 'Expired' then 'Renew your ' else 'Your ' end || credential || case when status = 'Expired' then '.' else ' ends in ' || days_left || ' days.' end from cr where status in ('Expired', 'Critical', 'Expiring') order by days_left limit 1), '#/campus/my-day'
    from staff where exists (select 1 from cr)
  union all select 'timesheets', null, (select count(*) from ts where status in ('Submitted', 'Approved') and (submitted_at is null or (submitted_at at time zone _tz())::date <= week_start + 8)), (select count(*) from ts), null, null, null,
         (select 'Send the week of ' || to_char(week_start, 'FMMonth FMDD') || '.' from ts where status in ('Open', 'Returned') order by week_start limit 1), '#/hr/my-hr' from hourly
  union all select 'tasks', null, (select count(*) from tk where due < current_date), null, null, null, null, (select 'Start with the one that was due ' || to_char(due, 'FMMonth FMDD') || '.' from tk where due < current_date order by due limit 1), '#/me' from staff where exists (select 1 from tk)
  union all select 'papers', null, (select count(*) from pa), null, null, null, null, (select 'Sign: ' || title || '.' from pa order by sent_at limit 1), '#/me' from staff
  union all select 'requests', null, (select count(*) from rq where done), (select count(*) from rq), null, null, null, null, '#/work_orders/work-orders' from staff where exists (select 1 from rq)
$$;
revoke all on function core_everyone_measures(jsonb) from public, anon, authenticated;
select _register_provider('measure', 'core.everyone', 'core', 'core_everyone_measures(jsonb)', 'Everyone');

-- ------------------------------------------------------------------------------------------------ Planning and grants
-- A plan's objectives are the district's own goals with a baseline and a target, so they lead the superintendent's and
-- the academic chief's Dashboards, and a principal's shows the campus plan's.
create or replace function planning_measures(p_args jsonb) returns table (key text, who text, num numeric, base numeric, was numeric, target numeric, label text, next text, link text)
language sql stable security definer set search_path = public as $$
  with me as (select current_person_id() as id, coalesce(current_level(), 0) as lvl, app_staff('planning_funding') as office, _measure_office('learning') as academic,
                     array(select u.id from org_units u where u.kind = 'campus' and u.head_person = current_person_id()
                           union select a.department_id from role_assignments a join org_units u on u.id = a.department_id and u.kind = 'campus' join roles r on r.name = a.role
                                  where a.person_id = current_person_id() and assignment_active(a) and r.base in ('Principal', 'Assistant Principal')) as campuses),
       pl as (select p.*, coalesce(u.name, 'District plan') as named from pf_plans p left join org_units u on u.id = p.unit where p.status = 'Approved'),
       ob as (select o.*, pl.named, pl.kind as plan_kind, pl.unit as plan_unit, m.value as latest, m.on_date
                from pf_objectives o join pf_goals g on g.id = o.goal join pl on pl.id = g.plan
                left join lateral (select x.value, x.on_date from pf_measurements x where x.objective = o.id order by x.on_date desc, x.created_at desc limit 1) m on true
               where o.target is not null and o.baseline is not null and o.target <> o.baseline),
       ac as (select a.*, pl.kind as plan_kind, pl.unit as plan_unit from pf_actions a join pf_strategies s on s.id = a.strategy join pf_objectives o on o.id = s.objective join pf_goals g on g.id = o.goal join pl on pl.id = g.plan),
       rv as (select r.status, wd.due_on, wd.name from pf_review_windows wd join pf_reviews r on r.review_window = wd.id where wd.opens_on <= current_date)
  -- an objective that should go down is turned round, so "better" always reads the same way
  select 'objective/' || ob.id, ob.named, case when ob.target > ob.baseline then ob.latest end, case when ob.latest is not null then 1 end, ob.baseline, ob.target,
         left(coalesce(ob.measure, ob.statement), 90) || case when ob.unit = '%' then ' (%)' else '' end,
         case when ob.latest is null then 'Record the first measurement.' when ob.on_date < current_date - 60 then 'The last measurement is from ' || to_char(ob.on_date, 'FMMonth FMDD') || '. Record a new one.' end, '#/planning_funding/progress'
    from me, ob where ob.target > ob.baseline and ((ob.plan_kind = 'District' and (me.office or me.lvl = 5 or (me.academic and _measure_tier() = 'chief'))) or ob.plan_unit = any (me.campuses) or ob.owner = me.id)
  union all
  select 'actions', case when me.office or me.lvl = 5 then _measure_dept('planning') else (select u.name from org_units u where u.id = me.campuses[1]) end,
         count(*) filter (where ac.status = 'Done'), count(*), null, null, null, (array_agg('Next: ' || ac.title || '.' order by ac.due_on) filter (where ac.status = 'Open'))[1], '#/planning_funding/progress'
    from me, ac where ac.due_on <= current_date and (me.office or me.lvl = 5 or ac.plan_unit = any (me.campuses)) group by me.office, me.lvl, me.campuses
  union all
  select 'reviews', _measure_dept('planning'), count(*) filter (where rv.status = 'Filed'), count(*), null, null, null, (array_agg(rv.name || ' closes ' || to_char(rv.due_on, 'FMMonth FMDD') || '.' order by rv.due_on) filter (where rv.status <> 'Filed'))[1], '#/planning_funding/progress'
    from me, rv where me.office group by me.office having count(*) > 0
  union all
  select 'my_actions', null, count(*) filter (where ac.status = 'Done'), count(*), null, null, null, (array_agg('Next: ' || ac.title || ', due ' || to_char(ac.due_on, 'FMMonth FMDD') || '.' order by ac.due_on) filter (where ac.status = 'Open'))[1], '#/planning_funding/progress'
    from me join ac on ac.owner = me.id group by me.id
$$;
revoke all on function planning_measures(jsonb) from public, anon, authenticated;
select _register_provider('measure', 'planning.objectives', 'planning', 'planning_measures(jsonb)', 'Improvement plans');

create or replace function federal_programs_measures(p_args jsonb) returns table (key text, who text, num numeric, base numeric, was numeric, target numeric, label text, next text, link text)
language sql stable security definer set search_path = public as $$
  with see as (select module_staff('federal_programs') as ok, _measure_dept('federal_programs') as name), r as (select * from fp_requirements where status not in ('Not applicable', 'Archived'))
  select 'accepted', see.name, count(*) filter (where r.status = 'Accepted')::numeric, count(*)::numeric, null::numeric, null::numeric, null::text, null::text, '#/planning_funding/compliance' from see, r where see.ok group by see.name
  union all select 'review', see.name, (select count(*) from r where status in ('Submitted', 'Under review', 'Resubmitted')), null, null, null, null, (select 'Review first: ' || name || '.' from r where status in ('Submitted', 'Under review', 'Resubmitted') order by submitted_at limit 1), '#/planning_funding/compliance' from see where see.ok
  union all select 'late', see.name, (select count(*) from r where status <> 'Accepted' and due_on < current_date), null, null, null, null, (select 'Ask about: ' || name || '.' from r where status <> 'Accepted' and due_on < current_date order by due_on limit 1), '#/planning_funding/compliance' from see where see.ok
  union all select 'mine', null, count(*) filter (where r.status in ('Submitted', 'Under review', 'Resubmitted', 'Accepted')), count(*), null, null, null,
         (array_agg('Next: ' || r.name || case when r.due_on is not null then ', due ' || to_char(r.due_on, 'FMMonth FMDD') else '' end || '.' order by (r.status = 'Returned') desc, r.due_on nulls last, r.name) filter (where r.status in ('Assigned', 'In progress', 'Returned')))[1], '#/planning_funding/compliance'
    from r where r.responsible = current_person_id() having count(*) > 0
$$;
revoke all on function federal_programs_measures(jsonb) from public, anon, authenticated;
select _register_provider('measure', 'federal_programs.proof', 'federal_programs', 'federal_programs_measures(jsonb)', 'Grants');

-- ------------------------------------------------------------------------------------------------ Board office
create or replace function governance_measures(p_args jsonb) returns table (key text, who text, num numeric, base numeric, was numeric, target numeric, label text, next text, link text)
language sql stable security definer set search_path = public as $$
  with see as (select app_staff('governance') as ok, _measure_dept('governance') as name), t as (select _gov_today() as d),
       ob as (select o.* from governance_obligations o where o.status not in ('Done', 'Not needed')), di as (select * from board_directives where status in ('Open', 'In progress')),
       nx as (select id, meeting_date from board_meetings, t where status in ('Planned', 'Posted') and meeting_date >= t.d order by meeting_date limit 1),
       it as (select i.* from nx join agenda_items i on i.meeting = nx.id where i.status <> 'Withdrawn'),
       me as (select current_person_id() as id),
       mine as (select title, due_on, '#/governance/calendar' as link from ob, me where ob.responsible = me.id union all select description, due_on, '#/governance/directives' from di, me where di.responsible = me.id)
  select 'deadlines', see.name, (select count(*) from ob, t where ob.due_on < t.d)::numeric, null::numeric, null::numeric, null::numeric, null::text, (select 'First: ' || title || '.' from ob, t where due_on < t.d order by due_on limit 1), '#/governance/calendar' from see where see.ok
  union all select 'agenda', see.name, count(*) filter (where it.status = 'Ready'), count(*), null, null, null, (select 'Next to finish: ' || title || '.' from it x where x.status <> 'Ready' order by position nulls last, title limit 1), '#/governance/agendas' from see, it where see.ok group by see.name
  union all select 'directives', see.name, (select count(*) from di, t where di.due_on < t.d), null, null, null, null, (select 'Ask about: ' || left(description, 90) || '.' from di, t where due_on < t.d order by due_on limit 1), '#/governance/directives' from see where see.ok
  union all select 'policies', see.name, count(*) filter (where p.next_review_on >= t.d), count(*), null, null, null, (array_agg('Review next: ' || p.code || ', ' || p.title || '.' order by p.next_review_on) filter (where p.next_review_on < t.d))[1], '#/governance/policies'
    from see, t, board_policies p where see.ok and p.status = 'In force' and p.kind in ('Local', 'Regulation') and p.next_review_on is not null group by see.name
  union all select 'my_items', null, count(*) filter (where mine.due_on <= t.d + 30), null, null, null, null, (array_agg('Next: ' || left(mine.title, 90) || '.' order by mine.due_on))[1], (array_agg(mine.link order by mine.due_on))[1] from mine, t having count(*) > 0
$$;
revoke all on function governance_measures(jsonb) from public, anon, authenticated;
select _register_provider('measure', 'governance.board', 'governance', 'governance_measures(jsonb)', 'Board office');

create or replace function pir_measures(p_args jsonb) returns table (key text, who text, num numeric, base numeric, was numeric, target numeric, label text, next text, link text)
language sql stable security definer set search_path = public as $$
  with see as (select app_staff('public_information') as ok, _measure_dept('public_information') as name), y as (select (_answer_year() ->> 'starts_on')::date as d1), t as (select _pir_today() as d),
       r as materialized (select q.*, _pir_tenth(q) as tenth from see, y, pir_requests q where see.ok and (q.received_at at time zone _tz())::date >= y.d1),
       a as (select x.*, q.tracking_no from pir_assignments x join pir_requests q on q.id = x.request where x.status = 'Assigned' and q.status not in ('Closed', 'Withdrawn'))
  select 'on_time', see.name, (select count(*) from r where tenth ->> 'met_on' is not null and (tenth ->> 'met_on')::date <= (tenth ->> 'due')::date)::numeric,
         (select count(*) from r where tenth ->> 'met_on' is not null or (tenth ->> 'state') = 'passed')::numeric, null::numeric, null::numeric, null::text,
         (select 'Next 10th business day: ' || tracking_no || ', ' || to_char((tenth ->> 'due')::date, 'FMMonth FMDD') || '.' from r, t where tenth ->> 'state' = 'open' and (tenth ->> 'due')::date >= t.d order by (tenth ->> 'due')::date limit 1), '#/public_information/requests' from see where see.ok
  union all select 'open', see.name, (select count(*) from pir_requests where status not in ('Closed', 'Withdrawn')), null, null, null, null, null, '#/public_information/requests' from see where see.ok
  union all select 'searches', see.name, (select count(*) from a, t where a.due < t.d), null, null, null, null, (select 'Remind the department on ' || tracking_no || '.' from a, t where a.due < t.d order by a.due limit 1), '#/public_information/department-work' from see where see.ok
  union all select 'mine', null, count(*), null, null, null, null, (array_agg('Search for ' || a.tracking_no || ' by ' || to_char(a.due, 'FMMonth FMDD') || '.' order by a.due))[1], '#/public_information/department-work' from a where a.person = current_person_id() having count(*) > 0
  union all select 'my_requests', null, count(*), null, null, null, null, null, '#/public_information/requests' from pir_requests q where q.coordinator = current_person_id() and q.status not in ('Closed', 'Withdrawn') having count(*) > 0
$$;
revoke all on function pir_measures(jsonb) from public, anon, authenticated;
select _register_provider('measure', 'public_information.requests', 'public_information', 'pir_measures(jsonb)', 'Records requests');

create or replace function communications_measures(p_args jsonb) returns table (key text, who text, num numeric, base numeric, was numeric, target numeric, label text, next text, link text)
language sql stable security definer set search_path = public as $$
  with w as (select * from _measure_window(p_args)), see as (select app_staff('communications') as ok, _measure_dept('communications') as name),
       lang as (select count(*) as n from jsonb_array_elements_text(coalesce((select value from settings where key = 'comm_languages'), '["en"]'))),
       sent as (select m.*, (select count(distinct v.language) from comm_message_versions v where v.message = m.id and v.language <> m.language) + 1 as langs from w, comm_messages m where m.status = 'Sent' and not m.practice and m.sent_at >= w.t1 and m.sent_at < w.t2),
       wait as (select * from comm_messages where status = 'Awaiting approval')
  select 'delivered', see.name, count(d.id) filter (where d.status = 'Sent')::numeric, count(d.id) filter (where d.status in ('Sent', 'Failed', 'Skipped'))::numeric, null::numeric, null::numeric, null::text,
         case when count(d.id) filter (where d.status in ('Failed', 'Skipped')) > 0 then count(d.id) filter (where d.status in ('Failed', 'Skipped')) || ' did not go out. Ask the campus for a working address.' end, '#/communications/messages'
    from see left join sent on true left join comm_deliveries d on d.message = sent.id where see.ok group by see.name
  union all select 'languages', see.name, (select count(*) from sent, lang where sent.langs >= lang.n), (select count(*) from sent), null, null, null, null, '#/communications/messages' from see where see.ok
  union all select 'waiting', see.name, (select count(*) from wait), null, null, null, null, (select 'Read first: ' || title || '.' from wait order by drafted_at limit 1), '#/communications/messages' from see where see.ok
  union all select 'mine', null, (select count(*) from sent where drafted_by = w.me), null, null, null, null, null, '#/communications/messages' from w, see where see.ok and exists (select 1 from comm_messages m where m.drafted_by = w.me)
$$;
revoke all on function communications_measures(jsonb) from public, anon, authenticated;
select _register_provider('measure', 'communications.messages', 'communications', 'communications_measures(jsonb)', 'Communications');

-- ------------------------------------------------------------------------------------------------ counsel, and the System Architect
create or replace function core_legal_measures(p_args jsonb) returns table (key text, who text, num numeric, base numeric, was numeric, target numeric, label text, next text, link text)
language sql stable security definer set search_path = public as $$
  with see as (select exists (select 1 from legal_role_holders h where h.person_id = current_person_id() and h.role = 'legal_counsel' and h.ended_at is null) as ok), h as (select * from legal_holds where status = 'active')
  select 'orders', 'Legal', (select count(*) from court_orders where review_status in ('uploaded', 'under_review', 'ambiguous'))::numeric, null::numeric, null::numeric, null::numeric, null::text, null::text, '#/student_records/students' from see where see.ok
  union all select 'holds', 'Legal', count(*) filter (where h.next_review_date >= current_date), count(*), null, null, null, (array_agg('Review next: ' || h.matter_name || '.' order by h.next_review_date) filter (where h.next_review_date < current_date))[1], '#/public_information/legal' from see, h where see.ok having count(*) > 0
  union all select 'contracts', 'Legal', (select count(*) from contract_reviews where status = 'In review'), null, null, null, null, (select 'Oldest: ' || title || '.' from contract_reviews where status = 'In review' order by sent_at limit 1), '#/business_office/contracts' from see where see.ok
$$;
revoke all on function core_legal_measures(jsonb) from public, anon, authenticated;
select _register_provider('measure', 'core.legal', 'core', 'core_legal_measures(jsonb)', 'Legal');

create or replace function core_setup_measures(p_args jsonb) returns table (key text, who text, num numeric, base numeric, was numeric, target numeric, label text, next text, link text)
language sql stable security definer set search_path = public as $$
  with see as (select current_level() = 6 as ok), p as (select x.id, exists (select 1 from role_assignments a where a.person_id = x.id and assignment_active(a)) or exists (select 1 from org_units u where u.head_person = x.id) as ok from people x where x.active and x.level between 1 and 5),
       b as (select max(finished_at) as at from district_backups where status = 'ready')
  select 'sign_in', 'The district', count(*) filter (where p.ok)::numeric, count(*)::numeric, null::numeric, null::numeric, null::text,
         case when count(*) filter (where not p.ok) > 0 then count(*) filter (where not p.ok) || ' with no role yet.' end, '#/core/people' from see, p where see.ok having count(*) > 0
  union all select 'architects', 'The district', (select count(*) from people x where x.active and x.level = 6 and x.architect is distinct from 'Backup'), null, null, null, null, null, '#/core/security' from see where see.ok
  union all select 'departures', 'The district', (select count(*) from staff_departures d where d.status = 'Planned' and d.last_day < current_date), null, null, null, null, null, '#/core/people' from see where see.ok
  union all select 'backup', 'The district', (select extract(epoch from now() - at) / 86400 from b where at is not null), (select 1 from b where at is not null), null, null, null, (select 'Set up backups in Core, Backups.' from b where at is null), '#/core/backups' from see where see.ok
$$;
revoke all on function core_setup_measures(jsonb) from public, anon, authenticated;
select _register_provider('measure', 'core.setup', 'core', 'core_setup_measures(jsonb)', 'System setup');

select _hand_functions_to_app();
