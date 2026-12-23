-- 0455: Where the forecast, cash flow, similar districts and the enrollment outlook show: on the website's menu, on the
-- phone, in bulk loading and as spoken answers (the gap plan of 2026-12-22, merge 2).

insert into app_menu_screens (stack, screen, needs) values
  ('business_office', 'Forecast', array['part:work:accounts_payable', 'part:work:purchasing']::text[]),
  ('business_office', 'Cash flow', array['part:work:accounts_payable', 'part:work:purchasing']::text[]),
  ('business_office', 'Similar districts', array['part:work:accounts_payable', 'part:work:purchasing']::text[]),
  ('student_records', 'Enrollment outlook', array['cap:sis.outlook.manage']::text[]);
select _register_app_screen('business_office', 'Forecast', 'Business and Finance', 'Forecast', 'chart.line.uptrend.xyaxis', '_app_menu_may(text,text)', 25);
select _register_app_screen('business_office', 'Cash flow', 'Business and Finance', 'Cash flow', 'calendar.badge.clock', '_app_menu_may(text,text)', 26);
select _register_app_screen('business_office', 'Similar districts', 'Business and Finance', 'Similar districts', 'building.columns', '_app_menu_may(text,text)', 27);
select _register_app_screen('student_records', 'Enrollment outlook', 'Student Records', 'Enrollment outlook', 'person.3.sequence', '_app_menu_may(text,text)', 36);

-- ---------------------------------------------------------------- spoken answers: three questions, for the people who see the screens
create function _fc_answer_may() returns boolean language sql stable security definer set search_path = public as $$
  select _answer_staff() and (_app_menu_may('business_office', 'Forecast') or reads_all()) $$;
create function finance_forecast_answer(p_args jsonb) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare op text := p_args ->> 'op'; can boolean := _fc_answer_may(); p fc_plans; gap int; last_ record; s text;
begin
  if op = 'describe' then return jsonb_build_object('title', 'When the budget stops balancing', 'app', 'business_office', 'can', can, 'private', true,
    'say', jsonb_build_array('forecast', 'budget forecast', 'when do we run out of money', 'when does a gap appear', 'budget gap', 'deficit', 'fund balance forecast', 'five year forecast'), 'facts', '[]'::jsonb); end if;
  if not can then return null; end if;
  if op = 'choices' then return '[]'::jsonb; elsif op <> 'answer' then return null; end if;
  select * into p from fc_plans where org_id = current_org() and status <> 'Put away' order by status = 'Shared' desc, shared_at desc nulls last, created_at desc limit 1;
  if p.id is null then return jsonb_build_object('facts', '{}'::jsonb, 'missing', '[]'::jsonb, 'private', true, 'count', 0, 'rows', '[]'::jsonb, 'link', '#/business_office/forecast', 'say', 'There is no forecast yet.', 'quiet', 'There is no forecast yet.'); end if;
  gap := _fc_gap(p.id);
  select * into last_ from _fc_years(p.id) order by fiscal_year desc limit 1;
  s := case when gap is null then format('In the forecast %s, every year through fiscal year %s takes in what it spends.', p.name, p.base_year + p.years) else format('In the forecast %s, fiscal year %s is the first that spends more than it takes in.', p.name, gap) end;
  return jsonb_build_object('facts', '{}'::jsonb, 'missing', '[]'::jsonb, 'private', true, 'count', 1, 'link', '#/business_office/forecast?ref=' || p.id,
    'say', s || case when last_.balance is not null then format(' The fund balance ends at %s.', _sc_money(last_.balance)) else '' end || case when p.status = 'Draft' then ' It is a draft.' else '' end, 'quiet', s,
    'rows', (select jsonb_agg(jsonb_build_object('label', _fy(y.fiscal_year), 'value', _sc_money(y.net), 'detail', format('%s in, %s out', _sc_money(y.money_in), _sc_money(y.money_out)), 'tone', case when y.net < 0 then 'bad' else 'ok' end) order by y.fiscal_year) from _fc_years(p.id) y where y.fiscal_year > p.base_year));
end $$;
select _register_provider('answer', 'finance.forecast', 'finance', 'finance_forecast_answer(jsonb)', 'When the budget stops balancing');

