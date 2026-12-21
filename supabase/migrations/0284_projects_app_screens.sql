-- 0284: the Project Management Stack's screens on the phone (batch 3 of the native rebuild plan, 2026-12-21).
-- Overview, Projects, Change orders, Pay applications, RFIs and submittals, Board report and Funding come to the
-- phone as native screens. The website reads these tables directly (app/pages/projects.js, construction.js), so each
-- screen gets one reader here. A reader answers only what the same person reads on the website: the capital tables'
-- row security (0007, 0010) lets the superintendent read them, and staff (levels 1 to 5) of the Project Management
-- or Business and Finance stacks; contracts and vendors also need office staff, as the records table asks.
--
-- What changes stays with the stack's own functions, which check everything again: save_capital_project, save_rfi,
-- answer_rfi, save_submittal and review_submittal. Certifying and approving a pay application already happen on the
-- phone with Face ID (0249, 0273); a pay application's row carries the same to-do the list shows, and nothing else.
-- Recording a bond sale is a Business and Finance step and sending money out stays on the website (Thomas, Dec 19),
-- so Funding is read only on the phone. Approving or rejecting a change order commits budget and is not on the
-- phone's Face ID list (0273), so the phone shows where each one stands and who has it next.

-- ------------------------------------------------------------------------------------------------ who may read
-- The same test as the capital tables' select policies (superintendent_reads, <table>_staff).
create or replace function _capital_app_reads() returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce(reads_all(), false)
      or (coalesce(current_level(), -1) between 1 and 5 and coalesce(app_staff('projects', 'business_office'), false))
$$;
revoke all on function _capital_app_reads() from public, anon, authenticated;

-- Contracts and vendors are records the records table shows to office staff (and the superintendent).
create or replace function _capital_app_contracts_ok() returns boolean
language sql stable security definer set search_path = public as $$
  select _capital_app_reads() and (coalesce(reads_all(), false) or coalesce(office_staff(), false))
$$;
revoke all on function _capital_app_contracts_ok() from public, anon, authenticated;

create or replace function _capital_app_refused() returns jsonb language sql immutable set search_path = public as $$
  select jsonb_build_object('allowed', false,
    'reason', 'Bond program records are open to Construction and Business and Finance staff. Ask the Director of Construction if your work needs them.')
$$;
revoke all on function _capital_app_refused() from public, anon, authenticated;

create or replace function _capital_app_today() returns date language sql stable set search_path = public as $$
  select (now() at time zone _tz())::date
$$;
revoke all on function _capital_app_today() from public, anon, authenticated;

-- "Pat Lee, Construction Manager, or 1 other" for whoever may take a step, as the step's own function decides it.
create or replace function _capital_app_who(p_action text, p_creators uuid[]) returns text
language sql stable security definer set search_path = public as $$
  select _who_words(coalesce((select jsonb_agg(jsonb_build_object('name', w.full_name, 'title', w.title))
                                from _who_may(p_action, dept_for('capital'), null, coalesce(p_creators, '{}')) w), '[]'))
$$;
revoke all on function _capital_app_who(text, uuid[]) from public, anon, authenticated;

