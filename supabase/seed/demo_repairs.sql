-- Demo district: upkeep with its steps, loaners on repair tickets, and a rule for who gets a ticket (0820 to 0827).
-- Synthetic only; never run in a real district. Run after demo_it.sql, demo_procedures.sql and demo_work_orders.sql.
--   RTU-3 has a second schedule, a yearly check, and its quarterly filter change is on today's list with the steps to tick.
--   Two loaners are out on open tickets; one is two days past due. Network tickets go to the network technician.
-- It only adds rows, and each only once.
do $seed$
declare
  t uuid := 'a0000000-0000-0000-0000-000000000001'; rtu uuid; loc uuid; p uuid; sched uuid; w text; fld uuid := 'd0000000-0000-0000-0000-000000000016'; net uuid; tech uuid; today date;
begin
  if not exists (select 1 from organizations where id = t and kind = 'demo') then return; end if;
  perform set_config('k12.org', t::text, true);
  today := _access_today();
  select person into net from demo_personas where key = 'it_network'; select person into tech from demo_personas where key = 'wo_tech';

  -- Upkeep
  select id into rtu from records where org_id = t and kind = 'asset' and key = 'RTU-3';
  if rtu is not null and not exists (select 1 from asset_schedules where org_id = t and asset = rtu and not main) then
    select r.id into loc from records a join records r on r.kind = 'location' and r.key = a.data ->> 'location' and r.org_id = t where a.id = rtu;
    insert into asset_schedules (org_id, asset, name, every_days, next_on, steps, main, active)
      values (t, rtu, 'Yearly check', 365, today + 120, array['Turn the unit off and lock it out.', 'Clean both coils.', 'Check the belts and bearings.', 'Test the smoke detector in the duct.', 'Record the refrigerant pressures.'], false, true);
    update asset_schedules s set steps = array['Turn the unit off and lock it out.', 'Change all eight filters, 20 by 25 by 2.', 'Wipe the drain pan and check that it drains.', 'Turn it on and listen for two minutes.'] where s.asset = rtu and s.main and s.procedure is null and s.steps = '{}' returning s.id into sched;
    insert into work_orders (org_id, title, category, priority, status, location, asset, kind, assigned_to, requested_by, channel, scheduled_for, due_at, schedule)
      values (t, 'Upkeep: RTU-3 rooftop unit, 15 ton', 'HVAC', 'Medium', 'Dispatched', loc, rtu, 'Preventive', tech, 'Preventive maintenance', 'Preventive', (today + time '09:00') at time zone _tz(), (today + 5 + time '16:00') at time zone _tz(), sched) returning id into w;
    perform _wo_put_steps(w, 'Change the filters', null, array['Wear gloves and eye protection.', 'Two people on the roof.'], (select steps from asset_schedules where id = sched));
  end if;

  -- Loaners
  if not exists (select 1 from it_loaners where org_id = t) then
    insert into it_loaners (org_id, ticket, device, person, holder, out_on, out_by, due_on)
    select t, k.id, d.id, k.requester_person, k.requester, today - x.since, fld, today + x.due
      from (values ('CB-RBE-0412', 'CB-RBE-0512', 2, 5), ('LT-FHS-T214', 'CB-FHS-2201', 9, -2)) x(broken, lent, since, due)
      join records b on b.org_id = t and b.kind = 'device' and b.key = x.broken join records d on d.org_id = t and d.kind = 'device' and d.key = x.lent
      join lateral (select * from it_tickets k where k.org_id = t and k.device = b.id and k.status not in ('Resolved', 'Closed') order by k.created_at limit 1) k on true
     where not exists (select 1 from checkouts c where c.device = d.id and c.closed_on is null);
  end if;

  -- One rule; every other ticket waits for a person
  insert into it_ticket_rules (org_id, category, person, made_by) values (t, 'Network', net, 'd0000000-0000-0000-0000-000000000014') on conflict do nothing;
end $seed$;
