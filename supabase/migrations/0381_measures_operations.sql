-- 0381 Measures for operations: buildings, technology, rentals, construction, energy, transportation and safety
-- (docs/design/goal-dashboards.md has the table of who sees which). The shape and the rules are 0380's: a provider
-- answers for the signed-in person only, by its stack's own read rule, and names nobody.

insert into goal_library (key, module, title, sort) values
  ('facilities.ready',      'facilities',     'Buildings are safe, clean and ready for class', 20),
  ('transportation.safe',   'transportation', 'Every rider gets to school safely and on time', 25),
  ('safety.ready',          'safety',         'Every campus is ready for an emergency', 15),
  ('technology.works',      'technology',     'Technology works when teachers and students need it', 30),
  ('capital.plan',          'capital',        'Building projects finish on time and within budget', 40),
  ('energy.use',            'energy',         'Buildings use less energy, and every bill is right', 45),
  ('rentals.open',          'rentals',        'The community can use our buildings, and gets a quick answer', 50);

insert into measure_library (id, goal, label, scope, kind, better, span, counts, control, rank, top_rank, feeds, limit_num, limit_basis, mark_num, mark_basis, mark_url) values
  -- Work Order
  ('facilities.work:on_time', 'facilities.ready', 'Repairs finished on time', 'unit', 'share', 'up', 'window',
   'Corrective work orders finished in the last four weeks, and how many were finished by the deadline for their priority.', 'yes', 1, 1, null, null, null, null, null, null),
  ('facilities.work:stayed_fixed', 'facilities.ready', 'Repairs that stayed fixed', 'unit', 'share', 'up', 'window',
   'Repairs on named equipment or in a named room, finished between two and six weeks ago, and how many had no new request for the same thing within two weeks.', 'partly', 2, null, null, null, null, null, null, null),
  ('facilities.work:days', 'facilities.ready', 'Days to finish a work order', 'unit', 'days', 'down', 'window',
   'From the day a work order is sent in to the day it is completed, on average, for those completed in the last four weeks.', 'partly', 3, 3, null, null, null,
   26.2, 'Middle district in the Council of the Great City Schools report for 2024-25 (28 large urban districts). It counts every work order, so use it as a guide.',
   'https://www.cgcs.org'),
  ('facilities.work:past', 'facilities.ready', 'Past deadline', 'unit', 'count', 'down', 'now',
   'Repairs still open after the deadline for their priority.', 'yes', 2, 4, null, null, null, null, null, null),
  ('facilities.work:open', 'facilities.ready', 'Open work orders', 'unit', 'count', 'none', 'now', 'Every work order that is not completed.', 'partly', 6, null, null, null, null, null, null, null),
  ('facilities.work:urgent', 'facilities.ready', 'Emergency and high priority', 'unit', 'count', 'none', 'now', 'Open work orders marked Emergency or High.', 'partly', null, null, null, null, null, null, null, null),
  ('facilities.work:unassigned', 'facilities.ready', 'Waiting to be assigned', 'unit', 'count', 'down', 'now', 'Open work orders nobody has yet.', 'yes', 5, null, null, null, null, null, null, null),
  ('facilities.work:pm', 'facilities.ready', 'Equipment with its upkeep on schedule', 'unit', 'share', 'up', 'now',
   'Equipment with a preventive maintenance schedule, and how much of it is not past its date.', 'yes', 4, 2, null, null, null, null, null, null),
  ('facilities.work:my_on_time', 'facilities.ready', 'My repairs finished on time', 'me', 'share', 'up', 'window',
   'Repairs assigned to you that you finished in the last four weeks, and how many made the deadline for their priority.', 'partly', 1, null, 'facilities.work:on_time', null, null, null, null, null),
  ('facilities.work:my_stayed_fixed', 'facilities.ready', 'My repairs that stayed fixed', 'me', 'share', 'up', 'window',
   'Repairs you finished on named equipment or in a named room, between two and six weeks ago, and how many had no new request for the same thing within two weeks. Old equipment can fail again after a good repair.', 'partly', 1, null, 'facilities.work:stayed_fixed', null, null, null, null, null),
  ('facilities.work:my_past', 'facilities.ready', 'My repairs past their deadline', 'me', 'count', 'down', 'now', 'Repairs assigned to you that are still open after their deadline.', 'partly', 2, null, 'facilities.work:past', null, null, null, null, null),
  ('facilities.work:my_done', 'facilities.ready', 'Jobs I finished', 'me', 'count', 'none', 'window',
   'Every work order assigned to you that was completed in the last four weeks. A count, not a score: one hard job can take the place of ten easy ones.', 'yes', 3, null, null, null, null, null, null, null),
  ('facilities.cleanliness:cleanliness_target', 'facilities.ready', 'Areas at their cleanliness target', 'unit', 'share', 'up', 'now',
   'At each campus''s latest cleanliness inspection, the areas at the level the district expects or better.', 'yes', 3, 5, null, null, null, null, null, null),
  ('facilities.cleanliness:cleanliness_level', 'facilities.ready', 'Cleanliness level, campus average', 'unit', 'average', 'down', 'now',
   'The average of each campus''s latest inspection, on the five-level scale: 1 is the cleanest and 5 the least clean.', 'yes', null, null, null, null, null, null, null, null),
  ('facilities.cleanliness:inspected', 'facilities.ready', 'Campuses inspected on schedule', 'unit', 'share', 'up', 'now',
   'Campuses with a cleanliness inspection inside the district''s number of days.', 'yes', 4, null, null, null, null, null, null, null),
  ('facilities.cleanliness:my_campus', 'facilities.ready', 'How clean my campus is', 'unit', 'share', 'up', 'now',
   'At your campus''s latest cleanliness inspection, the areas at the level the district expects or better. It is the campus''s number, not one person''s.', 'yes', 1, null, null, null, null, null, null, null),
  -- Technology
  ('technology.tickets:on_time', 'technology.works', 'Tickets resolved on time', 'unit', 'share', 'up', 'window',
   'Technology tickets resolved in the last four weeks, and how many were resolved by the time set for their priority.', 'yes', 1, 1, null, null, null, null, null, null),
  ('technology.tickets:stayed_fixed', 'technology.works', 'Tickets that stayed fixed', 'unit', 'share', 'up', 'window',
   'Tickets on a named device or in a named room, resolved between two and six weeks ago, and how many had no new ticket for the same thing within two weeks.', 'partly', 2, null, null, null, null, null, null, null),
  ('technology.tickets:days', 'technology.works', 'Days to resolve a ticket', 'unit', 'days', 'down', 'window', 'From the day a ticket is opened to the day it is resolved, on average.', 'partly', 4, 4, null, null, null, null, null, null),
  ('technology.tickets:past', 'technology.works', 'Tickets past their time', 'unit', 'count', 'down', 'now', 'Open tickets past the time set for their priority.', 'yes', 2, 5, null, null, null, null, null, null),
  ('technology.tickets:unassigned', 'technology.works', 'Tickets waiting for someone', 'unit', 'count', 'down', 'now', 'Open tickets nobody has yet.', 'yes', 5, null, null, null, null, null, null, null),
  ('technology.tickets:open', 'technology.works', 'Open tickets', 'unit', 'count', 'none', 'now', 'Every ticket not resolved or closed.', 'partly', null, null, null, null, null, null, null, null),
  ('technology.tickets:my_logged', 'technology.works', 'Tickets I logged', 'me', 'count', 'none', 'window', 'Tickets you entered for the people who called or came by in the last four weeks. A count, not a score.', 'yes', 4, null, null, null, null, null, null, null),
  ('technology.tickets:my_on_time', 'technology.works', 'My tickets resolved on time', 'me', 'share', 'up', 'window', 'Tickets assigned to you that were resolved in the last four weeks, and how many made the time set for their priority.', 'partly', 1, null, 'technology.tickets:on_time', null, null, null, null, null),
  ('technology.tickets:my_stayed_fixed', 'technology.works', 'My tickets that stayed fixed', 'me', 'share', 'up', 'window',
   'Tickets you resolved on a named device or in a named room, between two and six weeks ago, and how many had no new ticket for the same thing within two weeks.', 'partly', 1, null, 'technology.tickets:stayed_fixed', null, null, null, null, null),
  ('technology.tickets:my_past', 'technology.works', 'My tickets past their time', 'me', 'count', 'down', 'now', 'Open tickets assigned to you that are past the time set for their priority. One waiting on a part or on the requester still counts, so check those first.', 'partly', 2, null, 'technology.tickets:past', null, null, null, null, null),
  ('technology.tickets:my_done', 'technology.works', 'Tickets I resolved', 'me', 'count', 'none', 'window', 'Tickets assigned to you that were resolved in the last four weeks. A count, not a score.', 'yes', 3, null, null, null, null, null, null, null),
  ('technology.network:up', 'technology.works', 'Network equipment working', 'unit', 'share', 'up', 'now', 'Monitored switches, access points and other network equipment that answer right now.', 'partly', 3, 2, null, null, null, null, null, null),
  ('technology.network:alerts', 'technology.works', 'Network alerts nobody has picked up', 'unit', 'count', 'down', 'now', 'Critical or major network problems that are still going on and that no one has acknowledged.', 'yes', 6, null, null, null, null, null, null, null),
  ('technology.security:evidence', 'technology.works', 'Security requirements with current proof', 'unit', 'share', 'up', 'now', 'Cybersecurity requirements on the district''s list with proof on file that has not expired.', 'yes', 7, 3, null, null, null, null, null, null),
  ('technology.buying:orders', 'technology.works', 'Technology orders waiting more than two weeks', 'unit', 'count', 'down', 'now', 'Approved technology purchases with an order out for more than two weeks and nothing received.', 'partly', 8, null, null, null, null, null, null, null),
  -- Facility Rental
  ('rentals.bookings:answer_days', 'rentals.open', 'Days to answer a request', 'unit', 'days', 'down', 'window', 'From the day a request comes in to the day it is approved or denied, on average, for those decided in the last four weeks.', 'yes', 1, 1, null, null, null, null, null, null),
  ('rentals.bookings:waiting', 'rentals.open', 'Requests waiting for an answer', 'unit', 'count', 'down', 'now', 'Rental requests nobody has approved or denied.', 'yes', 2, null, null, null, null, null, null, null),
  ('rentals.bookings:paid', 'rentals.open', 'Coming events paid in full', 'unit', 'share', 'up', 'now', 'Approved events in the next 30 days with a price, and how many are paid.', 'partly', 3, 2, null, null, null, null, null, null),
  ('rentals.bookings:income', 'rentals.open', 'Rental income', 'unit', 'money', 'up', 'window', 'Payments received for facility rentals in the last four weeks.', 'partly', 4, null, null, null, null, null, null, null),
  ('rentals.bookings:my_answers', 'rentals.open', 'Requests I answered', 'me', 'count', 'none', 'window', 'Rental requests you approved or denied in the last four weeks. A count, not a score.', 'yes', 3, null, 'rentals.bookings:answer_days', null, null, null, null, null),
  -- Project Management
  ('capital.projects:budget', 'capital.plan', 'Projects within budget', 'unit', 'share', 'up', 'now', 'Projects whose commitments and spending so far fit the approved budget.', 'partly', 1, 1, null, null, null, null, null, null),
  ('capital.projects:changes', 'capital.plan', 'Change orders, as a share of the contracts', 'unit', 'share', 'down', 'now', 'Approved change orders against the original amount of the active construction contracts.', 'partly', 2, 2, null,
   25, 'Law: a contract of $1 million or more may not grow by more than 25% through change orders (Educ. Code 44.0411). Normal practice is far below that.', null, null, null),
  ('capital.projects:rfis', 'capital.plan', 'Questions answered by their due date', 'unit', 'share', 'up', 'year', 'Contractor questions (RFIs) answered this school year, and how many were answered by the date they were due.', 'partly', 3, null, null, null, null, null, null, null),
  ('capital.projects:late_items', 'capital.plan', 'Questions and submittals past due', 'unit', 'count', 'down', 'now', 'Open RFIs and submittals past their due date, whoever has them.', 'partly', 4, 3, null, null, null, null, null, null),
  ('capital.projects:pay_days', 'capital.plan', 'Days to approve a pay application', 'unit', 'days', 'down', 'year', 'From the day a contractor submits it to the day the district approves it, on average, this school year.', 'yes', 5, null, null, null, null, null, null, null),
  ('capital.projects:my_late', 'capital.plan', 'Past due on my projects', 'me', 'count', 'down', 'now', 'Open RFIs and submittals past their due date on the projects you manage.', 'partly', 1, null, 'capital.projects:late_items', null, null, null, null, null),
  ('capital.projects:my_budget', 'capital.plan', 'My projects within budget', 'me', 'share', 'up', 'now', 'The projects you manage whose commitments and spending so far fit the approved budget.', 'partly', 2, null, 'capital.projects:budget', null, null, null, null, null),
  -- Energy Management
  ('energy.sites:use', 'energy.use', 'Electricity against the same months last year', 'unit', 'share', 'down', 'now', 'Electricity on the last three months of bills, as a share of the same months a year before. Under 100% means less was used. It is not adjusted for weather.', 'partly', 1, 1, null, null, null, null, null, null),
  ('energy.sites:budget', 'energy.use', 'Energy cost against budget', 'unit', 'share', 'down', 'now', 'Utility bills this fiscal year as a share of the budget for the same months. Under 100% is under budget.', 'partly', 2, 2, null, null, null, null, null, null),
  ('energy.sites:open', 'energy.use', 'Energy problems still open', 'unit', 'count', 'down', 'now', 'Energy problems the system found that nobody has resolved or dismissed.', 'yes', 3, null, null, null, null, null, null, null),
  ('energy.sites:cost', 'energy.use', 'What the open problems cost each month', 'unit', 'money', 'down', 'now', 'The estimated monthly cost of the energy problems still open. An estimate, not a bill.', 'yes', 4, 3, null, null, null, null, null, null),
  ('energy.sites:flagged', 'energy.use', 'Flagged bills waiting for a look', 'unit', 'count', 'down', 'now', 'Utility bills the checks flagged that nobody has reviewed.', 'yes', 5, null, null, null, null, null, null, null),
  ('energy.sites:my_closed', 'energy.use', 'Energy problems I closed', 'me', 'count', 'none', 'window', 'Energy problems you resolved or dismissed in the last four weeks. A count, not a score.', 'yes', 3, null, 'energy.sites:open', null, null, null, null, null),
  -- Transportation
  ('transportation.buses:covered', 'transportation.safe', 'Routes with a driver and a bus today', 'unit', 'share', 'up', 'now', 'Active routes with an active driver, or a substitute for today, and a bus in service.', 'yes', 1, 1, null, null, null, null, null, null),
  ('transportation.buses:pretrips', 'transportation.safe', 'Pre-trip inspections done', 'unit', 'share', 'up', 'window', 'School days in the last four weeks times the active routes, and how many have a pre-trip inspection on record.', 'yes', 2, 2, null, null, null, null, null, null),
  ('transportation.buses:qualified', 'transportation.safe', 'Drivers with current credentials', 'unit', 'share', 'up', 'now', 'Active drivers who hold every credential the district requires, none of it expired.', 'partly', 3, 3, null, null, null, null, null, null),
  ('transportation.buses:on_time', 'transportation.safe', 'Runs on time', 'unit', 'share', 'up', 'window', 'Runs followed by bus location in the last four weeks, and how many were not marked late. Only runs with location turned on are counted.', 'partly', 4, 4, null, null, null, null, null, null),
  ('transportation.buses:riders', 'transportation.safe', 'Riders waiting to be confirmed', 'unit', 'count', 'down', 'now', 'Riders whose right to ride a person still has to confirm.', 'yes', 5, null, null, null, null, null, null, null),
  ('transportation.buses:my_pretrips', 'transportation.safe', 'My pre-trip inspections', 'me', 'share', 'up', 'window', 'School days in the last four weeks since your first inspection, and how many have your pre-trip on record. A day off is not held against you: tell Transportation if one shows as missing.', 'partly', 1, null, 'transportation.buses:pretrips', null, null, null, null, null),
  ('transportation.buses:my_posttrips', 'transportation.safe', 'My post-trip checks', 'me', 'share', 'up', 'window', 'Days you did a pre-trip in the last four weeks, and how many also have your post-trip check, the walk to the back of the bus.', 'yes', 2, null, null, null, null, null, null, null),
  ('transportation.buses:my_found', 'transportation.safe', 'Bus problems I reported', 'me', 'count', 'none', 'window', 'Inspection items you marked as not right in the last four weeks. Finding a problem before the run is the job, so more is never worse.', 'yes', 3, null, null, null, null, null, null, null),
  -- Safety and Security
  ('safety.campuses:doors', 'safety.ready', 'Weekly door inspections done', 'unit', 'share', 'up', 'window', 'Full school weeks in the last four and the campuses in use, and how many have an exterior door inspection done during school hours.', 'yes', 1, 1, null,
   100, 'Rule: the exterior doors are inspected at least once every school week (19 TAC 103.1215).', null, null, null),
  ('safety.campuses:repairs', 'safety.ready', 'Door problems still open', 'unit', 'count', 'down', 'now', 'Door problems reported or in repair, or fixed and not checked again. A problem found is good news; one left open is not.', 'partly', 3, 3, null, null, null, null, null, null),
  ('safety.campuses:drills', 'safety.ready', 'Drills done this semester', 'unit', 'share', 'up', 'now', 'The drills each campus owes this semester, and how many are done.', 'yes', 2, 2, null,
   100, 'Rule: the State sets the drills each campus holds every semester (19 TAC 103.1209).', null, null, null),
  ('safety.campuses:findings', 'safety.ready', 'Audit findings past their date', 'unit', 'count', 'down', 'now', 'Open safety audit findings past the date to correct them.', 'partly', 4, null, null, null, null, null, null, null),
  ('safety.campuses:my_inspections', 'safety.ready', 'Door inspections I did', 'me', 'count', 'none', 'window', 'Door inspections you recorded in the last four weeks. A count, not a score.', 'yes', 2, null, 'safety.campuses:doors', null, null, null, null, null),
  ('safety.campuses:my_rechecks', 'safety.ready', 'Repairs I checked again', 'me', 'count', 'none', 'window', 'Fixed doors you checked again in the last four weeks.', 'yes', 3, null, 'safety.campuses:repairs', null, null, null, null, null);