-- ------------------------------------------------------------------------------------------------ rows
-- Change orders, newest first, for one project or all. Who has a waiting one next is worked out each time.
create or replace function _capital_app_change_orders(p_project text) returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(r.j order by r.at desc nulls last), '[]') from (
    select co.submitted_at at, jsonb_build_object(
      'id', co.id, 'number', co.number, 'cc', co.cc, 'project', co.project, 'project_name', p.name,
      'vendor', case when _capital_app_contracts_ok() then v.name end,
      'title', co.title, 'reason', co.reason, 'description', co.description, 'amount', co.amount, 'days', co.days,
      'cost_code', co.cost_code, 'funding_source', co.funding_source, 'status', co.status,
      'board_action', co.board_action, 'note', co.note,
      'entered_by', sb.full_name, 'entered_on', (co.submitted_at at time zone _tz())::date,
      'decided_by', db.full_name, 'decided_on', (co.decided_at at time zone _tz())::date,
      'cap_applies', s.original_amount >= 1000000 or s.revised_amount >= 1000000, 'change_pct', s.change_pct,
      'next', case co.status
        when 'Pending approval' then 'Waiting on ' || _capital_app_who('capital.change_order.approve', array[co.submitted_by])
             || ' to approve it. The 25 percent limit and the project budget are checked when it is approved.'
        when 'Needs board approval' then 'The Board acts first, because it raises the project budget (CV(LOCAL)). Then '
             || _capital_app_who('capital.change_order.approve', array[co.submitted_by]) || ' records the Board''s action and approves it.'
        when 'Approved' then 'Approved. The contract and the project budget carry it.'
        when 'Rejected' then 'Rejected. Nothing changed on the contract.'
        else co.status end) j
      from change_orders co
      left join capital_projects p on p.id = co.project
      left join construction_contracts c on c.id = co.cc
      left join records v on v.id = c.vendor
      left join construction_contract_status s on s.id = co.cc
      left join people sb on sb.id = co.submitted_by
      left join people db on db.id = co.decided_by
     where co.org_id = current_org() and (p_project is null or co.project = p_project)
     order by co.submitted_at desc nulls last limit 100) r
$$;
revoke all on function _capital_app_change_orders(text) from public, anon, authenticated;

-- Pay applications, newest first. A row the person may certify or approve carries the same to-do the list shows
-- (capital_pay_app_todo, 0249), so the phone opens the Face ID card it already has.
create or replace function _capital_app_pay_apps(p_project text) returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(r.j order by r.at desc nulls last), '[]') from (
    select pa.submitted_at at, jsonb_build_object(
      'id', pa.id, 'number', pa.number, 'kind', pa.kind, 'cc', pa.cc, 'project', c.project, 'project_name', cp.name,
      'vendor', case when _capital_app_contracts_ok() then v.name end,
      'period_to', pa.period_to, 'work_to_date', pa.work_to_date, 'stored_to_date', pa.stored_to_date,
      'retainage_pct', pa.retainage_pct, 'retainage_to_date', pa.retainage_to_date, 'amount_due', pa.amount_due,
      'status', pa.status, 'note', pa.note, 'invoice', pa.invoice, 'invoice_status', i.status,
      'due_on', pa.due_on, 'days_left', pa.due_on - _capital_app_today(),
      'paid', pa.status = 'Paid' or i.status = 'Paid',
      'entered_by', sb.full_name, 'entered_on', (pa.submitted_at at time zone _tz())::date,
      'certified_by', cb.full_name, 'certified_on', (pa.certified_at at time zone _tz())::date,
      'approved_by', ab.full_name, 'approved_on', (pa.approved_at at time zone _tz())::date,
      'next', case
        when pa.status = 'Submitted' then 'Waiting on ' || _capital_app_who('capital.pay_app.certify', array[pa.submitted_by])
             || ' to certify that the work billed is in place.'
        when pa.status = 'Certified' then 'Waiting on ' || _capital_app_who('capital.pay_app.approve', array[pa.submitted_by, pa.certified_by])
             || ' to approve it. Approving it sends it to Accounts Payable.'
        when pa.status = 'Paid' or i.status = 'Paid' then 'Paid.'
        when pa.status = 'Approved' then format('Accounts Payable has it as invoice %s (%s). Accounts Payable pays it from a payment run on the website.',
             coalesce(pa.invoice, 'not yet made'), lower(coalesce(i.status, 'not yet entered')))
        when pa.status = 'Returned' then 'Returned to the project manager to fix and send again.'
        else pa.status end,
      'decide', case
        when pa.status = 'Submitted' and check_authority(current_person_id(), 'capital.pay_app.certify', dept_for('capital'), null, array[pa.submitted_by]) is null
          then jsonb_build_object('source', 'capital.pay_apps', 'key', 'Certify:' || pa.id, 'title', 'Certify pay application ' || pa.id,
                                  'detail', concat_ws(' · ', v.name, cp.name, money_text(pa.amount_due)))
        when pa.status = 'Certified' and check_authority(current_person_id(), 'capital.pay_app.approve', dept_for('capital'), null, array[pa.submitted_by, pa.certified_by]) is null
          then jsonb_build_object('source', 'capital.pay_apps', 'key', 'Approve:' || pa.id, 'title', 'Approve pay application ' || pa.id,
                                  'detail', concat_ws(' · ', v.name, cp.name, money_text(pa.amount_due)))
        end) j
      from pay_apps pa
      join construction_contracts c on c.id = pa.cc
      left join capital_projects cp on cp.id = c.project
      left join records v on v.id = c.vendor
      left join invoices i on i.id = pa.invoice
      left join people sb on sb.id = pa.submitted_by
      left join people cb on cb.id = pa.certified_by
      left join people ab on ab.id = pa.approved_by
     where pa.org_id = current_org() and (p_project is null or c.project = p_project)
     order by pa.submitted_at desc nulls last limit 100) r
