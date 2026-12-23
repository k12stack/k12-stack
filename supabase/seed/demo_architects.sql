-- Demo district: its two System Architects (0354), so the rule has something to show. Demo System Architect has only that
-- account; the Director of Technology is one too and keeps their own record, stepping in from Settings. The Demo
-- Superintendent is the backup. Synthetic only; never run in a real district. Run after demo_it.sql. Safe to run again.
insert into people (id, full_name, title, level, belongs_to, architect, demo, org_id)
select 'd0000000-0000-0000-0000-0000000000a6', p.full_name || ' (System Architect)', 'System Architect', 6, p.id, 'Named', true, p.org_id
  from people p where p.id = 'd0000000-0000-0000-0000-000000000014' and p.org_id = 'a0000000-0000-0000-0000-000000000001'
on conflict do nothing;
