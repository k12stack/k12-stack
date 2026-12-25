-- Any set of stacks works alone (work order 2026-12-01, task 6).
-- For each live stack, a new district signs up with only that stack turned on. Its Director hat calls every read
-- function the stack's screens call on open. Then the district turns on every live stack and calls them again.
-- Nothing may raise an error: a stack reads another stack's data only through events or Core records, and shows an
-- empty section when that stack is off. The function lists are the no-argument reads in each stack's page files
-- (stacks/manifest.js › pages); add to them when a screen gains one.
create temp table iso_calls (app text, fn text);
insert into iso_calls values
  ('business_office', 'period_status'),
  ('work_orders', 'work_orders_list'), ('work_orders', 'stock_app'), ('work_orders', 'building_registers'), ('work_orders', 'my_work_orders'), ('campus', 'my_requests'), ('campus', 'my_request_tracker'),
  ('hr', 'my_hr'), ('hr', 'my_leave'), ('hr', 'my_relations'), ('hr', 'my_time'),
  ('campus', 'campus_fill_board'), ('campus', 'campus_staff_list'), ('campus', 'integrations_state'), ('campus', 'my_day'), ('campus', 'my_sub_home'),
  ('learning', 'lms_connections_state'), ('learning', 'my_classes'), ('learning', 'my_connections'), ('learning', 'my_grading_alerts'), ('learning', 'my_progress_notices'),
  ('student_records', 'family_registration_status'), ('student_records', 'student_roster'), ('student_records', 'sis_protection_overview'), ('student_records', 'enrollment_overview'), ('student_records', 'attendance_overview'), ('student_records', 'schedule_overview'), ('student_records', 'grades_overview'), ('student_records', 'discipline_overview'), ('student_records', 'programs_overview'), ('student_records', 'my_accommodations'),
  ('communications', 'comm_overview'),
  ('governance', 'governance_command_center'), ('governance', 'governance_agendas'), ('governance', 'governance_calendar'), ('governance', 'governance_meeting_record'), ('governance', 'governance_directives'), ('governance', 'governance_policies'), ('governance', 'governance_policy'),
  ('public_information', 'pir_overview'), ('public_information', 'pir_request_list'), ('public_information', 'pir_legal'), ('public_information', 'pir_department_work'), ('public_information', 'pir_discovery_overview'), ('public_information', 'pir_connectors_state'), ('public_information', 'pir_review_overview'),
  ('elevate', 'elevate_overview'), ('elevate', 'elevate_my'), ('elevate', 'elevate_command_center'), ('elevate', 'elevate_observations'), ('elevate', 'elevate_instruction'), ('elevate', 'elevate_frameworks'), ('elevate', 'elevate_office'), ('elevate', 'elevate_rules'), ('elevate', 'elevate_plan'), ('elevate', 'elevate_resources'), ('elevate', 'elevate_coaches'),
  ('elevate', 'elevate_curriculum'), ('elevate', 'elevate_calendar'), ('elevate', 'elevate_growth'), ('elevate', 'elevate_calibration'), ('elevate', 'elevate_trends'), ('elevate', 'elevate_tia'), ('elevate', 'elevate_retention'),
  ('planning_funding', 'pf_overview'), ('planning_funding', 'pf_plan_list'), ('planning_funding', 'pf_funding_overview'), ('planning_funding', 'pf_progress_overview'), ('planning_funding', 'pf_requirements_overview'), ('planning_funding', 'pf_priorities_overview'), ('planning_funding', 'pf_reviews_overview'), ('planning_funding', 'pf_committees_overview'), ('planning_funding', 'fp_overview'), ('planning_funding', 'fp_grant_list'), ('planning_funding', 'fp_my_evidence'), ('planning_funding', 'fp_library_overview'),
  ('transportation', 'tr_overview'), ('transportation', 'tr_riders'), ('transportation', 'tr_routes'), ('transportation', 'tr_map'), ('transportation', 'tr_drivers'), ('transportation', 'tr_fleet'), ('transportation', 'tr_rules_overview'), ('transportation', 'tr_hazards'), ('transportation', 'tr_scenarios'), ('transportation', 'tr_routing'),
  ('safety', 'ss_today'), ('safety', 'ss_calendar'), ('safety', 'ss_campuses'), ('safety', 'ss_counsel'), ('safety', 'ss_deficiencies'), ('safety', 'ss_door_walk'), ('safety', 'ss_exercises'), ('safety', 'ss_grants'), ('safety', 'ss_report_options'), ('safety', 'ss_rules'),
  ('safety', 'ss_teams'), ('safety', 'ss_events'), ('safety', 'ss_incidents'), ('safety', 'ss_notice_templates'), ('safety', 'ss_report_list'), ('safety', 'ss_evidence'), ('safety', 'ss_public_sheet'),
  ('energy', 'energy_command_center'), ('energy', 'energy_accounts_overview'), ('energy', 'energy_bills_overview'), ('energy', 'energy_equipment_overview'), ('energy', 'energy_budget_overview'),
  ('technology', 'cyber_overview'), ('technology', 'cyber_people_options'), ('technology', 'equipment_search'), ('technology', 'net_discovery_state'),
  ('technology', 'net_overview'), ('technology', 'net_search'), ('technology', 'net_ups_list'), ('technology', 'replacement_forecast');