$$;
revoke all on function _capital_app_pay_apps(text) from public, anon, authenticated;

-- Construction and professional services contracts, with what is billed, held and paid. Empty for a person the
-- records table does not show contracts and vendors to, as on the website.
create or replace function _capital_app_contracts(p_project text, p_lines boolean) returns jsonb
language sql stable security definer set search_path = public as $$
  select case when not _capital_app_contracts_ok() then '[]'::jsonb else coalesce((
    select jsonb_agg(jsonb_build_object(
      'id', s.id, 'project', s.project, 'vendor', s.vendor, 'contract_key', s.contract_key, 'kind', s.kind, 'status', s.status,
      'original', s.original_amount, 'approved_changes', s.approved_changes, 'pending_changes', s.pending_changes,
      'revised', s.revised_amount, 'change_pct', s.change_pct,
      'cap_applies', s.original_amount >= 1000000 or s.revised_amount >= 1000000,
      'billed', s.billed_to_date, 'pct_complete', s.pct_complete, 'retainage_pct', s.retainage_pct,
      'retainage_held', s.retainage_held, 'paid', s.paid_to_date, 'sbe_goal_pct', s.sbe_goal_pct,
      'open', s.status !~* '(accepted|closed)',
      'lines', case when p_lines then coalesce((
        select jsonb_agg(jsonb_build_object('line', l.line_no, 'description', l.description, 'cost_code', l.cost_code,
                 'scheduled', l.scheduled_value, 'change_order', l.change_order,
                 'billed', case when l.scheduled_value < 0 then l.scheduled_value else coalesce((
                     select sum(x.this_period) from pay_app_lines x join pay_apps a on a.id = x.pay_app
                      where x.sov_line = l.id and a.status <> 'Returned'), 0) end) order by l.line_no)
          from sov_lines l where l.cc = s.id), '[]') end)
      order by s.project, s.id)
      from construction_contract_status s
     where (p_project is null or s.project = p_project)), '[]') end
$$;
revoke all on function _capital_app_contracts(text, boolean) from public, anon, authenticated;

create or replace function _capital_app_rfi_rows(p_project text) returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(r.j order by r.at desc nulls last), '[]') from (
    select f.created_at at, jsonb_build_object(
      'id', f.id, 'project', f.project, 'project_name', p.name, 'cc', f.cc, 'subject', f.subject, 'question', f.question,
      'answer', f.answer, 'status', f.status, 'ball_in_court', f.ball_in_court, 'due_on', f.due_on,
      'overdue', f.status = 'Open' and f.due_on < _capital_app_today(),
      'cost_impact', f.cost_impact, 'schedule_impact', f.schedule_impact,
      'asked_by', cb.full_name, 'asked_on', (f.created_at at time zone _tz())::date,
      'answered_by', ab.full_name, 'answered_on', (f.answered_at at time zone _tz())::date) j
      from rfis f
      left join capital_projects p on p.id = f.project
      left join people cb on cb.id = f.created_by
      left join people ab on ab.id = f.answered_by
     where f.org_id = current_org() and (p_project is null or f.project = p_project)
     order by f.created_at desc nulls last limit 100) r
$$;
revoke all on function _capital_app_rfi_rows(text) from public, anon, authenticated;