create function finance_cash_answer(p_args jsonb) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare op text := p_args ->> 'op'; can boolean := _fc_answer_may(); fy int; low record;
begin
  if op = 'describe' then return jsonb_build_object('title', 'The lowest month for cash', 'app', 'business_office', 'can', can, 'private', true,
    'say', jsonb_build_array('cash flow', 'lowest month', 'lowest cash month', 'when is cash lowest', 'cash low point', 'when are we short on cash'), 'facts', '[]'::jsonb); end if;
  if not can then return null; end if;
  if op = 'choices' then return '[]'::jsonb; elsif op <> 'answer' then return null; end if;
  select fiscal_year into fy from cash_years where org_id = current_org() order by fiscal_year = fiscal_year() desc, fiscal_year desc limit 1;
  if fy is null then return jsonb_build_object('facts', '{}'::jsonb, 'missing', '[]'::jsonb, 'private', true, 'count', 0, 'rows', '[]'::jsonb, 'link', '#/business_office/cash-flow', 'say', 'No year is planned by month yet.', 'quiet', 'No year is planned by month yet.'); end if;
  select * into low from _cash_ends(fy) order by ends limit 1;
  return jsonb_build_object('facts', '{}'::jsonb, 'missing', '[]'::jsonb, 'private', true, 'count', 1, 'link', '#/business_office/cash-flow',
    'say', format('Cash is lowest at the end of %s, at %s.', to_char(low.month, 'FMMonth YYYY'), _sc_money(low.ends)), 'quiet', format('Cash is lowest at the end of %s. The amount is on your screen.', to_char(low.month, 'FMMonth YYYY')),
    'rows', (select jsonb_agg(jsonb_build_object('label', to_char(e.month, 'FMMonth'), 'value', _sc_money(e.ends), 'detail', case when e.happened then 'Happened' else 'Expected' end, 'tone', case when e.month = low.month then 'warn' else '' end) order by e.month) from _cash_ends(fy) e));
end $$;
select _register_provider('answer', 'finance.cash_flow', 'finance', 'finance_cash_answer(jsonb)', 'The lowest month for cash');

create function finance_peers_answer(p_args jsonb) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare op text := p_args ->> 'op'; can boolean := _fc_answer_may(); g peer_groups; yr int; b text; a record;
begin
  if op = 'describe' then return jsonb_build_object('title', 'Spending for each student beside similar districts', 'app', 'business_office', 'can', can, 'private', false,
    'say', jsonb_build_array('similar districts', 'spending per student', 'compare us to other districts', 'per student spending', 'peer districts', 'cost per student'), 'facts', '[]'::jsonb); end if;
  if not can then return null; end if;
  if op = 'choices' then return '[]'::jsonb; elsif op <> 'answer' then return null; end if;
  select max(year) into yr from peer_money where org_id = current_org() and number = _peer_ours();
  select case when bool_or(basis = 'Actual') then 'Actual' else 'Budget' end into b from peer_money where org_id = current_org() and number = _peer_ours() and year = yr;
  select * into g from peer_groups where org_id = current_org() order by created_at limit 1;
  if yr is not null and g.id is not null then select * into a from _peer_compare(g.id, yr, b, 'all'); end if;
  if yr is null or g.id is null or a.middle is null then return jsonb_build_object('facts', '{}'::jsonb, 'missing', '[]'::jsonb, 'private', false, 'count', 0, 'rows', '[]'::jsonb, 'link', '#/business_office/similar-districts', 'say', 'There is nothing to compare with yet.', 'quiet', 'There is nothing to compare with yet.'); end if;
  return jsonb_build_object('facts', '{}'::jsonb, 'missing', '[]'::jsonb, 'private', false, 'count', 1, 'link', '#/business_office/similar-districts',
    'say', format('In fiscal year %s %s, your district spent %s for each student. The middle district in %s spent %s.', yr, case b when 'Actual' then 'actuals' else 'budgets' end, _sc_money(a.ours), g.name, _sc_money(a.middle)), 'quiet', format('Your district is %s of %s in %s for spending for each student.', a.rank, a.n, g.name),
    'rows', jsonb_build_array(jsonb_build_object('label', 'You', 'value', _sc_money(a.ours), 'detail', format('%s of %s from the highest', a.rank, a.n), 'tone', ''), jsonb_build_object('label', 'Middle district', 'value', _sc_money(a.middle), 'detail', g.name, 'tone', '')));
end $$;
select _register_provider('answer', 'finance.similar_districts', 'finance', 'finance_peers_answer(jsonb)', 'Spending for each student beside similar districts');