update measure_library set mark_url = 'https://resources.finalsite.net/images/v1795011671/cgcsorg/sfef6dbsbmc1t6iwbmgn/ManagingforResultsKPIFullReport_2026_linkedTOC_2026-11-17.pdf' where mark_url = 'https://www.cgcs.org';

-- ------------------------------------------------------------------------------------------------ Work Order
create or replace function facilities_measures(p_args jsonb) returns table (key text, who text, num numeric, base numeric, was numeric, target numeric, label text, next text, link text)
language sql stable security definer set search_path = public as $$
  with w as (select * from _measure_window(p_args)), d as (select dept_for('facilities') as id),
       see as (select person_rank(w.me, d.id) >= 1 or chief_over(w.me, d.id) or coalesce(current_level(), 0) = 5 as ok, _measure_dept('facilities') as name, w.me from w, d),
       done as (select o.*, s.sla from w, work_orders o join work_order_sla s on s.work_order = o.id where o.status = 'Completed' and o.completed_at >= w.t1 and o.completed_at < w.t2),
       -- Quality beside speed. The same two weeks of waiting for every repair, so a recent one has no head start.
       kept as (select o.assigned_to, not exists (select 1 from work_orders n where n.kind = 'Corrective' and n.id <> o.id and n.created_at > o.completed_at and n.created_at < o.completed_at + interval '14 days'
                                                     and (n.asset = o.asset or (n.location = o.location and n.room = o.room and n.category = o.category))) as ok
                  from w, work_orders o where o.status = 'Completed' and o.kind = 'Corrective' and (o.asset is not null or (o.room is not null and o.category is not null))
                   and o.completed_at >= w.t1 - interval '14 days' and o.completed_at < w.t2 - interval '14 days'),
       op as (select o.*, s.sla from work_orders o join work_order_sla s on s.work_order = o.id where o.status <> 'Completed'),
       -- the job to look at first: the one furthest past its deadline, or due soonest
       mine as (select op.* from op, w where op.assigned_to = w.me and op.due_at is not null and op.kind = 'Corrective' order by op.due_at limit 1),
       first as (select op.* from op where op.sla = 'Breached' order by op.due_at limit 1),
       l as (select '#/work_orders/work-orders'::text as url)
  select m.key, see.name, m.num, m.base, null::numeric, null::numeric, null::text, m.next, l.url
    from see, l, lateral (
      select 'on_time' as key, count(*) filter (where sla = 'Met')::numeric as num, count(*) filter (where sla in ('Met', 'Missed'))::numeric as base,
             (select 'Look at ' || id || ' first: ' || title || '. It is the furthest past its deadline.' from first) as next from done
      union all select 'stayed_fixed', count(*) filter (where ok), count(*), null from kept
      union all select 'days', sum(extract(epoch from completed_at - created_at) / 86400), count(*), null from done
      union all select 'past', count(*) filter (where sla = 'Breached'), null, (select 'Look at ' || id || ' first: ' || title || '.' from first) from op
      union all select 'open', count(*), null, null from op
      union all select 'urgent', count(*) filter (where priority in ('Emergency', 'High')), null, null from op
      union all select 'unassigned', count(*) filter (where status = 'Open' and assigned_to is null), null,
                       (select 'Assign ' || id || ' first: ' || title || '.' from op where status = 'Open' and assigned_to is null
                         order by array_position(array['Emergency', 'High', 'Medium', 'Low'], priority), created_at limit 1) from op
    ) m where see.ok
  union all
  select 'pm', see.name, count(*) filter (where a.next_pm >= current_date), count(*), null, null, null,
         case when count(*) filter (where a.next_pm < current_date) > 0 then count(*) filter (where a.next_pm < current_date) || ' pieces of equipment are past their upkeep date.' end, '#/work_orders/assets-and-pm'
    from see, asset_details a where see.ok and a.pm_interval_days is not null and a.next_pm is not null group by see.name
  union all
  -- the person's own jobs: for anyone jobs are assigned to
  select m.key, null, m.num, m.base, null, null, null, m.next, l.url
    from l, w, lateral (
      select 'my_on_time' as key, count(*) filter (where sla = 'Met')::numeric as num, count(*) filter (where sla in ('Met', 'Missed'))::numeric as base,
             (select 'Next up: ' || id || ', ' || title || ', due ' || to_char(due_at at time zone _tz(), 'FMDay, FMMonth FMDD') || '.' from mine) as next from done where assigned_to = w.me
      union all select 'my_stayed_fixed', count(*) filter (where ok), count(*), null from kept where assigned_to = w.me
      union all select 'my_past', count(*) filter (where sla = 'Breached'), null, (select 'Start with ' || id || ': ' || title || '.' from mine where sla = 'Breached') from op where assigned_to = w.me
      union all select 'my_done', count(*), null, null from done where assigned_to = w.me
    ) m where exists (select 1 from work_orders o where o.assigned_to = w.me)
