-- Applied to the dev project on 2026-11-29 as migration 20261129003726_email_functions_to_app.

grant usage on schema net to k12_app;
grant execute on all functions in schema net to k12_app;
select _hand_functions_to_app();