create or replace function _capital_app_submittal_rows(p_project text) returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(r.j order by r.at desc nulls last), '[]') from (
    select s.created_at at, jsonb_build_object(
      'id', s.id, 'project', s.project, 'project_name', p.name, 'cc', s.cc, 'spec_section', s.spec_section,
      'title', s.title, 'revision', s.revision, 'status', s.status, 'ball_in_court', s.ball_in_court, 'due_on', s.due_on,
      'overdue', s.status = 'Submitted' and s.due_on < _capital_app_today(), 'note', s.note,
      'logged_by', cb.full_name, 'logged_on', (s.created_at at time zone _tz())::date,
      'reviewed_by', rb.full_name, 'reviewed_on', (s.reviewed_at at time zone _tz())::date) j
      from submittals s
      left join capital_projects p on p.id = s.project
      left join people cb on cb.id = s.created_by
      left join people rb on rb.id = s.reviewed_by
     where s.org_id = current_org() and (p_project is null or s.project = p_project)
     order by s.created_at desc nulls last limit 100) r
$$;
revoke all on function _capital_app_submittal_rows(text) from public, anon, authenticated;

-- Each project with its budget, committed and spent, from the project's budget lines.
create or replace function _capital_app_project_rows() returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object(
      'id', p.id, 'name', p.name, 'program', p.program, 'phase', p.phase, 'location', loc.name,
      'delivery_method', p.delivery_method, 'manager', m.full_name, 'starts', p.starts,
      'substantial_completion', p.substantial_completion,
      'budget', coalesce(t.budget, 0), 'committed', coalesce(t.committed, 0), 'spent', coalesce(t.spent, 0)) order by p.id), '[]')
    from (select * from capital_projects where org_id = current_org() order by id limit 200) p
    left join records loc on loc.id = p.location
    left join people m on m.id = p.manager
    left join lateral (select sum(budget) budget, sum(committed) committed, sum(spent) spent
                         from project_cost_summary s where s.project = p.id) t on true
$$;
revoke all on function _capital_app_project_rows() from public, anon, authenticated;

-- ------------------------------------------------------------------------------------------------ the readers
-- Overview: the bond program from what voters authorized to what is spent, by proposition, and what is waiting.
create or replace function capital_app_overview() returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare props jsonb; projects jsonb; t record; today date := _capital_app_today();
begin
  if not _capital_app_reads() then return _capital_app_refused(); end if;
  select coalesce(sum(authorized), 0) authorized, coalesce(sum(sold), 0) sold, coalesce(sum(budgeted), 0) budgeted,
         coalesce(sum(committed), 0) committed, coalesce(sum(spent), 0) spent
    into t from program_summary;
  select coalesce(jsonb_agg(jsonb_build_object('id', s.funding_source, 'name', s.name, 'program', s.program,
           'authorized', s.authorized, 'sold', s.sold, 'budgeted', s.budgeted, 'committed', s.committed, 'spent', s.spent)
           order by s.funding_source), '[]')
    into props from program_summary s;
  projects := _capital_app_project_rows();
  return jsonb_build_object('allowed', true,
    'totals', jsonb_build_object('authorized', t.authorized, 'sold', t.sold, 'budgeted', t.budgeted,
                                 'committed', t.committed, 'spent', t.spent, 'projects', jsonb_array_length(projects)),
    'propositions', props, 'projects', projects,
    'waiting', jsonb_build_object(
      'change_orders', (select count(*) from change_orders where org_id = current_org() and status = 'Pending approval'),
      'change_orders_board', (select count(*) from change_orders where org_id = current_org() and status = 'Needs board approval'),
      'pay_apps_certify', (select count(*) from pay_apps where org_id = current_org() and status = 'Submitted'),
      'pay_apps_approve', (select count(*) from pay_apps where org_id = current_org() and status = 'Certified'),
      'rfis_open', (select count(*) from rfis where org_id = current_org() and status = 'Open'),
      'rfis_overdue', (select count(*) from rfis where org_id = current_org() and status = 'Open' and due_on < today),
      'submittals_review', (select count(*) from submittals where org_id = current_org() and status = 'Submitted')));
end $$;
grant execute on function capital_app_overview() to authenticated;
revoke execute on function capital_app_overview() from public, anon;

