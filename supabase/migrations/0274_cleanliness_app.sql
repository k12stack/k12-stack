-- Cleanliness inspections on the phone. The Work Order Stack's Cleanliness screen (0270) is now native in the app: the
-- scorecard, each campus's walks and a new inspection, through the same functions the website uses, which check again
-- who may (Maintenance supervisors and above record; the superintendent reads). This puts it on the phone's Areas list
-- for the people who may read it, and the "Inspect <campus> for cleanliness" to-do opens the inspection on the phone.
-- Thomas, Dec 19: "I never want anything to be available on the web and not the app."
select _register_app_screen('work_orders', 'Cleanliness', 'Maintenance', 'Cleanliness', 'sparkles', '_cleanliness_reads()', 50);

select _hand_functions_to_app();
