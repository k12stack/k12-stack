-- 0331: Core, Stacks lists what each stack does when another one publishes an event. Three of those lines described work
-- that nothing does: no handler removes a leaver's access or creates a new hire's accounts, and nothing publishes
-- procurement.contract.limit_reached. They now say so. The website's About page made the first and third claims too.
-- Wording only: no handler, event or permission changes.
update subscriptions set purpose = 'Not built yet: accounts stay on until someone turns them off'
 where stack = 'technology' and pattern = 'people.employee.terminated' and handler is null;
update subscriptions set purpose = 'Not built yet: accounts are set up separately'
 where stack = 'technology' and pattern = 'people.employee.hired' and handler is null;
update subscriptions set purpose = 'Not built yet. A purchase request at or above the Board threshold is proposed as a Board item instead'
 where stack = 'governance' and pattern = 'procurement.contract.limit_reached' and handler is null;

select _hand_functions_to_app();