$$;
revoke all on function facilities_measures(jsonb) from public, anon, authenticated;
select _register_provider('measure', 'facilities.work', 'facilities', 'facilities_measures(jsonb)', 'Work orders');

create or replace function facilities_cleanliness_measures(p_args jsonb) returns table (key text, who text, num numeric, base numeric, was numeric, target numeric, label text, next text, link text)
language sql stable security definer set search_path = public as $$
  with last as (select distinct on (i.location) i.id, i.location, i.day from cleanliness_inspections i order by i.location, i.day desc, i.created_at desc, i.id),
       c as (select l.location, l.day, avg(r.level) as average, count(*) as rated, count(*) filter (where r.level <= r.target) as met from last l join cleanliness_ratings r on r.inspection = l.id group by l.location, l.day),
       every as (select greatest(1, coalesce(setting_num('cleanliness_inspection_days'), 30))::int as days),
       see as (select _cleanliness_reads() as ok, _measure_dept('facilities') as name),
       low as (select n.name, c.met, c.rated from c join records n on n.id = c.location where c.met < c.rated order by c.met::numeric / c.rated, n.name limit 1),
       mine as (select _measure_my_campuses() as ids)
  select 'cleanliness_target', see.name, coalesce(sum(c.met), 0), coalesce(sum(c.rated), 0), null::numeric, null::numeric, null::text,
         (select name || ' has the most to do: ' || met || ' of ' || rated || ' areas are at target.' from low), '#/work_orders/cleanliness' from see left join c on true where see.ok group by see.name
  union all select 'cleanliness_level', see.name, sum(c.average), count(c.average), null, null, null, null, '#/work_orders/cleanliness' from see left join c on true where see.ok group by see.name
  union all select 'inspected', see.name, count(*) filter (where c.day >= current_date - every.days), count(*), null, null, null,
         (select 'Inspect ' || n.name || ' next.' from c x join records n on n.id = x.location where x.day < current_date - every.days order by x.day limit 1), '#/work_orders/cleanliness'
    from see, every, c where see.ok group by see.name, every.days
  union all
  -- a campus's own number, for the people who work there and look after it
  select 'my_campus', _measure_place(array[c.location]), c.met, c.rated, null, null, null,
         (select 'Give ' || lower(r.area) || ' the most time this week: level ' || r.level || ', and the target is ' || r.target || '.'
            from last l join cleanliness_ratings r on r.inspection = l.id where l.location = c.location and r.level > r.target order by r.level - r.target desc, r.area limit 1), '#/work_orders/cleanliness'
    from mine, c where c.location = any (mine.ids) and cardinality(mine.ids) = 1
     and (_measure_tier() = 'lead' or exists (select 1 from position_assignments h join positions p on p.id = h.position
                                               where h.person = current_person_id() and (h.ends is null or h.ends >= current_date) and p.title ~* 'custod'))