-- Projects: the list, and the choices the Add project form needs when the person may add one.
create or replace function capital_app_projects() returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare may boolean;
begin
  if not _capital_app_reads() then return _capital_app_refused(); end if;
  may := current_person_id() is not null
         and check_authority(current_person_id(), 'capital.project.save', dept_for('capital')) is null;
  return jsonb_build_object('allowed', true, 'projects', _capital_app_project_rows(), 'may_add', may,
    'programs', case when may then coalesce((select jsonb_agg(jsonb_build_object('id', id, 'name', name) order by name)
                                               from capital_programs where org_id = current_org()), '[]') else '[]' end,
    'campuses', case when may then coalesce((select jsonb_agg(jsonb_build_object('key', key, 'name', name) order by name)
                                               from records where org_id = current_org() and kind = 'location'), '[]') else '[]' end,
    'delivery_methods', case when may then coalesce((select value from settings where key = 'capital_delivery_methods'), '[]') else '[]' end);
end $$;
grant execute on function capital_app_projects() to authenticated;
revoke execute on function capital_app_projects() from public, anon;

-- One project: its budget by cost code and funding source, commitments, budget history, spending posted,
-- contracts with their schedules of values, change orders, pay applications, RFIs and submittals.
create or replace function capital_app_project(p_id text) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare p capital_projects; v_row jsonb;
begin
  if not _capital_app_reads() then return _capital_app_refused(); end if;
  select * into p from capital_projects where id = p_id and org_id = current_org();
  if not found then
    return jsonb_build_object('allowed', false, 'reason', 'That project is not in this district. Pick it again from the list of projects.');
  end if;
  select x into v_row from jsonb_array_elements(_capital_app_project_rows()) x where x ->> 'id' = p.id;
  return jsonb_build_object('allowed', true,
    'project', coalesce(v_row, jsonb_build_object('id', p.id, 'name', p.name, 'phase', p.phase)),
    'phases', jsonb_build_array('Planning', 'Design', 'Procurement', 'Construction', 'Closeout', 'Complete'),
    'lines', coalesce((select jsonb_agg(jsonb_build_object('cost_code', l.cost_code, 'code_name', c.name, 'category', c.category,
                 'funding_source', l.funding_source, 'budget', l.budget, 'committed', l.committed, 'spent', l.spent,
                 'uncommitted', l.uncommitted) order by l.cost_code, l.funding_source)
                 from project_cost_summary l left join cost_codes c on c.code = l.cost_code where l.project = p.id), '[]'),
    'commitments', coalesce((select jsonb_agg(jsonb_build_object('cost_code', c.cost_code, 'funding_source', c.funding_source,
                 'what', coalesce(case when _capital_app_contracts_ok() then k.key end, c.po, 'Contract'), 'note', c.note, 'amount', c.amount,
                 'on', (c.created_at at time zone _tz())::date) order by c.created_at desc)
                 from (select * from project_commitments where project = p.id order by created_at desc limit 50) c
                 left join records k on k.id = c.contract), '[]'),
    'history', coalesce((select jsonb_agg(jsonb_build_object('on', (b.created_at at time zone _tz())::date, 'kind', b.kind,
                 'cost_code', b.cost_code, 'funding_source', b.funding_source, 'change', b.delta, 'reason', b.reason) order by b.created_at desc)
                 from (select * from budget_changes where project = p.id order by created_at desc limit 50) b), '[]'),
    'spending', coalesce((select jsonb_agg(jsonb_build_object('on', (a.created_at at time zone _tz())::date, 'cost_code', a.cost_code,
                 'funding_source', a.funding_source, 'invoice', coalesce(a.invoice, 'Pay application'), 'amount', a.amount) order by a.created_at desc)
                 from (select * from project_actuals where project = p.id order by created_at desc limit 50) a), '[]'),
    'contracts', _capital_app_contracts(p.id, true),
    'change_orders', _capital_app_change_orders(p.id),
    'pay_apps', _capital_app_pay_apps(p.id),
    'rfis', _capital_app_rfi_rows(p.id),
    'submittals', _capital_app_submittal_rows(p.id));
end $$;
grant execute on function capital_app_project(text) to authenticated;
revoke execute on function capital_app_project(text) from public, anon;

