-- The Information Technology Stack is live (work order 2026-12-01, task 2).
--
-- It has been built since 0024-0042 and 0060, and k12stack.org and the demo both show it as live. But nothing in the
-- migrations said so: the demo seed (supabase/seed/demo_it.sql) switched it on. A district built from the migrations
-- alone saw it as coming soon and could not turn it on. CLAUDE.md: building a stack means setting it to live in its
-- migration, and demo data never changes the catalog. The seed line is removed in the same change.
-- core/tests/catalog_manifest.test.sql (generated from stacks/manifest.js) caught it.
update stack_catalog set status = 'live', name = 'Information Technology Stack' where app_id = 'technology';

select _hand_functions_to_app();
