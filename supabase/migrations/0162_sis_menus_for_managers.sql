-- 0162 Whoever manages an SIS area can open its screen (found on the demo after 0152 to 0161).
--
-- The Attendance, Report cards and Discipline menu items ask for the everyday permission (take roll, post grades,
-- file a referral). The roles that MANAGE those areas without doing the everyday work, above all the Director of
-- Student Services, did not hold it, so the person with the most authority saw fewer screens than a principal.
-- Each managing role now holds the matching everyday permission too. It opens the screen and nothing else:
-- taking roll still needs to be the class's teacher or the attendance office, posting grades still needs to be the
-- class's teacher, and a referral is still decided by someone else.
insert into sis_role_defaults (base, capability)
  select d.base, v.menu from sis_role_defaults d
    join (values ('sis.attendance.manage', 'sis.attendance.take'), ('sis.grades.manage', 'sis.grades.post'), ('sis.discipline.manage', 'sis.discipline.report'),
                 ('sis.programs.manage', 'sis.programs.refer')) v(manage, menu) on v.manage = d.capability
on conflict do nothing;
select _sis_setup(id) from organizations;
select set_config('k12.org', '', false);
-- A named person given the programs permission (a case manager) can open the screen as well.
insert into person_capabilities (person_id, capability, effect, reason, org_id)
  select p.person_id, 'sis.programs.refer', 'grant', 'Opens the Special programs screen (0162)', p.org_id from person_capabilities p
   where p.capability = 'sis.programs.manage' and p.effect = 'grant'
     and not exists (select 1 from person_capabilities x where x.person_id = p.person_id and x.capability = 'sis.programs.refer' and x.org_id = p.org_id);
select _hand_functions_to_app();