-- Change orders: what waits for approval, what needs the Board, and each contract against the 25 percent rule.
create or replace function capital_app_change_orders() returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  if not _capital_app_reads() then return _capital_app_refused(); end if;
  return jsonb_build_object('allowed', true,
    'waiting', (select count(*) from change_orders where org_id = current_org() and status = 'Pending approval'),
    'waiting_amount', (select coalesce(sum(amount), 0) from change_orders where org_id = current_org() and status = 'Pending approval'),
    'needs_board', (select count(*) from change_orders where org_id = current_org() and status = 'Needs board approval'),
    'approved', (select count(*) from change_orders where org_id = current_org() and status = 'Approved'),
    'approved_amount', (select coalesce(sum(amount), 0) from change_orders where org_id = current_org() and status = 'Approved'),
    'contracts', _capital_app_contracts(null, false),
    'change_orders', _capital_app_change_orders(null));
end $$;
grant execute on function capital_app_change_orders() to authenticated;
revoke execute on function capital_app_change_orders() from public, anon;

-- Pay applications: what waits to be certified or approved, what Accounts Payable has, what is past the
-- prompt-payment date (Gov't Code 2251.021), retainage held, and each contract.
create or replace function capital_app_pay_apps() returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare v_rows jsonb;
begin
  if not _capital_app_reads() then return _capital_app_refused(); end if;
  v_rows := _capital_app_pay_apps(null);
  return jsonb_build_object('allowed', true,
    'to_certify', (select count(*) from pay_apps where org_id = current_org() and status = 'Submitted'),
    'to_approve', (select count(*) from pay_apps where org_id = current_org() and status = 'Certified'),
    'in_ap', (select count(*) from jsonb_array_elements(v_rows) x where x ->> 'invoice' is not null and not (x ->> 'paid')::boolean),
    'in_ap_amount', (select coalesce(sum((x ->> 'amount_due')::numeric), 0) from jsonb_array_elements(v_rows) x
                      where x ->> 'invoice' is not null and not (x ->> 'paid')::boolean),
    'past_due', (select count(*) from jsonb_array_elements(v_rows) x
                  where x ->> 'invoice' is not null and not (x ->> 'paid')::boolean and (x ->> 'days_left')::int < 0),
    'retainage_held', (select coalesce(sum(retainage_held), 0) from construction_contract_status where _capital_app_contracts_ok()),
    'may_enter', coalesce(capital_staff(), false),
    'contracts', _capital_app_contracts(null, false),
    'pay_apps', v_rows);
end $$;
grant execute on function capital_app_pay_apps() to authenticated;
revoke execute on function capital_app_pay_apps() from public, anon;

-- RFIs and submittals: who has the ball and when it is due, and the choices the forms need for Construction staff.
create or replace function capital_app_rfis() returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare may boolean := coalesce(capital_staff(), false); today date := _capital_app_today();
begin
  if not _capital_app_reads() then return _capital_app_refused(); end if;
  return jsonb_build_object('allowed', true, 'may_log', may,
    'open_rfis', (select count(*) from rfis where org_id = current_org() and status = 'Open'),
    'overdue_rfis', (select count(*) from rfis where org_id = current_org() and status = 'Open' and due_on < today),
    'in_review', (select count(*) from submittals where org_id = current_org() and status = 'Submitted'),
    'returned', (select count(*) from submittals where org_id = current_org() and status in ('Revise and resubmit', 'Rejected')),
    'projects', case when may then coalesce((select jsonb_agg(jsonb_build_object('id', p.id, 'name', p.name,
                   'cc', (select c.id from construction_contracts c where c.project = p.id order by c.id limit 1)) order by p.id)
                   from capital_projects p where p.org_id = current_org()), '[]') else '[]' end,
    'balls', jsonb_build_array('Architect', 'Engineer', 'District', 'Contractor'),
    'reviews', jsonb_build_array('Approved', 'Approved as noted', 'Revise and resubmit', 'Rejected'),
    'rfis', _capital_app_rfi_rows(null),
    'submittals', _capital_app_submittal_rows(null));
end $$;
grant execute on function capital_app_rfis() to authenticated;
revoke execute on function capital_app_rfis() from public, anon;

-- The monthly board report (CV(LOCAL)): change orders and project budget adjustments for one month, the latest
-- month with any when none is asked for.
create or replace function capital_app_board_report(p_month date default null) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare months jsonb; m date;
begin
  if not _capital_app_reads() then return _capital_app_refused(); end if;
  select coalesce(jsonb_agg(x.month order by x.month desc), '[]') into months
    from (select distinct month from board_report_items where month is not null order by month desc limit 24) x;
  m := coalesce((select x.month from (select distinct month from board_report_items) x where x.month = date_trunc('month', p_month)::date),
                (months ->> 0)::date);
  return jsonb_build_object('allowed', true, 'months', months, 'month', m,
    'sections', coalesce((select jsonb_agg(jsonb_build_object('item', g.item, 'title', g.title, 'total', g.total, 'items', g.items) order by g.ord)
      from (select i.item,
                   case i.item when 'Change order' then 'Change orders'
                               when 'Budget increase (Board)' then 'Project budget increases approved by the Board'
                               else 'Budget adjustments within project budgets' end title,
                   case i.item when 'Change order' then 1 when 'Budget increase (Board)' then 2 else 3 end ord,
                   sum(i.amount) total,
                   jsonb_agg(jsonb_build_object('on', i.on_date, 'project', i.project, 'project_name', i.project_name, 'ref', i.ref,
                             'description', i.description, 'amount', i.amount, 'board_action', i.board_action) order by i.on_date desc) items
              from board_report_items i where i.month = m group by i.item) g), '[]'));
end $$;
grant execute on function capital_app_board_report(date) to authenticated;
revoke execute on function capital_app_board_report(date) from public, anon;

-- Funding: programs, the propositions or grants that fund them, and bond sales. Read only on the phone.
create or replace function capital_app_funding() returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  if not _capital_app_reads() then return _capital_app_refused(); end if;
  return jsonb_build_object('allowed', true,
    'record_sale', 'Recording a bond sale is a Business and Finance step. Open it on the website to do this.',
    'programs', coalesce((select jsonb_agg(jsonb_build_object('id', id, 'name', name, 'kind', kind, 'election_date', election_date,
                  'board_action', board_action) order by election_date desc nulls last, id) from capital_programs where org_id = current_org()), '[]'),
    'sources', coalesce((select jsonb_agg(jsonb_build_object('id', f.id, 'name', f.name, 'kind', f.kind, 'purpose', f.purpose,
                  'program', f.program, 'authorized', f.authorized, 'sold', s.sold, 'budgeted', s.budgeted) order by f.id)
                  from funding_sources f left join program_summary s on s.funding_source = f.id where f.org_id = current_org()), '[]'),
    'sales', coalesce((select jsonb_agg(jsonb_build_object('id', b.id, 'funding_source', b.funding_source, 'sale_date', b.sale_date,
                  'par', b.par_amount, 'note', b.note) order by b.sale_date desc nulls last)
                  from (select * from bond_series where org_id = current_org() order by sale_date desc nulls last limit 100) b), '[]'));
end $$;
grant execute on function capital_app_funding() to authenticated;
revoke execute on function capital_app_funding() from public, anon;

-- ------------------------------------------------------------------------------------------------ the screens
select _register_app_screen('projects', 'Overview', 'Projects', 'Bond program', 'chart.pie', '_app_menu_may(text,text)', 10);
select _register_app_screen('projects', 'Projects', 'Projects', 'Projects', 'building.2', '_app_menu_may(text,text)', 20);
select _register_app_screen('projects', 'Change orders', 'Projects', 'Change orders', 'plusminus.circle', '_app_menu_may(text,text)', 30);
select _register_app_screen('projects', 'Pay applications', 'Projects', 'Pay applications', 'dollarsign.square', '_app_menu_may(text,text)', 40);
select _register_app_screen('projects', 'RFIs and submittals', 'Projects', 'RFIs and submittals', 'questionmark.bubble', '_app_menu_may(text,text)', 50);
select _register_app_screen('projects', 'Board report', 'Projects', 'Board report', 'doc.text', '_app_menu_may(text,text)', 60);
select _register_app_screen('projects', 'Funding', 'Projects', 'Funding', 'banknote', '_app_menu_may(text,text)', 70);

select _hand_functions_to_app();