$$;
revoke all on function facilities_cleanliness_measures(jsonb) from public, anon, authenticated;
select _register_provider('measure', 'facilities.cleanliness', 'facilities', 'facilities_cleanliness_measures(jsonb)', 'Cleanliness');

-- ------------------------------------------------------------------------------------------------ Technology
create or replace function technology_ticket_measures(p_args jsonb) returns table (key text, who text, num numeric, base numeric, was numeric, target numeric, label text, next text, link text)
language sql stable security definer set search_path = public as $$
  with w as (select * from _measure_window(p_args)), see as (select app_staff('technology') as ok, _measure_dept('technology') as name),
       done as (select t.* from w, it_tickets t where t.resolved_at >= w.t1 and t.resolved_at < w.t2),
       kept as (select t.assigned_to, not exists (select 1 from it_tickets n where n.id <> t.id and n.created_at > t.resolved_at and n.created_at < t.resolved_at + interval '14 days'
                                                     and (n.device = t.device or (n.location = t.location and n.room = t.room and n.category = t.category))) as ok
                  from w, it_tickets t where (t.device is not null or t.room is not null) and t.resolved_at >= w.t1 - interval '14 days' and t.resolved_at < w.t2 - interval '14 days'),
       op as (select * from it_tickets where status not in ('Resolved', 'Closed')),
       mine as (select op.* from op, w where op.assigned_to = w.me order by op.due_at nulls last limit 1),
       first as (select * from op where due_at < now() order by due_at limit 1),
       l as (select '#/technology/tickets'::text as url)
  select m.key, see.name, m.num, m.base, null::numeric, null::numeric, null::text, m.next, l.url from see, l, lateral (
      select 'on_time' as key, count(*) filter (where resolved_at <= due_at)::numeric as num, count(due_at)::numeric as base, (select 'Look at ' || id || ' first: ' || title || '.' from first) as next from done
      union all select 'stayed_fixed', count(*) filter (where ok), count(*), null from kept
      union all select 'days', sum(extract(epoch from resolved_at - created_at) / 86400), count(*), null from done
      union all select 'past', count(*) filter (where due_at < now()), null, (select 'Look at ' || id || ' first: ' || title || '.' from first) from op
      union all select 'unassigned', count(*) filter (where assigned_to is null), null,
                       (select 'Send ' || id || ' to someone first: ' || title || '.' from op where assigned_to is null order by array_position(array['Critical', 'High', 'Medium', 'Low'], priority), created_at limit 1) from op
      union all select 'open', count(*), null, null from op) m where see.ok
  union all
  select m.key, null, m.num, m.base, null, null, null, m.next, '#/technology/my-work' from w, lateral (
      select 'my_on_time' as key, count(*) filter (where resolved_at <= due_at)::numeric as num, count(due_at)::numeric as base, (select 'Next up: ' || id || ', ' || title || '.' from mine) as next from done where assigned_to = w.me
      union all select 'my_stayed_fixed', count(*) filter (where ok), count(*), null from kept where assigned_to = w.me
      union all select 'my_past', count(*) filter (where due_at < now()), null, (select 'Start with ' || id || ': ' || title || '.' from mine where due_at < now()) from op where assigned_to = w.me
      union all select 'my_done', count(*), null, null from done where assigned_to = w.me) m
   where exists (select 1 from it_tickets t where t.assigned_to = w.me)
  union all select 'my_logged', null, (select count(*) from it_tickets t, _measure_window(p_args) w where t.created_by = w.me and t.created_at >= w.t1 and t.created_at < w.t2), null, null, null, null, null, '#/technology/tickets'
   where app_staff('technology') and exists (select 1 from it_tickets t where t.created_by = current_person_id() and t.requester_person is distinct from current_person_id())