create temp table iso_fail (app text, phase text, what text);
grant all on iso_calls, iso_fail to authenticated;

insert into auth.users (id, email, is_anonymous)
select ('20000000-0000-0000-0000-0000000000' || lpad(n::text, 2, '0'))::uuid, 'owner' || n || '@iso.example', false
  from generate_series(1, 20) n;

set role authenticated;
do $$
declare s record; f record; i int := 0; made jsonb; dir uuid; live text[];
begin
  select array_agg(app_id order by sort) into live from stack_catalog where status = 'live';
  for s in select app_id from stack_catalog where status = 'live' order by sort loop
    i := i + 1;
    perform set_config('request.jwt.claims', json_build_object('sub', ('20000000-0000-0000-0000-0000000000' || lpad(i::text, 2, '0')),
      'is_anonymous', false, 'app_metadata', json_build_object('provider', 'google'), 'email', 'owner' || i || '@iso.example')::text, true);
    made := create_organization('Isolation ' || s.app_id || ' ISD', array[s.app_id], true);
    if not coalesce((made ->> 'allowed')::boolean, false) then
      insert into iso_fail values (s.app_id, 'sign up', coalesce(made ->> 'reason', made::text)); continue;
    end if;
    perform name_cfo('Fay Chief', 'cfo' || i || '@iso.example');   -- Business and Finance turns on after that (0549)
    if (whoami() -> 'apps') <> jsonb_build_array(s.app_id) then
      insert into iso_fail values (s.app_id, 'sign up', 'turned on ' || (whoami() -> 'apps')::text);
    end if;
    select (h ->> 'person')::uuid into dir from jsonb_array_elements(whoami() -> 'hats') h where h ->> 'label' = 'Director';
    perform switch_hat(dir);
    for f in select fn from iso_calls where app = s.app_id loop
      begin execute format('select %I()', f.fn);
      exception when others then insert into iso_fail values (s.app_id, 'alone', f.fn || ': ' || sqlerrm); end;
    end loop;
    -- Now every live stack is on, from the Architect hat, and the same screens are read again as Director
    perform switch_hat((select (h ->> 'person')::uuid from jsonb_array_elements(whoami() -> 'hats') h where h ->> 'label' <> 'Director' limit 1));
    made := add_stacks(array(select x from unnest(live) x where x <> s.app_id));
    if not coalesce((made ->> 'allowed')::boolean, false) then
      insert into iso_fail values (s.app_id, 'add all', coalesce(made ->> 'reason', made::text));
    end if;
    perform switch_hat(dir);
    for f in select fn from iso_calls where app = s.app_id loop
      begin execute format('select %I()', f.fn);
      exception when others then insert into iso_fail values (s.app_id, 'with all', f.fn || ': ' || sqlerrm); end;
    end loop;
  end loop;
end $$;
reset role;

select t_ok(not exists (select 1 from iso_fail),
  'Every live stack runs alone and with every other stack: ' ||
  coalesce((select string_agg(app || ' (' || phase || ') ' || what, '; ') from iso_fail), 'no failures'));
select t_ok((select count(*) from organizations where name like 'Isolation %') = (select count(*) from stack_catalog where status = 'live'),
  'One test district per live stack');
