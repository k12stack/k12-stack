-- Demo district: a login for the district's counsel in the Board and Governance Stack (0375), so Limits to confirm, Legal
-- holds and grievances can be opened as counsel. Synthetic only; never run in a real district. Run after demo_students.sql
-- (which names counsel) and demo_attendance_follow_up.sql (whose two waiting limits it opens). It adds one login for a
-- person the demo already has, and can be loaded twice.
insert into demo_personas (key, label, description, person, sort, stack, role_label, is_default)
  select 'board_counsel', 'Board and Governance Stack', 'Open Limits to confirm: read what Student Services entered at its source, and say whether it is in force.', h.person_id, 103, 'governance', 'District Counsel', false
    from legal_role_holders h where h.org_id = 'a0000000-0000-0000-0000-000000000001' and h.role = 'legal_counsel' and h.ended_at is null order by h.assigned_at limit 1
on conflict (key) do nothing;