$$;
revoke all on function technology_ticket_measures(jsonb) from public, anon, authenticated;
select _register_provider('measure', 'technology.tickets', 'technology', 'technology_ticket_measures(jsonb)', 'Technology tickets');

create or replace function technology_network_measures(p_args jsonb) returns table (key text, who text, num numeric, base numeric, was numeric, target numeric, label text, next text, link text)
language sql stable security definer set search_path = public as $$
  select 'up', _measure_dept('technology'), count(*) filter (where status in ('Up', 'Degraded')), count(*), null::numeric, null::numeric, null::text,
         case when count(*) filter (where status in ('Down', 'Unreachable')) > 0 then count(*) filter (where status in ('Down', 'Unreachable')) || ' are down or cannot be reached.' end, '#/technology/network'
    from net_nodes where monitored and app_staff('technology') having count(*) > 0
  union all
  select 'alerts', _measure_dept('technology'), count(*), null, null, null, null, (array_agg('Start here: ' || e.message order by e.started_at))[1], '#/technology/network'
    from net_events e where app_staff('technology') and e.ended_at is null and e.acknowledged_at is null and e.root is null and e.severity in ('Critical', 'Major', 'High')
  having app_staff('technology') and exists (select 1 from net_nodes)
$$;
revoke all on function technology_network_measures(jsonb) from public, anon, authenticated;
select _register_provider('measure', 'technology.network', 'technology', 'technology_network_measures(jsonb)', 'Network');

create or replace function technology_security_measures(p_args jsonb) returns table (key text, who text, num numeric, base numeric, was numeric, target numeric, label text, next text, link text)
language sql stable security definer set search_path = public as $$
  select 'evidence', _measure_dept('technology'), count(*) filter (where ok), count(*), null::numeric, null::numeric, null::text,
         (array_agg('Next: ' || title || '.' order by title) filter (where not ok))[1], '#/technology/cybersecurity'
    from (select r.title, exists (select 1 from cyber_evidence e where e.requirement = r.id and (e.expires_on is null or e.expires_on >= current_date)) as ok from cyber_requirements r where r.applies) x
   where app_staff('technology') having count(*) > 0
$$;
revoke all on function technology_security_measures(jsonb) from public, anon, authenticated;
select _register_provider('measure', 'technology.security', 'technology', 'technology_security_measures(jsonb)', 'Cybersecurity');

