-- Applied to the dev project on 2026-11-28 as migration 20261128184424_it_stack_capabilities_app_read.

create policy capabilities_app on capabilities for select to k12_app using (true);
