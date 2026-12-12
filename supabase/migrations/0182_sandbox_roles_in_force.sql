-- In a demo sandbox, most personas were refused their own stack on three days out of every seven.
--
-- Opening a sandbox copies the demo district and moves every date forward by the whole weeks since the district was
-- seeded, rounded to the nearest week (0020). Four to six days after seeding that is seven days: more than have
-- passed. A role granted on seeding day (role_assignments.starts) then started "next week" in the copy, the authority
-- check found no role in force, and the persona read "Your role does not include ...". A role granted by a seed file
-- loaded later than the first stayed in the future for longer still.
--
-- A start date is not part of the demo's story; it decides who may act today. So the copy now keeps it honest: a role or
-- delegation that has started in the district has started in the copy. One that starts in the future still moves with
-- everything else. Nothing else about the copy changes.
--
-- core/tests/sandbox_full_demo.test.sql now checks that every role in force in the district is in force in the sandbox.

do $$
declare src text; anchor text := $a$      if t.relname = 'people' and a.attname = 'auth_user_id' then expr := 'null::uuid'; end if;$a$;
begin
  src := pg_get_functiondef('_clone_org(uuid, uuid, interval)'::regprocedure);
  if position(anchor in src) = 0 then raise exception '_clone_org changed: anchor not found'; end if;
  src := replace(src, anchor, anchor || $r$
      -- who may act today: a role or delegation that has started in the district has started in the copy (0182)
      if t.relname in ('role_assignments', 'delegations') and a.attname = 'starts' then
        expr := format('case when t.starts <= current_date then least((t.starts + %L::interval)::date, current_date) else (t.starts + %L::interval)::date end', p_shift, p_shift);
      end if;$r$);
  execute src;
end $$;
select _hand_functions_to_app();