-- ---------------------------------------------------------------- bulk loading (scripts/import_spec.py)
insert into app_stack_imports (stack, kind) values ('student_records', 'enrollment_history'), ('student_records', 'enrollment_births'), ('business_office', 'finance_history'), ('business_office', 'cash_months'), ('business_office', 'peer_districts'), ('business_office', 'peer_money');
insert into import_kinds (kind, title, description, who, columns, sort) values
  ('enrollment_history', 'Past enrollment counts', 'How many students each campus had in each grade, one row per fall, campus and grade. Three falls are needed before a projection is shown; five are better. A row loaded again replaces the one on file. A fall with rows here is not counted from enrollment.', 'Student Records (Specialist and above)', '[{"name": "fall", "required": true, "type": "number", "help": "The year the school year started.", "example": "2025"}, {"name": "campus", "required": true, "type": "text", "help": "The campus''s location key.", "example": "RBE"}, {"name": "grade", "required": true, "type": "EE | PK | K | 1 to 12", "help": "", "example": "3"}, {"name": "students", "required": true, "type": "number", "help": "", "example": "84"}, {"name": "source", "required": false, "type": "text", "help": "Where the count is from.", "example": "Fall snapshot"}]'::jsonb, 90),
  ('enrollment_births', 'Births, for kindergarten', 'Births in the area the district serves, by the fall those children reach kindergarten. Used only to project kindergarten.', 'Student Records (Specialist and above)', '[{"name": "fall", "required": true, "type": "number", "help": "The fall they reach kindergarten.", "example": "2027"}, {"name": "births", "required": true, "type": "number", "help": "", "example": "512"}, {"name": "source", "required": true, "type": "text", "help": "Where the number is from.", "example": "State vital statistics, by county"}]'::jsonb, 91),
  ('finance_history', 'Past years for the forecast', 'What came in and went out in the years before K12 Stack, by fund, function and object, and the fund balance at the end of each year. Use the object code (like 6119) or its group (like 611). A fund balance row uses object 3600. A row loaded again replaces the one on file.', 'Accounting (Specialist and above)', '[{"name": "fiscal_year", "required": true, "type": "number", "help": "The year it ends.", "example": "2026"}, {"name": "fund", "required": true, "type": "text", "help": "Three digits.", "example": "199"}, {"name": "function", "required": false, "type": "text", "help": "Two digits, for spending. Blank for money coming in and for the fund balance.", "example": "11"}, {"name": "object", "required": true, "type": "text", "help": "An object code or its group.", "example": "6119"}, {"name": "amount", "required": true, "type": "number", "help": "", "example": "41250000"}, {"name": "source", "required": false, "type": "text", "help": "Where the figure is from.", "example": "Annual financial report"}]'::jsonb, 92),
  ('cash_months', 'Past months of cash', 'What came in and went out each month, so the cash flow follows the shape your past years had. Twelve months of a year are needed before that year is used.', 'Accounting (Specialist and above)', '[{"name": "month", "required": true, "type": "month YYYY-MM", "help": "", "example": "2025-10"}, {"name": "line", "required": true, "type": "Property taxes | State aid | Federal money | Other money in | One-time money in | Payroll and benefits | Bills and contracts | Debt payments | Other money out | One-time spending", "help": "", "example": "State aid"}, {"name": "amount", "required": true, "type": "number", "help": "Always a positive number.", "example": "3150000"}, {"name": "source", "required": false, "type": "text", "help": "Where the figure is from.", "example": "Bank statements"}]'::jsonb, 93),
  ('peer_districts', 'Districts to compare with', 'One row per district and year, from the files the State publishes. Include your own district, and enter its number in Settings. Load this before their spending.', 'Accounting (Specialist and above)', '[{"name": "number", "required": true, "type": "text", "help": "The State''s six-digit district number.", "example": "123901"}, {"name": "year", "required": true, "type": "number", "help": "The fiscal year.", "example": "2026"}, {"name": "name", "required": true, "type": "text", "help": "", "example": "Sample ISD"}, {"name": "region", "required": false, "type": "text", "help": "The service center region.", "example": "4"}, {"name": "enrollment", "required": true, "type": "number", "help": "", "example": "6400"}, {"name": "value_per_student", "required": false, "type": "number", "help": "Taxable property value for each student.", "example": "512000"}, {"name": "teachers", "required": false, "type": "number", "help": "Full-time teachers.", "example": "430"}, {"name": "teacher_pay", "required": false, "type": "number", "help": "Average base pay of a teacher.", "example": "61500"}, {"name": "fund_balance", "required": false, "type": "number", "help": "General fund balance.", "example": "21500000"}, {"name": "source", "required": false, "type": "text", "help": "Which published file.", "example": "State staff file, 2025-26"}]'::jsonb, 94),
  ('peer_money', 'Their spending', 'Spending by district, function and object, from the State''s budget or actual files. A budget and actual spending are kept apart and never mixed.', 'Accounting (Specialist and above)', '[{"name": "number", "required": true, "type": "text", "help": "The State''s six-digit district number.", "example": "123901"}, {"name": "year", "required": true, "type": "number", "help": "The fiscal year.", "example": "2026"}, {"name": "basis", "required": true, "type": "Budget | Actual", "help": "", "example": "Actual"}, {"name": "function", "required": true, "type": "text", "help": "Two digits.", "example": "11"}, {"name": "object", "required": true, "type": "text", "help": "6100 to 6600.", "example": "6100"}, {"name": "amount", "required": true, "type": "number", "help": "", "example": "38200000"}, {"name": "source", "required": false, "type": "text", "help": "Which published file.", "example": "State actual financial data, 2025-26"}]'::jsonb, 95)
on conflict (kind) do update set title = excluded.title, description = excluded.description,
  who = excluded.who, columns = excluded.columns, sort = excluded.sort;

-- An answer is reached only through my_answers() and answer_step()
revoke execute on function finance_forecast_answer(jsonb), finance_cash_answer(jsonb), finance_peers_answer(jsonb) from public, anon, authenticated;
select _hand_functions_to_app();