create or replace function technology_buying_measures(p_args jsonb) returns table (key text, who text, num numeric, base numeric, was numeric, target numeric, label text, next text, link text)
language sql stable security definer set search_path = public as $$
  select 'orders', _measure_dept('technology'), count(p.id), null::numeric, null::numeric, null::numeric, null::text,
         case when count(p.id) > 0 then 'Ask the vendor about ' || (array_agg(p.id order by p.issued_at))[1] || ' first.' end, '#/technology/purchasing'
    from (select 1) one left join purchase_orders p on p.department = dept_for('technology') and p.status = 'Issued' and p.issued_at < now() - interval '14 days'
   having app_staff('technology')
$$;
revoke all on function technology_buying_measures(jsonb) from public, anon, authenticated;
select _register_provider('measure', 'technology.buying', 'technology', 'technology_buying_measures(jsonb)', 'Technology purchasing');

-- ------------------------------------------------------------------------------------------------ Facility Rental
create or replace function rentals_measures(p_args jsonb) returns table (key text, who text, num numeric, base numeric, was numeric, target numeric, label text, next text, link text)
language sql stable security definer set search_path = public as $$
  with w as (select * from _measure_window(p_args)), see as (select app_staff('facility_rentals') as ok, _measure_dept('rentals') as name),
       dec as (select r.* from w, reservations r where r.decided_at >= w.t1 and r.decided_at < w.t2 and r.status in ('Approved', 'Denied', 'Completed')),
       first as (select * from reservations where status = 'Requested' order by lower(during) limit 1),
       soon as (select b.* from reservation_balances b join reservations r on r.id = b.reservation where r.status = 'Approved' and lower(r.during) between now() and now() + interval '30 days')
  select 'answer_days', see.name, sum(extract(epoch from d.decided_at - d.created_at) / 86400)::numeric, count(d.id)::numeric, null::numeric, null::numeric, null::text, null::text, '#/facility_rentals/requests'
    from see left join dec d on true where see.ok group by see.name
  union all select 'waiting', see.name, (select count(*) from reservations where status = 'Requested'), null, null, null, null,
         (select 'Answer ' || id || ' first: ' || event_name || ' is on ' || to_char(lower(during) at time zone _tz(), 'FMMonth FMDD') || '.' from first), '#/facility_rentals/requests' from see where see.ok
  union all select 'paid', see.name, count(*) filter (where s.balance <= 0), count(*), null, null, null,
         case when count(*) filter (where s.balance > 0) > 0 then 'Remind the ' || case when count(*) filter (where s.balance > 0) = 1 then 'one renter' else count(*) filter (where s.balance > 0) || ' renters' end || ' who still owe.' end, '#/facility_rentals/payments'
    from see join soon s on true where see.ok group by see.name
  union all select 'income', see.name, coalesce((select sum(p.amount) from w, rental_payments p where p.received_at >= w.t1 and p.received_at < w.t2), 0), null, null, null, null, null, '#/facility_rentals/payments' from see where see.ok
  union all select 'my_answers', null, count(d.id), null, null, null, null, null, '#/facility_rentals/requests' from w left join dec d on d.decided_by = w.me
   where exists (select 1 from reservations r where r.decided_by = w.me) group by w.me
$$;
revoke all on function rentals_measures(jsonb) from public, anon, authenticated;
select _register_provider('measure', 'rentals.bookings', 'rentals', 'rentals_measures(jsonb)', 'Facility rentals');

-- ------------------------------------------------------------------------------------------------ Project Management
create or replace function capital_measures(p_args jsonb) returns table (key text, who text, num numeric, base numeric, was numeric, target numeric, label text, next text, link text)
language sql stable security definer set search_path = public as $$
  with w as (select * from _measure_window(p_args)), y as (select (_answer_year() ->> 'starts_on')::date as d1),
       see as (select app_staff('projects') as ok, _measure_dept('capital') as name),
       proj as (select p.id, p.name, p.manager, s.budget, s.used from capital_projects p
                  join lateral (select sum(c.budget) as budget, sum(greatest(c.committed, c.spent)) as used from project_cost_summary c where c.project = p.id) s on s.budget is not null
                 where p.phase <> 'Complete'),
       late as (select r.id, r.subject as what, r.project, r.due_on, r.ball_in_court from rfis r where r.status = 'Open' and r.due_on < current_date
                union all select s.id, s.title, s.project, s.due_on, s.ball_in_court from submittals s where s.status = 'Submitted' and s.due_on < current_date)
  select 'budget', see.name, count(*) filter (where proj.used <= proj.budget), count(*), null::numeric, null::numeric, null::text,
         (array_agg(proj.name || ' is over: look at its budget first.' order by proj.used - proj.budget desc) filter (where proj.used > proj.budget))[1], '#/projects/projects' from see, proj where see.ok group by see.name
  union all select 'changes', see.name, sum(c.approved_changes), sum(c.original_amount), null, null, null, null, '#/projects/change-orders'
    from see, construction_contract_status c where see.ok and c.kind = 'Construction' and c.status <> 'Closed' group by see.name
  union all select 'rfis', see.name, count(*) filter (where (r.answered_at at time zone _tz())::date <= r.due_on), count(*), null, null, null, null, '#/projects/rfis-and-submittals'
    from see, y, rfis r where see.ok and r.answered_at is not null and r.due_on is not null and (r.answered_at at time zone _tz())::date >= y.d1 group by see.name
  union all select 'late_items', see.name, (select count(*) from late), null, null, null, null,
         (select 'Ask the ' || lower(ball_in_court) || ' about "' || what || '": it was due ' || to_char(due_on, 'FMMonth FMDD') || '.' from late order by due_on limit 1), '#/projects/rfis-and-submittals' from see where see.ok
  union all select 'pay_days', see.name, sum(extract(epoch from a.approved_at - a.submitted_at) / 86400), count(*), null, null, null, null, '#/projects/pay-applications'
    from see, y, pay_apps a where see.ok and a.approved_at is not null and a.submitted_at is not null and (a.approved_at at time zone _tz())::date >= y.d1 group by see.name
  union all select 'my_late', null, (select count(*) from late join proj on proj.id = late.project where proj.manager = w.me), null, null, null, null,
         (select 'Ask the ' || lower(ball_in_court) || ' about "' || what || '".' from late join proj on proj.id = late.project where proj.manager = w.me order by due_on limit 1), '#/projects/rfis-and-submittals'
    from w where exists (select 1 from proj where proj.manager = w.me)
  union all select 'my_budget', null, count(*) filter (where proj.used <= proj.budget), count(*), null, null, null,
         (array_agg(proj.name || ' is over: look at its budget first.' order by proj.used - proj.budget desc) filter (where proj.used > proj.budget))[1], '#/projects/projects' from w join proj on proj.manager = w.me group by w.me
