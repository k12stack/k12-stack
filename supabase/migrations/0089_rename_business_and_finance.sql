-- 0089: the Finance and Business Office Stack is now the Business and Finance Stack (owner decision, 2026-11-30).
-- A name change only. The app id (business_office), the CFO's ownership, the departments and every table stay as they are.
update stack_catalog set name = 'Business and Finance Stack' where app_id = 'business_office';
update demo_personas set label = 'Business and Finance Stack' where stack = 'business_office' and label = 'Finance and Business Office Stack';
-- The legal module catalog is written only by migrations (0067). Its display name follows; no rule or source changes.
update legal_modules set name = 'Business and Finance' where id = 'business_office';
select _hand_functions_to_app();
