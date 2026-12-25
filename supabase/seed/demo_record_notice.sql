-- The notice before a sample student record names the federal law, in the demo district only (decided Dec 24, 2026).
-- A real district's notice stays "Pause and confirm" until its own counsel gives the wording (0224), so this is sample data
-- and never a migration. It fills a blank and changes nothing a person has written; loading it again changes nothing.
update settings
   set value = to_jsonb('the Family Educational Rights and Privacy Act (FERPA), 20 U.S.C. 1232g, and 34 CFR Part 99'::text),
       basis = 'Sample wording for the demo district. A real district enters its own, once its counsel has confirmed it.'
 where org_id = 'a0000000-0000-0000-0000-000000000001' and key = 'record_notice_law_student' and coalesce(btrim(value #>> '{}'), '') = ''
   and exists (select 1 from organizations o where o.id = settings.org_id and o.kind = 'demo');