$$;
revoke all on function capital_measures(jsonb) from public, anon, authenticated;
select _register_provider('measure', 'capital.projects', 'capital', 'capital_measures(jsonb)', 'Construction projects');

-- ------------------------------------------------------------------------------------------------ Energy Management
create or replace function energy_measures(p_args jsonb) returns table (key text, who text, num numeric, base numeric, was numeric, target numeric, label text, next text, link text)
language sql stable security definer set search_path = public as $$
  with w as (select * from _measure_window(p_args)), see as (select app_staff('energy') as ok, _measure_dept('energy') as name),
       fy as (select make_date(extract(year from current_date)::int - case when extract(month from current_date) < coalesce(setting_num('energy_fiscal_start_month'), 9) then 1 else 0 end,
                               coalesce(setting_num('energy_fiscal_start_month'), 9)::int, 1) as d1),
       el as (select b.account, b.usage, b.period_end from utility_bills b join utility_accounts a on a.id = b.account where a.commodity = 'electricity'),
       top as (select max(period_end) as d from el),
       -- the same accounts in both spans, so a new building never looks like waste
       now3 as (select e.* from el e, top where e.period_end > top.d - 92 and exists (select 1 from el o where o.account = e.account and o.period_end between e.period_end - 380 and e.period_end - 350)),
       then3 as (select o.* from now3 n join lateral (select * from el o where o.account = n.account and o.period_end between n.period_end - 380 and n.period_end - 350 order by abs(n.period_end - o.period_end - 365) limit 1) o on true),
       bud as (select b.month, sum(b.amount) as amount from energy_budgets b, fy where b.month >= fy.d1 and b.month < date_trunc('month', current_date) group by b.month),
       cost as (select date_trunc('month', b.period_end)::date as month, sum(b.amount) as amount from utility_bills b, fy where b.period_end >= fy.d1 group by 1),
       x as (select * from energy_exceptions where status not in ('Resolved', 'Dismissed'))
  select 'use', see.name, (select sum(usage) from now3), (select sum(usage) from then3), null::numeric, null::numeric, null::text, null::text, '#/energy/command-center' from see where see.ok
  union all select 'budget', see.name, sum(cost.amount), sum(bud.amount), null, null, null, null, '#/energy/budget-and-forecast' from see, bud join cost on cost.month = bud.month where see.ok group by see.name
  union all select 'open', see.name, (select count(*) from x), null, null, null, null,
         (select 'Start with "' || title || '".' from x order by array_position(array['Critical', 'High', 'Medium', 'Low'], severity), est_monthly_cost desc nulls last limit 1), '#/energy/command-center' from see where see.ok
  union all select 'cost', see.name, coalesce((select sum(est_monthly_cost) from x), 0), null, null, null, null,
         (select 'The costliest is "' || title || '".' from x where est_monthly_cost > 0 order by est_monthly_cost desc limit 1), '#/energy/command-center' from see where see.ok
  union all select 'flagged', see.name, (select count(*) from utility_bills where status = 'Flagged'), null, null, null, null, null, '#/energy/bills' from see where see.ok
  union all select 'my_closed', null, (select count(*) from energy_exceptions e where e.closed_by = w.me and e.closed_at >= w.t1 and e.closed_at < w.t2), null, null, null, null, null, '#/energy/command-center'
    from w, see where see.ok and _measure_tier() <> 'chief'
$$;
revoke all on function energy_measures(jsonb) from public, anon, authenticated;
select _register_provider('measure', 'energy.sites', 'energy', 'energy_measures(jsonb)', 'Energy');

-- ------------------------------------------------------------------------------------------------ Transportation
create or replace function transportation_measures(p_args jsonb) returns table (key text, who text, num numeric, base numeric, was numeric, target numeric, label text, next text, link text)
language sql stable security definer set search_path = public as $$
  with w as (select * from _measure_window(p_args)), today as (select _tr_today() as d), see as (select app_staff('transportation') as ok, _measure_dept('transportation') as name),
       rt as (select r.id, r.name, (v.id is not null and v.status = 'In service') as bus,
                     (exists (select 1 from tr_drivers x where x.id = r.driver and x.status = 'Active') or exists (select 1 from tr_coverage c, today where c.route = r.id and c.day = today.d and c.driver is not null)) as driver
                from tr_routes r left join tr_vehicles v on v.id = r.vehicle where r.active),
       days as (select sd.day from w, school_days sd where sd.campus is null and sd.kind = 'instruction' and sd.day between w.d1 and least(w.d2, current_date) and sd.day < current_date
                 and sd.day >= (select min(i.day) from tr_inspections i)),
       pre as (select distinct i.day, i.route from w, tr_inspections i where i.kind = 'Pre-trip' and i.day between w.d1 and w.d2),
       need as (select jsonb_array_elements_text(coalesce((select value from settings where key = 'transportation_driver_credentials'), '[]')) as id),
       drv as (select d.id, p.full_name, not exists (select 1 from need where not exists (select 1 from employee_credentials c where c.person = d.person and c.credential_type = need.id and (c.expires is null or c.expires >= current_date))) as ok
                 from tr_drivers d join people p on p.id = d.person where d.status = 'Active'),
       seen as (select distinct s.day, rs.run from w, tr_stop_visits s join tr_run_stops rs on rs.id = s.run_stop where s.day between w.d1 and w.d2),
       me as (select d.id from w, tr_drivers d where d.person = w.me),
       mine as (select i.* from w, tr_inspections i, me where i.driver = me.id and i.day between w.d1 and w.d2)
  select 'covered', see.name, count(*) filter (where rt.bus and rt.driver), count(*), null::numeric, null::numeric, null::text,
         (array_agg(rt.name || ' needs a ' || case when not rt.driver then 'driver' else 'bus' end || ' today.' order by rt.name) filter (where not (rt.bus and rt.driver)))[1], '#/transportation/overview' from see, rt where see.ok group by see.name
  union all select 'pretrips', see.name, (select count(*) from days join pre on pre.day = days.day join rt on rt.id = pre.route), (select count(*) from days, rt), null, null, null, null, '#/transportation/fleet' from see where see.ok
  union all select 'qualified', see.name, count(*) filter (where drv.ok), count(*), null, null, null,
         case when count(*) filter (where not drv.ok) > 0 then case when count(*) filter (where not drv.ok) = 1 then '1 driver has a credential' else count(*) filter (where not drv.ok) || ' drivers have a credential' end || ' to renew.' end, '#/transportation/drivers' from see, drv where see.ok group by see.name
  union all select 'on_time', see.name, count(*) filter (where not exists (select 1 from tr_late_runs l where l.run = seen.run and l.day = seen.day)), count(seen.run), null, null, null, null, '#/transportation/map' from see left join seen on true where see.ok group by see.name
  union all select 'riders', see.name, (select count(*) from tr_eligibility e where e.current and e.state = 'Pause and confirm'), null, null, null, null, null, '#/transportation/riders' from see where see.ok
  union all select 'my_pretrips', null, (select count(distinct day) from mine where kind = 'Pre-trip' and day in (select day from days)),
         (select count(*) from days where day >= (select min(i.day) from tr_inspections i, me where i.driver = me.id)), null, null, null, null, '#/transportation/my-bus' from me
  union all select 'my_posttrips', null, (select count(distinct a.day) from mine a where a.kind = 'Pre-trip' and a.day < current_date and exists (select 1 from mine b where b.kind = 'Post-trip' and b.day = a.day)),
         (select count(distinct day) from mine where kind = 'Pre-trip' and day < current_date), null, null, null, null, '#/transportation/my-bus' from me
  union all select 'my_found', null, (select count(*) from mine join tr_inspection_answers a on a.inspection = mine.id where a.ok is false), null, null, null, null, null, '#/transportation/my-bus' from me
$$;
revoke all on function transportation_measures(jsonb) from public, anon, authenticated;
select _register_provider('measure', 'transportation.buses', 'transportation', 'transportation_measures(jsonb)', 'Transportation');

-- ------------------------------------------------------------------------------------------------ Safety and Security
-- The office and the chief over it see every campus together. A campus's leaders see their own campus.
create or replace function safety_measures(p_args jsonb) returns table (key text, who text, num numeric, base numeric, was numeric, target numeric, label text, next text, link text)
language sql stable security definer set search_path = public as $$
  with w as (select * from _measure_window(p_args)),
       used as (select p.campus from ss_campus_profile p where p.in_use),
       see as (select case when app_staff('safety') then _measure_dept('safety') else _measure_place(_measure_my_campuses()) end as name,
                      case when app_staff('safety') then array(select campus from used) else array(select campus from used where campus = any (_measure_my_campuses())) end as ids
                where app_staff('safety') or (_measure_tier() = 'lead' and exists (select 1 from used where campus = any (_measure_my_campuses())))),
       -- full weeks that had school in them
       wk as (select distinct _ss_week(sd.day) as week from w, school_days sd where sd.campus is null and sd.kind = 'instruction' and sd.day between w.d1 and w.d2 and _ss_week(sd.day) >= w.d1 - 6 and _ss_week(sd.day) + 6 < least(w.d2 + 1, _ss_today())),
       ins as (select distinct i.campus, i.week_start from ss_inspections i where i.kind = 'Weekly exterior doors' and i.during_school_hours),
       def as (select * from ss_deficiencies where status in ('Reported', 'Repair opened', 'Fixed, awaiting re-check')),
       dr as (select c.* from ss_calendar_items c, see where c.campus = any (see.ids) and c.requirement like 'drill.%' and c.requirement <> 'drill.accommodations'
                and c.due_on >= current_date and c.due_on - current_date < 215
                -- a drill owed once a year counts in the spring, when it comes due
                and (extract(month from c.due_on) >= 8) = (extract(month from current_date) >= 8))
  select 'doors', see.name, (select count(*) from wk, unnest(see.ids) c(id) where exists (select 1 from ins where ins.campus = c.id and ins.week_start = wk.week)), (select count(*) from wk) * cardinality(see.ids), null::numeric, null::numeric, null::text,
         (select 'This week''s inspection is still due at ' || n.name || '.' from unnest(see.ids) c(id) join records n on n.id = c.id
           where calendar_day_kind(_ss_today(), null) = 'instruction' and not exists (select 1 from ins where ins.campus = c.id and ins.week_start = _ss_week(_ss_today())) order by n.name limit 1), '#/safety/doors' from see
  union all select 'repairs', see.name, (select count(*) from def where def.campus = any (see.ids)), null, null, null, null,
         (select case when d.status = 'Fixed, awaiting re-check' then 'Check again: ' else 'Oldest: ' end || lower(d.problem) || ' at ' || n.name || '.' from def d join records n on n.id = d.campus where d.campus = any (see.ids)
           order by (d.status = 'Fixed, awaiting re-check') desc, d.reported_at limit 1), '#/safety/doors' from see
  union all select 'drills', see.name, (select count(*) from dr where status = 'Done'), (select count(*) from dr), null, null, null,
         (select 'Next: ' || lower(dr.title) || ' at ' || n.name || ' by ' || to_char(dr.due_on, 'FMMonth FMDD') || '.' from dr join records n on n.id = dr.campus where dr.status = 'Open' order by dr.due_on, n.name, dr.title limit 1), '#/safety/drills' from see
  union all select 'findings', see.name, (select count(*) from ss_findings f where f.status = 'Open' and f.due_on < _ss_today() and (f.campus is null or f.campus = any (see.ids))), null, null, null, null, null, '#/safety/audits-and-findings' from see where app_staff('safety')
  union all select 'my_inspections', null, (select count(*) from ss_inspections i where i.inspector = w.me and i.day between w.d1 and w.d2), null, null, null, null, null, '#/safety/doors'
    from w where exists (select 1 from ss_inspections i where i.inspector = w.me)
  union all select 'my_rechecks', null, (select count(*) from ss_deficiencies d where d.rechecked_by = w.me and d.rechecked_at >= w.t1 and d.rechecked_at < w.t2), null, null, null, null,
         (select 'One is ready to check again: ' || lower(d.problem) || ' at ' || n.name || '.' from def d join records n on n.id = d.campus where d.status = 'Fixed, awaiting re-check' and d.fixed_by is distinct from w.me order by d.fixed_at limit 1), '#/safety/doors'
    from w where app_staff('safety') and exists (select 1 from ss_deficiencies d where d.rechecked_by = w.me)
$$;
revoke all on function safety_measures(jsonb) from public, anon, authenticated;
select _register_provider('measure', 'safety.campuses', 'safety', 'safety_measures(jsonb)', 'Safety');

select _hand_functions_to_app();
