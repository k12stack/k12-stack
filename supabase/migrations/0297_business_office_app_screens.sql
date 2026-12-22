-- 0297: the Business and Finance screens on the phone, to read (batch 6 of the native rebuild plan, 2026-12-22).
-- Overview, Budget, Next year's budget, Chart of accounts, Requisitions, Purchase orders, Contracts, Procurements,
-- Vendors, Inventory, Cards and travel, Payments by year, General ledger, Financial statements, Year end, Receipts,
-- Receivables, Activity funds, Investments, Grants, Capital assets, Leases, Debt, Working papers, Board report, Bank
-- accounts, Bank reconciliation and Switching over, each rebuilt for the phone.
--
-- View only (Thomas, Dec 21: "View only on phone"). Every finance step stays on the website, where the district keeps
-- its tighter security for money (Dec 19: "Once it hits business and finance it's got to be on the site"). The phone
-- lists and opens the records the website screen shows, with no button that changes anything, and says on each screen
-- and each record where the next step happens and who has it. The steps the phone already takes with Face ID are the
-- exceptions, and the screen points to them in Waiting on you instead: approving a requisition (finance.needs_me) and a
-- supervisor approving a mileage or expense report (finance.expense_reports), 0273. Accounts payable, Payment runs and
-- Journal stay on the website only (app/tests/parity.test.mjs).
--
-- How each screen is read. The website reads most of these screens straight from their tables, under each table's row
-- security; the phone can only call server functions. So business_app_screen(screen) runs the same reads as the
-- website, in one function per call, AS THE SIGNED-IN PERSON (security invoker): every row comes through the same row
-- security the website's screen uses, and every server function it calls (needs_me, budget_rollup, trial_balance_check,
-- audit_working_papers, board_financial_report and the rest) is the one the website calls, with its own checks. It
-- cannot see a row the person could not see on the website. Before it reads anything it asks business_app_gate
-- (security definer, owned by the app), which applies the website's menu rule for that screen (0281, _app_menu_may) and
-- refuses with a plain reason; the gate also returns the person's own Business and Finance to-dos, so a record can say
-- "Waiting on you". Nothing here writes.
--
-- What never comes to the phone: bank account and routing numbers, and even the last four digits of a bank account
-- (the reads never select them: bank accounts show their name, bank, purpose and cash), card numbers (a purchasing card
-- shows its holder and limit), tax ids (Payments by year leaves out the tax id the website shows), and a vendor's bank
-- details (Vendors says they are verified on the website). Nothing goes to Siri, Spotlight, a widget or a notification.

-- ------------------------------------------------------------------------------------------------ words
-- Money and days as the phone shows them. Plain arithmetic on what the caller already read; callable by anyone signed
-- in because the reader below runs as the person.
create or replace function business_app_money(n numeric) returns text
language sql immutable set search_path = public as $$
  select case when n is null then null
              when n < 0 then '-' || to_char(-n, 'FM$999,999,999,990.00')
              else to_char(n, 'FM$999,999,999,990.00') end
$$;

create or replace function business_app_day(d date) returns text
language sql immutable set search_path = public as $$
  select case when d is null then null else to_char(d, 'FMMon FMDD, YYYY') end
$$;

grant execute on function business_app_money(numeric), business_app_day(date) to authenticated;
revoke execute on function business_app_money(numeric), business_app_day(date) from public, anon;

-- ------------------------------------------------------------------------------------------------ the gate
-- May this person open this Business and Finance screen on the phone? The website's menu rule for it (0281): the
-- stack's staff and the cabinet for the open screens, Accounts Payable and Purchasing for the ledger side, and the
-- superintendent, who reads everything. With a yes come the district's day and the person's own Business and Finance
-- to-dos (needs_me, and the mileage and expense reports waiting on them as supervisor), each with the id Waiting on
-- you knows it by.
create or replace function business_app_gate(p_screen text) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); todos jsonb := '[]';
begin
  if me is null then
    return jsonb_build_object('may', false, 'reason', 'Sign in to see Business and Finance. It shows the district''s purchasing and money.');
  end if;
  if p_screen is null or p_screen not in ('Overview', 'Budget', 'Next year''s budget', 'Chart of accounts', 'Requisitions',
      'Purchase orders', 'Contracts', 'Procurements', 'Vendors', 'Inventory', 'Cards and travel', 'Payments by year',
      'General ledger', 'Financial statements', 'Year end', 'Receipts', 'Receivables', 'Activity funds', 'Investments', 'Grants',
      'Capital assets', 'Leases', 'Debt', 'Working papers', 'Board report', 'Bank accounts', 'Bank reconciliation', 'Switching over') then
    return jsonb_build_object('may', false, 'reason', 'There is no Business and Finance screen by that name on the phone. Open it on the K12 Stack website.');
  end if;
  if not coalesce(_app_menu_may('business_office', p_screen), false) then
    return jsonb_build_object('may', false, 'reason',
      case when coalesce(array_length((select needs from app_menu_screens where stack = 'business_office' and screen = p_screen), 1), 0) > 0
           then 'This screen is for Accounts Payable and Purchasing. Ask the Business Office if your work needs it.'
           else 'The Business and Finance screens are for staff in its departments and the cabinet. Ask the Business Office if your work needs one.' end);
  end if;
  if p_screen in ('Overview', 'Requisitions', 'Budget', 'Cards and travel', 'Vendors') then
    select coalesce(jsonb_agg(x order by x ->> 'due' nulls last, x ->> 'id'), '[]') into todos from (
      select jsonb_build_object('todo', 'finance.needs_me|' || n.kind || ':' || n.id, 'kind', n.kind, 'id', n.id, 'title', n.title,
                                'why', n.why, 'due', n.due, 'face_id', n.kind = 'Approve a requisition') x
        from needs_me() n
      union all
      select jsonb_build_object('todo', 'finance.expense_reports|' || t.key, 'kind', 'Approve a report', 'id', t.key, 'title', t.title,
                                'why', t.detail, 'due', t.due, 'face_id', true)
        from finance_expense_report_todo('{}'::jsonb) t) s;
  end if;
  return jsonb_build_object('may', true, 'today', (now() at time zone _tz())::date, 'todos', todos);
end $$;
grant execute on function business_app_gate(text) to authenticated;
revoke execute on function business_app_gate(text) from public, anon;

-- ------------------------------------------------------------------------------------------------ the screens
-- One reader for the twenty-eight screens, run as the signed-in person (see the top of this file). Each answer is the
-- same shape, so the phone draws every screen with one native view:
--   { allowed, screen, intro, next, tiles: [{label, value, tone}],
--     sections: [{title, footer, empty, rows: [{id, title, detail, value, status, tone, next, todo, facts, lines}]}] }
-- next says where the next step happens and who has it; todo, on a record that waits on the person with a Face ID
-- step the phone already takes, is the id of that to-do in Waiting on you. facts are [label, value] pairs and lines are
-- a record's own lines ({title, detail, value}). A refusal is { allowed: false, reason }.
create or replace function business_app_screen(p_screen text) returns jsonb
language plpgsql stable security invoker set search_path = public as $$
declare g jsonb := business_app_gate(p_screen); today date; fyr int; todos jsonb; me uuid := current_person_id();
        intro text; nxt text; tiles jsonb := '[]'; sections jsonb := '[]'; v record; j jsonb;
begin
  if not coalesce((g ->> 'may')::boolean, false) then return jsonb_build_object('allowed', false, 'reason', g ->> 'reason'); end if;
  today := (g ->> 'today')::date;
  todos := coalesce(g -> 'todos', '[]');
  fyr := case when extract(month from today) >= 7 then extract(year from today)::int + 1 else extract(year from today)::int end;

  -- ============================================================================================== Overview
  if p_screen = 'Overview' then
    intro := format('Fiscal year %s–%s (July to June): what is waiting on you, the money going out, and where each part of the business office stands.',
                    fyr - 1, right(fyr::text, 2));
    nxt := 'Business and Finance''s steps happen on the K12 Stack website. Approving a requisition or a mileage or expense report is the exception: do it in Waiting on you with Face ID.';
    with b as (select * from budget_status where fiscal_year = fyr and key !~ '^BOND'),
         q as (select status, amount from requisitions),
         p as (select status, amount from purchase_orders),
         i as (select status, coalesce(pay_amount, amount) amount from invoices)
    select jsonb_build_array(
      jsonb_build_object('label', 'Requisitions waiting for approval', 'value', (select count(*) from q where status = 'Pending approval')::text,
                         'detail', business_app_money((select coalesce(sum(amount), 0) from q where status = 'Pending approval')),
                         'tone', case when exists (select 1 from q where status = 'Pending approval') then 'warn' else '' end),
      jsonb_build_object('label', 'Stopped or held by a check', 'value', (select count(*) from q where status ~ 'Stopped|Held')::text,
                         'detail', 'contract, threshold or budget', 'tone', case when exists (select 1 from q where status ~ 'Stopped|Held') then 'bad' else '' end),
      jsonb_build_object('label', 'Open purchase orders', 'value', (select count(*) from p where status = 'Issued')::text,
                         'detail', business_app_money((select coalesce(sum(amount), 0) from p where status = 'Issued'))),
      jsonb_build_object('label', 'Operating budget available', 'value', business_app_money((select coalesce(sum(budget - encumbered - spent), 0) from b)),
                         'detail', format('of %s budgeted', business_app_money((select coalesce(sum(budget), 0) from b))), 'tone', 'ok'),
      jsonb_build_object('label', 'Invoices needing action', 'value', (select count(*) from i where status in ('Needs coding', 'Waiting on receiving',
                           'Match exception', 'Possible duplicate', 'Ready for approval', 'Needs second approval', 'On hold'))::text,
                         'detail', 'in Accounts Payable, on the website'),
      jsonb_build_object('label', 'Ready to pay', 'value', (select count(*) from i where status = 'Ready to pay')::text,
                         'detail', business_app_money((select coalesce(sum(amount), 0) from i where status = 'Ready to pay'))))
      into tiles;
    sections := jsonb_build_array(
      jsonb_build_object('title', 'What needs you today', 'empty', 'Nothing is waiting on you. Anything that needs your decision shows up here.',
        'rows', coalesce((select jsonb_agg(jsonb_strip_nulls(jsonb_build_object(
            'id', t ->> 'todo', 'title', t ->> 'title', 'detail', t ->> 'kind', 'status', case when t ->> 'due' is not null then 'Due ' || business_app_day((t ->> 'due')::date) end,
            'tone', case when (t ->> 'due')::date < today then 'bad' when (t ->> 'due')::date <= today + 5 then 'warn' else '' end,
            'next', case when (t ->> 'face_id')::boolean then 'Waiting on you: approve it in Waiting on you.'
                         else format('Waiting on you: %s on the K12 Stack website.', lower(t ->> 'kind')) end,
            'todo', case when (t ->> 'face_id')::boolean then t ->> 'todo' end,
            'facts', jsonb_build_array(jsonb_build_array('What', t ->> 'kind'), jsonb_build_array('Record', t ->> 'id'), jsonb_build_array('Why', t ->> 'why'),
                                       jsonb_build_array('Due', business_app_day((t ->> 'due')::date))))))
          from jsonb_array_elements(todos) t), '[]')),
      jsonb_build_object('title', 'Cash by bank account', 'footer', 'From posted journal lines. Account numbers stay on the website.',
        'empty', 'No bank accounts you can see.',
        'rows', coalesce((select jsonb_agg(jsonb_strip_nulls(jsonb_build_object('id', c.key, 'title', c.name, 'detail', concat_ws(' · ', c.bank, c.purpose),
            'value', business_app_money(c.balance), 'tone', case when c.balance < 0 then 'bad' else '' end,
            'next', 'Reconciling it with the bank happens on the K12 Stack website, by Accounts Payable.',
            'facts', jsonb_build_array(jsonb_build_array('Bank', c.bank), jsonb_build_array('Purpose', c.purpose), jsonb_build_array('Cash', business_app_money(c.balance)),
                                       jsonb_build_array('Funds in it', c.cash_accounts::text)))) order by c.key)
          from cash_by_bank_account c), '[]')),
      jsonb_build_object('title', 'Payment runs', 'empty', 'No payment runs you can see.',
        'rows', coalesce((select jsonb_agg(x.r order by x.d desc, x.i desc) from (
            select r.run_date d, r.id i, jsonb_strip_nulls(jsonb_build_object('id', r.id, 'title', 'Payment run ' || r.id, 'detail', business_app_day(r.run_date),
              'value', business_app_money(r.total), 'status', r.status, 'tone', case when r.status = 'Draft' then 'warn' else 'ok' end,
              'next', case when r.status = 'Draft' then 'Next step: Accounts Payable releases it on the K12 Stack website. Whoever built it, approved its invoices or created a vendor in it can''t.'
                           else format('Released %s by %s.', business_app_day((r.released_at at time zone 'UTC')::date), coalesce((select full_name from people where id = r.released_by), 'Accounts Payable')) end,
              'facts', jsonb_build_array(jsonb_build_array('Date', business_app_day(r.run_date)), jsonb_build_array('Total', business_app_money(r.total)), jsonb_build_array('Status', r.status)))) r
              from payment_runs r order by r.run_date desc, r.id desc limit 5) x), '[]')));

  -- ============================================================================================== Budget
  elsif p_screen = 'Budget' then
    intro := 'Budget, encumbrances from open purchase orders, and spending, by account code. A requisition that would overspend an account stops when it is sent.';
    nxt := 'Setting a budget, approving a budget transfer and recording an amendment happen on the K12 Stack website, by the Business Office.';
    select jsonb_build_array(
      jsonb_build_object('label', 'Budget', 'value', business_app_money(coalesce(sum(budget), 0))),
      jsonb_build_object('label', 'Encumbered', 'value', business_app_money(coalesce(sum(encumbered), 0))),
      jsonb_build_object('label', 'Spent', 'value', business_app_money(coalesce(sum(spent), 0))),
      jsonb_build_object('label', 'Available', 'value', business_app_money(coalesce(sum(available), 0)), 'tone', 'ok'))
      into tiles from budget_status where fiscal_year = fyr;
    sections := coalesce((select jsonb_agg(jsonb_build_object('title', format('Fiscal year %s–%s', y.fiscal_year - 1, right(y.fiscal_year::text, 2)),
        'empty', 'No budget lines.',
        'rows', (select jsonb_agg(jsonb_strip_nulls(jsonb_build_object('id', b.key || ':' || b.fiscal_year, 'title', b.name, 'detail', b.key || case when b.is_grant then ' · Grant' else '' end,
            'value', business_app_money(b.available), 'status', 'available',
            'tone', case when b.available < 0 then 'bad' when b.budget > 0 and b.available < b.budget * 0.1 then 'warn' else '' end,
            'next', 'Moving money into or out of this account is a budget transfer, approved on the K12 Stack website by the Business Office.',
            'facts', jsonb_build_array(jsonb_build_array('Account', b.key), jsonb_build_array('Budget', business_app_money(b.budget)), jsonb_build_array('Encumbered', business_app_money(b.encumbered)),
                                       jsonb_build_array('Spent', business_app_money(b.spent)), jsonb_build_array('Available', business_app_money(b.available))))) order by b.key)
                  from budget_status b where b.fiscal_year = y.fiscal_year)) order by y.fiscal_year desc)
      from (select distinct fiscal_year from budget_status) y), '[]');
    sections := sections || jsonb_build_array(jsonb_build_object('title', 'Budget transfers', 'empty', 'No transfers have been asked for.',
        'rows', coalesce((select jsonb_agg(jsonb_strip_nulls(jsonb_build_object('id', t.id, 'title', format('Move %s', business_app_money(t.amount)),
            'detail', concat_ws(' to ', (select name from records where id = t.from_account), (select name from records where id = t.to_account)),
            'value', business_app_money(t.amount), 'status', t.status, 'tone', case t.status when 'Requested' then 'warn' when 'Denied' then 'bad' else 'ok' end,
            'next', case when t.status = 'Requested' and exists (select 1 from jsonb_array_elements(todos) x where x ->> 'kind' = 'Decide a budget transfer' and x ->> 'id' = t.id)
                              then 'Waiting on you: decide it on the K12 Stack website.'
                         when t.status = 'Requested' then 'Next step: the Business Office approves or denies it on the K12 Stack website. Whoever asked can''t.'
                         else format('%s by %s on %s.', t.status, coalesce((select full_name from people where id = t.decided_by), 'the Business Office'), business_app_day((t.decided_at at time zone 'UTC')::date)) end,
            'facts', jsonb_build_array(jsonb_build_array('From', (select name from records where id = t.from_account)), jsonb_build_array('To', (select name from records where id = t.to_account)),
                                       jsonb_build_array('Amount', business_app_money(t.amount)), jsonb_build_array('Why', t.reason),
                                       jsonb_build_array('Asked by', (select full_name from people where id = t.requested_by)), jsonb_build_array('Decision', t.decision_note)))) order by t.created_at desc)
          from budget_transfers t), '[]')),
      jsonb_build_object('title', 'Budget amendments', 'empty', 'No amendments yet. After the board adopts the budget, changes to it are made as amendments.',
        'rows', coalesce((select jsonb_agg(jsonb_strip_nulls(jsonb_build_object('id', m.id, 'title', m.kind, 'detail', m.reason, 'status', m.status,
            'tone', case m.status when 'Prepared' then 'warn' when 'Recorded' then 'ok' else '' end,
            'next', case when m.status = 'Prepared' then 'Next step: someone other than who prepared it records it on the K12 Stack website'
                                                       || case when m.needs_board then ', once the board has voted.' else '.' end
                         when m.status = 'Recorded' then format('Recorded on %s. The budget has moved.', business_app_day((m.recorded_at at time zone 'UTC')::date))
                         else 'Withdrawn. Nothing moved.' end,
            'facts', jsonb_build_array(jsonb_build_array('Fiscal year', m.fiscal_year::text), jsonb_build_array('Why', m.reason),
                                       jsonb_build_array('Board action', coalesce(m.board_action, case when m.needs_board then 'Needed' else 'Not needed' end)),
                                       jsonb_build_array('Prepared by', (select full_name from people where id = m.prepared_by))),
            'lines', (select jsonb_agg(jsonb_build_object('title', (select name from records where id = l.account), 'value', business_app_money(l.change)))
                        from budget_amendment_lines l where l.amendment = m.id))) order by m.prepared_at desc)
          from budget_amendments m), '[]')));

  -- ============================================================================================== Next year's budget
  elsif p_screen = 'Next year''s budget' then
    intro := 'Next year''s budget, built in versions before the board adopts it. A campus or department sees its own lines; finance sees all of them and the roll-up.';
    select * into v from budget_versions order by (status = 'Open') desc, fiscal_year desc, created_at desc limit 1;
    if v.id is null then
      nxt := 'Next step: Finance starts next year''s budget on the K12 Stack website.';
    else
      nxt := case when v.kind = 'Working' and v.status = 'Open' then 'Next step: Finance makes this the proposed budget on the K12 Stack website when the lines are ready. Asking for a change to a line happens there too.'
                  when v.kind = 'Proposed' and v.status = 'Open' then 'Next step: the board adopts it. Finance records the meeting, the notice and the adoption on the K12 Stack website.'
                  when v.kind = 'Adopted' then 'Adopted. Posting it and filing it with TEA are recorded on the K12 Stack website, by Finance.'
                  else 'This version is locked. Finance works on the next one on the K12 Stack website.' end;
      tiles := jsonb_build_array(
        jsonb_build_object('label', format('%s, fiscal year %s–%s', v.id, v.fiscal_year - 1, right(v.fiscal_year::text, 2)), 'value', v.kind || ', ' || lower(v.status)),
        jsonb_build_object('label', 'Lines', 'value', (select count(*) from budget_version_lines where version = v.id)::text),
        jsonb_build_object('label', 'Total', 'value', business_app_money((select coalesce(sum(amount), 0) from budget_version_lines where version = v.id))),
        jsonb_build_object('label', 'Asked for, with a reason', 'value', (select count(*) from budget_version_lines where version = v.id and justification is not null)::text));
      sections := jsonb_build_array(
        jsonb_build_object('title', 'Lines', 'empty', 'No lines you can see. A campus or department sees only its own organization''s lines.',
          'rows', coalesce((select jsonb_agg(jsonb_strip_nulls(jsonb_build_object('id', l.account::text || ':' || coalesce(l.organization, ''),
              'title', coalesce(a.name, 'Account'), 'detail', concat_ws(' · ', a.key, coalesce(o.name, l.organization)), 'value', business_app_money(l.amount),
              'next', case when v.status = 'Open' then 'Asking for a different amount happens on the K12 Stack website, with a reason.' else 'This version is locked.' end,
              'facts', jsonb_build_array(jsonb_build_array('Account', a.key), jsonb_build_array('Organization', coalesce(o.name, l.organization)),
                                         jsonb_build_array('Amount', business_app_money(l.amount)), jsonb_build_array('Why', l.justification),
                                         jsonb_build_array('Asked by', (select full_name from people where id = l.requested_by)),
                                         jsonb_build_array('Asked on', business_app_day((l.requested_at at time zone 'UTC')::date))))) order by a.key, l.organization)
            from budget_version_lines l left join records a on a.id = l.account left join budget_organizations o on o.code = l.organization
           where l.version = v.id), '[]')),
        jsonb_build_object('title', 'Roll-up by fund', 'empty', 'The roll-up is for finance.',
          'rows', coalesce((select jsonb_agg(jsonb_build_object('id', 'fund:' || r.key, 'title', coalesce(r.name, r.key), 'detail', r.lines || ' lines',
              'value', business_app_money(r.amount)) order by r.key)
            from budget_rollup(v.id) r where r.level = 'fund'), '[]')));
      if v.kind <> 'Working' then
        sections := sections || jsonb_build_array(jsonb_build_object('title', 'Adoption', 'empty', 'The checklist is not available.',
          'rows', coalesce((select jsonb_agg(jsonb_strip_nulls(jsonb_build_object('id', 'step:' || s.step, 'title', s.name, 'detail', s.law,
              'status', case when s.done then 'Done' when s.problem is not null then 'Needs attention' else 'Not yet' end,
              'tone', case when s.done then 'ok' when s.problem is not null then 'bad' else 'warn' end,
              'next', case when s.done then null else 'Recorded on the K12 Stack website, by Finance.' end,
              'facts', jsonb_build_array(jsonb_build_array('Date', business_app_day(s.on_date)), jsonb_build_array('Details', s.detail),
                                         jsonb_build_array('Problem', s.problem), jsonb_build_array('Note', s.note)))) order by s.step)
            from budget_adoption_steps(v.id) s), '[]')));
      end if;
    end if;

  -- ============================================================================================== Chart of accounts
  elsif p_screen = 'Chart of accounts' then
    intro := 'Every account code, with its state account code (fund, function, object, sub-object, organization, year and program intent), and the district''s coding rules.';
    nxt := 'Adding or changing an account code or a coding rule happens on the K12 Stack website, by Accounts Payable.';
    sections := jsonb_build_array(
      jsonb_build_object('title', 'Account codes', 'empty', 'No account codes yet.',
        'rows', coalesce((select jsonb_agg(jsonb_strip_nulls(jsonb_build_object('id', a.key, 'title', a.name, 'detail', a.key,
            'value', case when f.fund is not null then format('%s-%s-%s.%s-%s-%s%s', f.fund, f."function", f.object, f.sub, f.org, right(fyr::text, 1), f.pic) end,
            'status', case when exists (select 1 from budget_lines bl where bl.account = a.id) then 'Budgeted' end,
            'next', 'Changing an account happens on the K12 Stack website, by Accounts Payable.',
            'facts', jsonb_build_array(jsonb_build_array('Account', a.key), jsonb_build_array('Fund', f.fund), jsonb_build_array('Function', f."function"),
                                       jsonb_build_array('Object', f.object), jsonb_build_array('Sub-object', f.sub), jsonb_build_array('Organization', f.org),
                                       jsonb_build_array('Program intent', f.pic)))) order by a.key)
          from records a left join lateral jsonb_to_record(a.data -> 'fasrg') as f(fund text, "function" text, object text, sub text, org text, pic text) on true
         where a.kind = 'account_code'), '[]')),
      jsonb_build_object('title', 'Coding rules', 'footer', 'A requester says what they are buying; the rule picks the account. With no rule, Accounts Payable codes it.',
        'empty', 'No coding rules yet.',
        'rows', coalesce((select jsonb_agg(jsonb_strip_nulls(jsonb_build_object('id', c.id, 'title', c.category,
            'detail', concat_ws(' · ', coalesce(c.organization, 'Any place'), coalesce(c.funding, 'Any funding')),
            'value', (select key from records where id = c.account), 'status', case when c.active then 'Active' else 'Off' end,
            'facts', jsonb_build_array(jsonb_build_array('Buying', c.category), jsonb_build_array('Where', c.organization), jsonb_build_array('Paid from', c.funding),
                                       jsonb_build_array('Account', (select name from records where id = c.account)), jsonb_build_array('Note', c.note)))) order by c.category, c.id)
          from coding_rules c), '[]')));

  -- ============================================================================================== Requisitions
  elsif p_screen = 'Requisitions' then
    intro := 'Requests to buy. Each runs three checks in order: a contract with room left, the district and state competitive thresholds (Tex. Educ. Code § 44.031(a)), and budget.';
    nxt := 'Approving a requisition is done in Waiting on you with Face ID. Coding, returning, denying and sending one again happen on the K12 Stack website.';
    select jsonb_build_array(
      jsonb_build_object('label', 'Waiting for approval', 'value', count(*) filter (where status = 'Pending approval')::text,
                         'tone', case when count(*) filter (where status = 'Pending approval') > 0 then 'warn' else '' end),
      jsonb_build_object('label', 'Needs coding', 'value', count(*) filter (where status = 'Needs coding')::text),
      jsonb_build_object('label', 'Stopped or held', 'value', count(*) filter (where status ~ 'Stopped|Held')::text,
                         'tone', case when count(*) filter (where status ~ 'Stopped|Held') > 0 then 'bad' else '' end),
      jsonb_build_object('label', 'Purchase order issued', 'value', count(*) filter (where status = 'PO issued')::text))
      into tiles from requisitions;
    sections := jsonb_build_array(jsonb_build_object('title', 'Requisitions', 'empty', 'No requisitions you can see.',
      'rows', coalesce((select jsonb_agg(x.r order by x.waiting desc, x.created desc) from (
        select q.created_at created, t.t is not null waiting, jsonb_strip_nulls(jsonb_build_object('id', q.id, 'title', q.title,
          'detail', concat_ws(' · ', q.id, (select name from records where id = q.vendor), (select full_name from people where id = q.requested_by)),
          'value', business_app_money(q.amount), 'status', q.status,
          'tone', case when q.status ~ 'Stopped|Held' then 'bad' when q.status in ('Pending approval', 'Needs coding', 'Returned', 'Awaiting department approval') then 'warn'
                       when q.status = 'PO issued' then 'ok' else '' end,
          'next', case when t.t is not null and (t.t ->> 'face_id')::boolean then 'Waiting on you: approve it in Waiting on you.'
                       when t.t is not null then format('Waiting on you: %s on the K12 Stack website.', lower(t.t ->> 'kind'))
                       when q.status = 'Pending approval' and q.dept_approved_by is null
                         then format('Next step: the %s approver approves it, with Face ID on their phone or on the K12 Stack website.',
                                     coalesce((select name from org_units where id = q.department), 'department''s'))
                       when q.status = 'Pending approval' then 'Next step: Purchasing approves it, with Face ID on the phone or on the K12 Stack website.'
                       when q.status = 'Awaiting department approval' then 'Next step: the department head approves it on the K12 Stack website.'
                       when q.status = 'Needs coding' then 'Next step: Accounts Payable chooses the account on the K12 Stack website. No coding rule covers it.'
                       when q.status = 'Returned' then format('Next step: %s fixes it and sends it again on the K12 Stack website.',
                                                              coalesce((select full_name from people where id = q.requested_by), 'the requester'))
                       when q.status = 'Stopped: over budget' then 'Next step: the Business Office approves a budget transfer on the K12 Stack website, then it is sent again.'
                       when q.status in ('Stopped: contract expired', 'Stopped: over contract limit') then 'Next step: Purchasing renews or raises the contract on the K12 Stack website.'
                       when q.status = 'Held: procurement needed' then 'Next step: Purchasing runs a procurement (quotes, bids or proposals) on the K12 Stack website.'
                       when q.status = 'PO issued' then format('Done: %s is issued. The department that asked receives it on the K12 Stack website.',
                                                               coalesce((select o.id from purchase_orders o where o.requisition = q.id order by o.issued_at desc limit 1), 'the purchase order'))
                       when q.status = 'Denied' then 'Closed: it was denied.' end,
          'todo', case when (t.t ->> 'face_id')::boolean then t.t ->> 'todo' end,
          'facts', jsonb_build_array(jsonb_build_array('Requisition', q.id), jsonb_build_array('Amount', business_app_money(q.amount)),
                                     jsonb_build_array('Vendor', (select name from records where id = q.vendor)),
                                     jsonb_build_array('Account', (select name from records where id = q.account)),
                                     jsonb_build_array('Department', (select name from org_units where id = q.department)),
                                     jsonb_build_array('Requested by', (select full_name from people where id = q.requested_by)),
                                     jsonb_build_array('Asked on', business_app_day((q.created_at at time zone 'UTC')::date)),
                                     jsonb_build_array('Check result', q.note),
                                     jsonb_build_array('Department approval', case when q.dept_approved_by is not null then
                                        format('%s, %s', (select full_name from people where id = q.dept_approved_by), business_app_day((q.dept_approved_at at time zone 'UTC')::date)) end),
                                     jsonb_build_array('Contract', (select key from records where id = q.contract))))) r
          from requisitions q
          left join lateral (select x t from jsonb_array_elements(todos) x where x ->> 'id' = q.id and x ->> 'kind' in ('Approve a requisition', 'Code a requisition') limit 1) t on true) x), '[]')));

  -- ============================================================================================== Purchase orders
  elsif p_screen = 'Purchase orders' then
    intro := 'Approving a requisition issues the purchase order and sets the budget aside. The department that asked receives it, never the approver.';
    nxt := 'Receiving an order, changing its amount and releasing against a blanket order happen on the K12 Stack website.';
    select jsonb_build_array(
      jsonb_build_object('label', 'Issued, not received', 'value', count(*) filter (where status = 'Issued')::text),
      jsonb_build_object('label', 'Received', 'value', count(*) filter (where status = 'Received')::text),
      jsonb_build_object('label', 'Open value', 'value', business_app_money(coalesce(sum(amount) filter (where status = 'Issued'), 0))))
      into tiles from purchase_orders;
    sections := jsonb_build_array(jsonb_build_object('title', 'Purchase orders', 'empty', 'No purchase orders you can see.',
      'rows', coalesce((select jsonb_agg(jsonb_strip_nulls(jsonb_build_object('id', o.id, 'title', coalesce((select name from records where id = o.vendor), 'Vendor'),
          'detail', concat_ws(' · ', o.id, (select name from records where id = o.account)), 'value', business_app_money(o.amount),
          'status', o.status || case when o.blanket then ', blanket' else '' end,
          'tone', case o.status when 'Issued' then 'warn' when 'Received' then 'ok' else '' end,
          'next', case o.status
                    when 'Issued' then format('Next step: %s receives it on the K12 Stack website, with a photo of the packing slip.',
                                              coalesce('the ' || (select name from org_units where id = o.department) || ' department', 'the department that asked'))
                    when 'Received' then format('Received %s. Next step: Accounts Payable matches the invoice on the K12 Stack website.', business_app_day((o.received_at at time zone 'UTC')::date))
                    when 'Closed' then 'Closed: received and paid.'
                    else 'Cancelled.' end,
          'facts', jsonb_build_array(jsonb_build_array('Order', o.id), jsonb_build_array('Amount', business_app_money(o.amount)), jsonb_build_array('Requisition', o.requisition),
                                     jsonb_build_array('Account', (select name from records where id = o.account)),
                                     jsonb_build_array('Contract', (select key from records where id = o.contract)),
                                     jsonb_build_array('Board item', (select board_action from contract_terms where contract = o.contract)),
                                     jsonb_build_array('Approved by', (select full_name from people where id = o.issued_by)),
                                     jsonb_build_array('Issued', business_app_day((o.issued_at at time zone 'UTC')::date)),
                                     jsonb_build_array('Received by', (select full_name from people where id = o.received_by)),
                                     jsonb_build_array('Blanket order ends', business_app_day(o.blanket_ends))),
          'lines', (select jsonb_agg(l.j order by l.w) from (
                      select c.approved_at w, jsonb_build_object('title', 'Change order ' || c.id, 'detail', c.reason, 'value', business_app_money(c.difference)) j
                        from po_change_orders c where c.po = o.id
                      union all
                      select r.released_at, jsonb_build_object('title', 'Release ' || r.id, 'detail', r.description, 'value', business_app_money(r.amount))
                        from po_releases r where r.po = o.id) l))) order by o.issued_at desc)
        from purchase_orders o), '[]')));

  -- ============================================================================================== Contracts
  elsif p_screen = 'Contracts' then
    intro := 'Board-approved limits and terms. A requisition under a contract is checked against what is left, and stops if it would go over or the contract has ended.';
    nxt := 'Adding a contract, a cooperative contract or a renewal happens on the K12 Stack website, by Purchasing. Signatures go through Signatures.';
    sections := jsonb_build_array(jsonb_build_object('title', 'Contracts', 'empty', 'No contracts yet.',
      'rows', coalesce((select jsonb_agg(jsonb_strip_nulls(jsonb_build_object('id', c.key, 'title', c.key || ' ' || coalesce(c.what, ''), 'detail', c.vendor,
          'value', business_app_money(c.remaining) || ' left', 'status', c.state,
          'tone', case when c.state = 'Active' then 'ok' when c.state ~* 'ended|expired' then 'bad' else 'warn' end,
          'next', case when c.state = 'Active' then 'In force. A renewal or a new limit is recorded on the K12 Stack website, by Purchasing, after the board acts.'
                       else 'Next step: Purchasing renews it or puts the next one out for bids, on the K12 Stack website.' end,
          'facts', jsonb_build_array(jsonb_build_array('Vendor', c.vendor), jsonb_build_array('Method', c.method),
                                     jsonb_build_array('Cooperative', (select cooperative || ' ' || coop_contract_no from cooperative_contracts where contract = c.contract)),
                                     jsonb_build_array('Board limit', business_app_money(c.nte)), jsonb_build_array('Used', business_app_money(c.used)), jsonb_build_array('Left', business_app_money(c.remaining)),
                                     jsonb_build_array('Term', concat_ws(' to ', business_app_day(c.starts), business_app_day(c.ends))), jsonb_build_array('Board action', c.board_action)))) order by c.ends, c.key)
        from contract_status c), '[]')));

  -- ============================================================================================== Procurements
  elsif p_screen = 'Procurements' then
    intro := 'Quotes, bids and proposals, from the held requisition to the board-approved contract. The method is the district''s choice; the law''s timing and award factors are shown beside each step.';
    nxt := 'Starting a procurement, recording responses, scoring and the award happen on the K12 Stack website, by Purchasing and the evaluation committee.';
    select jsonb_build_array(
      jsonb_build_object('label', 'Requisitions waiting for a procurement', 'value', (select count(*) from requisitions where status = 'Held: procurement needed' and solicitation is null)::text,
                         'tone', case when exists (select 1 from requisitions where status = 'Held: procurement needed' and solicitation is null) then 'bad' else '' end),
      jsonb_build_object('label', 'Open', 'value', (select count(*) from solicitations where status = 'Open')::text),
      jsonb_build_object('label', 'Awarded, waiting for the board', 'value', (select count(*) from solicitations where status = 'Awarded')::text))
      into tiles;
    sections := jsonb_build_array(
      jsonb_build_object('title', 'Procurements', 'empty', 'No procurements you can see. A requisition held for one is listed below.',
        'rows', coalesce((select jsonb_agg(jsonb_strip_nulls(jsonb_build_object('id', s.id, 'title', s.title,
            'detail', concat_ws(' · ', s.id, s.method, case when s.federal then 'federal funds' end, case when s.requisition is not null then 'for ' || s.requisition end),
            'value', business_app_money(s.estimate), 'status', s.status,
            'tone', case s.status when 'Open' then 'warn' when 'Awarded' then 'warn' when 'Contracted' then 'ok' else '' end,
            'next', case s.status
                      when 'Open' then case when s.due_at is not null and s.due_at > now() then format('Responses are due %s. Purchasing records them on the K12 Stack website; the committee scores them there.', business_app_day((s.due_at at time zone 'UTC')::date))
                                            else 'Next step: the committee scores the responses and Purchasing awards it, on the K12 Stack website. The only person who scored can''t award.' end
                      when 'Awarded' then 'Next step: the board approves the contract, then Purchasing records it on the K12 Stack website.'
                      when 'Contracted' then 'Done: the contract is recorded.'
                      else 'Cancelled.' end,
            'facts', jsonb_build_array(jsonb_build_array('Method', s.method), jsonb_build_array('Estimate', business_app_money(s.estimate)), jsonb_build_array('For requisition', s.requisition),
                                       jsonb_build_array('Notices', concat_ws(' and ', business_app_day(s.first_notice_on), business_app_day(s.second_notice_on))),
                                       jsonb_build_array('Due', business_app_day((s.due_at at time zone 'UTC')::date)),
                                       jsonb_build_array('Responses', (select count(*) from solicitation_responses r where r.solicitation = s.id)::text),
                                       jsonb_build_array('Awarded to', (select name from records where id = s.award_vendor)), jsonb_build_array('Award', business_app_money(s.award_amount)),
                                       jsonb_build_array('Board action', s.board_action)))) order by s.created_at desc)
          from solicitations s), '[]')),
      jsonb_build_object('title', 'Requisitions waiting for a procurement', 'empty', 'None. A requisition that reaches a competitive threshold without a contract waits here.',
        'rows', coalesce((select jsonb_agg(jsonb_strip_nulls(jsonb_build_object('id', q.id, 'title', q.title, 'detail', concat_ws(' · ', q.id, (select name from records where id = q.vendor)),
            'value', business_app_money(q.amount), 'status', 'Held', 'tone', 'bad',
            'next', case when q.solicitation is null then 'Next step: Purchasing starts a procurement for it on the K12 Stack website.'
                         else 'In procurement ' || q.solicitation || '.' end)) order by q.created_at)
          from requisitions q where q.status = 'Held: procurement needed'), '[]')));

  -- ============================================================================================== Vendors
  elsif p_screen = 'Vendors' then
    intro := 'Compliance paperwork on file and twelve months of orders. Spending that would reach a competitive threshold without a contract holds the requisition.';
    nxt := 'Adding a vendor, recording paperwork and changing how a vendor is paid happen on the K12 Stack website, by Purchasing. Bank details are verified on the website.';
    sections := jsonb_build_array(jsonb_build_object('title', 'Vendors', 'empty', 'No vendors yet.',
      'rows', coalesce((select jsonb_agg(jsonb_strip_nulls(jsonb_build_object('id', s.key, 'title', s.name,
          'detail', concat_ws(' · ', s.key, s.basis, s.active_contracts || case when s.active_contracts = 1 then ' contract' else ' contracts' end),
          'value', business_app_money(s.po_12mo), 'status', case when p.payment_hold is not null then 'Payments held' when not s.w9_on_file then 'W-9 missing' else 'W-9 on file' end,
          'tone', case when p.payment_hold is not null or not s.w9_on_file then 'bad' else 'ok' end,
          'next', case when p.payment_hold is not null then 'Payments are held until a second person verifies the vendor''s bank details on the K12 Stack website.'
                       when not s.w9_on_file then 'Next step: Purchasing records the W-9 on the K12 Stack website, and someone else verifies it.'
                       else 'Bank details are verified on the website.' end,
          'facts', jsonb_build_array(jsonb_build_array('How we buy', s.basis), jsonb_build_array('W-9', case when s.w9_on_file then 'On file' else 'Missing' end),
                                     jsonb_build_array('Conflict of interest questionnaire', case when s.ciq_on_file then 'On file' else 'Missing' end),
                                     jsonb_build_array('Exempt', case when s.exempt then 'Yes' end),
                                     jsonb_build_array('Contracts', s.active_contracts::text), jsonb_build_array('Orders, 12 months', business_app_money(s.po_12mo)),
                                     jsonb_build_array('Paid by', case p.payment_method when 'ach' then 'ACH' when 'card' then 'Card' else 'Check' end),
                                     jsonb_build_array('Bank details', 'On the website only')),
          'lines', (select jsonb_agg(jsonb_strip_nulls(jsonb_build_object('title', case c.kind when 'w9' then 'W-9' when 'insurance' then 'Insurance certificate'
                                                                        when 'conflict_disclosure' then 'Conflict of interest disclosure'
                                                                        when 'interested_parties' then 'Certificate of interested parties' else c.kind end,
                                                       'detail', case when c.expires is not null then 'Expires ' || business_app_day(c.expires) end,
                                                       'value', case when c.status = 'On file' and c.expires < today then 'Expired'
                                                                     when c.status = 'On file' and c.verified_by is null then 'On file, not verified' else c.status end)) order by c.kind)
                      from vendor_compliance c where c.vendor = s.vendor))) order by s.name)
        from vendor_status s left join vendor_profiles p on p.vendor = s.vendor), '[]')));

  -- ============================================================================================== Inventory
  elsif p_screen = 'Inventory' then
    intro := 'Stock by item and location. Parts issued to work orders come out on their own; at the reorder point Purchasing is told.';
    nxt := 'Counting, moving and reordering stock happen on the K12 Stack website, by Purchasing.';
    select jsonb_build_array(
      jsonb_build_object('label', 'Items', 'value', count(*)::text),
      jsonb_build_object('label', 'At or under the reorder point', 'value', count(*) filter (where on_hand <= reorder_point)::text,
                         'tone', case when count(*) filter (where on_hand <= reorder_point) > 0 then 'warn' else '' end),
      jsonb_build_object('label', 'Value on hand', 'value', business_app_money(coalesce(sum(on_hand * coalesce(unit_cost, 0)), 0))))
      into tiles from inventory;
    sections := jsonb_build_array(jsonb_build_object('title', 'Stock', 'empty', 'No stock you can see.',
      'rows', coalesce((select jsonb_agg(jsonb_strip_nulls(jsonb_build_object('id', i.item::text || ':' || coalesce(i.location::text, ''),
          'title', coalesce(it.name, 'Item'), 'detail', concat_ws(' · ', it.key, l.name), 'value', trim_scale(i.on_hand)::text || ' on hand',
          'status', case when i.on_hand <= i.reorder_point then 'Reorder' end, 'tone', case when i.on_hand <= i.reorder_point then 'warn' else '' end,
          'next', case when i.on_hand <= i.reorder_point then 'At the reorder point. Next step: Purchasing orders more on the K12 Stack website.'
                       else 'Stock is above the reorder point.' end,
          'facts', jsonb_build_array(jsonb_build_array('Where', l.name), jsonb_build_array('On hand', trim_scale(i.on_hand)::text),
                                     jsonb_build_array('Reorder at', trim_scale(i.reorder_point)::text), jsonb_build_array('Reorder amount', trim_scale(i.reorder_qty)::text),
                                     jsonb_build_array('Unit cost', business_app_money(i.unit_cost))))) order by it.name, l.name)
        from inventory i left join records it on it.id = i.item left join records l on l.id = i.location), '[]')));

  -- ============================================================================================== Cards and travel
  elsif p_screen = 'Cards and travel' then
    intro := 'Purchasing card statements, travel requests and expense reports. A cardholder codes each line with a receipt and someone else approves; travel is approved by the traveler''s supervisor.';
    nxt := 'A supervisor approves a mileage or expense report in Waiting on you with Face ID. Cards, statements, travel requests and the rest happen on the K12 Stack website.';
    sections := jsonb_build_array(
      jsonb_build_object('title', 'Expense and mileage reports', 'empty', 'No expense reports you can see.',
        'rows', coalesce((select jsonb_agg(x.r order by x.waiting desc, x.created desc) from (
          select e.created_at created, t.t is not null waiting, jsonb_strip_nulls(jsonb_build_object('id', e.id,
            'title', case when e.mileage_month is not null then format('%s mileage', to_char(e.mileage_month, 'FMMonth YYYY')) else 'Expense report ' || e.id end,
            'detail', concat_ws(' · ', e.id, (select full_name from people where id = e.traveler)),
            'value', business_app_money((select coalesce(sum(l.amount), 0) from expense_lines l where l.report = e.id)), 'status', e.status,
            'tone', case e.status when 'Submitted' then 'warn' when 'Returned' then 'warn' when 'Approved' then 'ok' else '' end,
            'next', case when t.t is not null then 'Waiting on you: approve it in Waiting on you.'
                         when e.status = 'Submitted' then 'Next step: the traveler''s supervisor approves it, with Face ID on their phone or on the K12 Stack website.'
                         when e.status in ('Draft', 'Returned') then format('Next step: %s finishes it and sends it in.', coalesce((select full_name from people where id = e.traveler), 'the traveler'))
                         else format('Approved by %s. Accounts Payable pays it in a payment run on the K12 Stack website.', coalesce((select full_name from people where id = e.decided_by), 'the supervisor')) end,
            'todo', t.t ->> 'todo',
            'facts', jsonb_build_array(jsonb_build_array('Traveler', (select full_name from people where id = e.traveler)), jsonb_build_array('For trip', e.travel),
                                       jsonb_build_array('Account', (select name from records where id = e.account)),
                                       jsonb_build_array('Sent in', business_app_day((e.submitted_at at time zone 'UTC')::date)),
                                       jsonb_build_array('Decided by', (select full_name from people where id = e.decided_by)), jsonb_build_array('Invoice', e.invoice),
                                       jsonb_build_array('Note', e.note)),
            'lines', (select jsonb_agg(jsonb_strip_nulls(jsonb_build_object('title', l.kind || ', ' || business_app_day(l.on_date), 'detail', l.description,
                                                                             'value', business_app_money(l.amount))) order by l.line)
                        from expense_lines l where l.report = e.id))) r
          from expense_reports e
          left join lateral (select x t from jsonb_array_elements(todos) x where x ->> 'kind' = 'Approve a report' and x ->> 'id' = e.id limit 1) t on true) x), '[]')),
      jsonb_build_object('title', 'Travel', 'empty', 'No trips you can see.',
        'rows', coalesce((select jsonb_agg(jsonb_strip_nulls(jsonb_build_object('id', t.id, 'title', t.purpose,
            'detail', concat_ws(' · ', t.destination, (select full_name from people where id = t.traveler)), 'value', business_app_money(t.estimate), 'status', t.status,
            'tone', case t.status when 'Requested' then 'warn' when 'Approved' then 'ok' else 'bad' end,
            'next', case t.status when 'Requested' then 'Next step: the traveler''s supervisor or Accounts Payable approves it on the K12 Stack website.'
                                  else format('%s by %s.', t.status, coalesce((select full_name from people where id = t.decided_by), 'the approver')) end,
            'facts', jsonb_build_array(jsonb_build_array('Traveler', (select full_name from people where id = t.traveler)), jsonb_build_array('Where', t.destination),
                                       jsonb_build_array('Dates', concat_ws(' to ', business_app_day(t.starts), business_app_day(t.ends))), jsonb_build_array('Estimate', business_app_money(t.estimate)),
                                       jsonb_build_array('Account', (select name from records where id = t.account)), jsonb_build_array('Note', t.note)))) order by t.created_at desc)
          from travel_requests t), '[]')),
      jsonb_build_object('title', 'Card statements', 'footer', 'Card numbers stay on the website.', 'empty', 'No card statements you can see.',
        'rows', coalesce((select jsonb_agg(jsonb_strip_nulls(jsonb_build_object('id', s.id, 'title', 'Statement ' || s.id,
            'detail', concat_ws(' · ', (select full_name from people where id = c.holder), 'period ending ' || business_app_day(s.period_end)),
            'value', business_app_money((select coalesce(sum(l.amount), 0) from card_lines l where l.statement = s.id)), 'status', s.status,
            'tone', case s.status when 'Imported' then 'warn' else 'ok' end,
            'next', case s.status when 'Imported' then format('Next step: %s codes each line with a receipt, then someone else approves the statement, on the K12 Stack website.',
                                                              coalesce((select full_name from people where id = c.holder), 'the cardholder'))
                                  else format('Approved by %s. Each account became an invoice to the bank.', coalesce((select full_name from people where id = s.approved_by), 'the approver')) end,
            'facts', jsonb_build_array(jsonb_build_array('Cardholder', (select full_name from people where id = c.holder)), jsonb_build_array('Card limit', business_app_money(c.card_limit)),
                                       jsonb_build_array('Period ending', business_app_day(s.period_end)),
                                       jsonb_build_array('Lines coded', format('%s of %s', (select count(*) from card_lines l where l.statement = s.id and l.account is not null),
                                                                                         (select count(*) from card_lines l where l.statement = s.id)))),
            'lines', (select jsonb_agg(jsonb_strip_nulls(jsonb_build_object('title', l.merchant, 'detail', concat_ws(' · ', business_app_day(l.posted_on),
                                                                               coalesce((select key from records where id = l.account), 'Not coded'), l.purpose),
                                                                             'value', business_app_money(l.amount))) order by l.line)
                        from card_lines l where l.statement = s.id))) order by s.imported_at desc)
          from card_statements s left join purchasing_cards c on c.id = s.card), '[]')));

  -- ============================================================================================== Payments by year
  elsif p_screen = 'Payments by year' then
    intro := 'What the district paid each vendor in a calendar year: released payments that were not voided, by the date paid. A worksheet only.';
    nxt := 'This is a worksheet. Which payments are reportable, and any form, are decided on the K12 Stack website by Accounts Payable; tax ids stay there.';
    sections := coalesce((select jsonb_agg(jsonb_build_object('title', y::text, 'empty', format('No payments in %s.', y),
        'rows', coalesce((select jsonb_agg(jsonb_strip_nulls(jsonb_build_object('id', y || ':' || p.vendor_key, 'title', p.vendor_name, 'detail', p.vendor_key,
            'value', business_app_money(p.total), 'status', p.payments || case when p.payments = 1 then ' payment' else ' payments' end,
            'tone', case when p.flags is not null and p.flags <> '' then 'warn' else '' end,
            'next', 'A worksheet only. Nothing is filed from here.',
            'facts', jsonb_build_array(jsonb_build_array('Payments', p.payments::text), jsonb_build_array('Total', business_app_money(p.total)),
                                       jsonb_build_array('Paid by card', business_app_money(nullif(p.card_total, 0))), jsonb_build_array('Tax classification', p.tax_classification),
                                       jsonb_build_array('To check', nullif(p.flags, ''))))) order by p.total desc, p.vendor_name)
          from vendor_payments_by_year(y) p), '[]')) order by y desc)
      from unnest(array[extract(year from today)::int, extract(year from today)::int - 1]) y), '[]');

  -- ============================================================================================== General ledger
  elsif p_screen = 'General ledger' then
    intro := 'Every encumbrance, liquidation and expense by budget account, posted by events from Purchasing and Accounts Payable. Nothing here is typed in by hand.';
    nxt := 'Closing a month happens on the K12 Stack website, by Accounts Payable, once nothing blocks it. Journal entries are posted there too.';
    -- A blocker names a bank account by its last four digits on the website; the phone names it without them.
    sections := jsonb_build_array(
      jsonb_build_object('title', 'This month', 'empty', 'Nothing blocks closing this month.',
        'rows', coalesce((select jsonb_agg(jsonb_strip_nulls(jsonb_build_object('id', 'blocker:' || b.key, 'title', regexp_replace(b.sentence, ' ending [0-9]{4}', '', 'g'), 'value', trim_scale(b.count)::text, 'tone', 'warn',
            'next', 'Cleared on the K12 Stack website before the month can close.')) order by b.key)
          from period_blockers(date_trunc('month', today)::date) b), '[]')),
      jsonb_build_object('title', 'Months', 'empty', 'No month of this fiscal year has been closed yet.',
        'rows', coalesce((select jsonb_agg(jsonb_strip_nulls(jsonb_build_object('id', 'month:' || p.month_start, 'title', to_char(p.month_start, 'FMMonth YYYY'), 'status', p.status,
            'tone', case p.status when 'Closed' then 'ok' else 'warn' end,
            'next', case p.status when 'Closed' then format('Closed by %s on %s.', coalesce((select full_name from people where id = p.closed_by), 'Accounts Payable'), business_app_day((p.closed_at at time zone 'UTC')::date))
                                  else format('Reopened: %s. Closing it again happens on the K12 Stack website.', coalesce(p.reopen_reason, 'no reason given')) end)) order by p.month_start)
          from fiscal_periods p where p.fiscal_year = fyr), '[]')),
      jsonb_build_object('title', 'Ledger entries', 'footer', 'The newest 200.', 'empty', 'No ledger entries you can see.',
        'rows', coalesce((select jsonb_agg(x.r order by x.c desc, x.i desc) from (
          select l.created_at c, l.id i, jsonb_strip_nulls(jsonb_build_object('id', l.id::text, 'title', coalesce(a.name, 'Account'),
            'detail', concat_ws(' · ', l.kind, l.source, business_app_day((l.created_at at time zone 'UTC')::date)), 'value', business_app_money(l.amount), 'status', l.kind,
            'facts', jsonb_build_array(jsonb_build_array('Account', a.key), jsonb_build_array('What', l.kind), jsonb_build_array('Amount', business_app_money(l.amount)),
                                       jsonb_build_array('From', l.source), jsonb_build_array('Fiscal year', l.fiscal_year::text),
                                       jsonb_build_array('Posted', business_app_day((l.created_at at time zone 'UTC')::date))))) r
            from ledger l left join records a on a.id = l.account order by l.created_at desc, l.id desc limit 200) x), '[]')));

  -- ============================================================================================== Financial statements
  elsif p_screen = 'Financial statements' then
    intro := 'What the journal adds up to for each fund: the trial balance, the balance sheet as of today, and budget to actual. Drafts are not included.';
    nxt := 'The entries behind these statements are posted on the K12 Stack website, by Accounts Payable. Each amount there opens the entries behind it.';
    sections := jsonb_build_array(
      jsonb_build_object('title', 'Balance sheet by fund', 'empty', 'Nothing posted yet.',
        'rows', coalesce((select jsonb_agg(jsonb_strip_nulls(jsonb_build_object('id', 'fund:' || t.fund, 'title', 'Fund ' || t.fund,
            'detail', format('Debits %s, credits %s', business_app_money(t.debits), business_app_money(t.credits)),
            'value', case when t.difference = 0 then 'In balance' else 'Off by ' || business_app_money(t.difference) end,
            'tone', case when t.difference = 0 then 'ok' else 'bad' end,
            'next', case when t.difference = 0 then 'Debits equal credits.' else 'Next step: Accounts Payable finds and fixes the entry on the K12 Stack website.' end,
            'facts', jsonb_build_array(jsonb_build_array('Debits', business_app_money(t.debits)), jsonb_build_array('Credits', business_app_money(t.credits)),
                                       jsonb_build_array('Difference', business_app_money(t.difference))),
            'lines', (select jsonb_agg(jsonb_build_object('title', s.account_name, 'detail', s.section, 'value', business_app_money(s.amount)) order by s.section, s.account_key)
                        from fund_balance_sheet(t.fund, today) s))) order by t.fund)
          from trial_balance_check(null) t), '[]')),
      jsonb_build_object('title', format('Budget to actual, fiscal year %s–%s', fyr - 1, right(fyr::text, 2)), 'empty', 'No budget for this fiscal year.',
        'rows', coalesce((select jsonb_agg(jsonb_strip_nulls(jsonb_build_object('id', 'bva:' || b.fund || ':' || coalesce(b.function_code, ''),
            'title', format('Fund %s, function %s', b.fund, coalesce(b.function_code, 'none')), 'detail', 'Budget ' || business_app_money(b.budget),
            'value', business_app_money(b.remaining) || ' left', 'tone', case when b.remaining < 0 then 'bad' else '' end,
            'facts', jsonb_build_array(jsonb_build_array('Budget', business_app_money(b.budget)), jsonb_build_array('Encumbered', business_app_money(b.encumbered)),
                                       jsonb_build_array('Actual', business_app_money(b.actual)), jsonb_build_array('Left', business_app_money(b.remaining))))) order by b.fund, b.function_code)
          from budget_to_actual(fyr, today) b), '[]')));

  -- ============================================================================================== Year end
  elsif p_screen = 'Year end' then
    intro := 'Closing a fiscal year moves each fund''s revenue and spending into its fund balance and starts the next year. Open orders roll forward, and goods received but not billed are accrued.';
    nxt := 'Closing, reopening, accruing and rolling orders forward happen on the K12 Stack website, by the Finance chief.';
    sections := jsonb_build_array(jsonb_build_object('title', 'Fiscal years', 'empty', 'No fiscal year yet.',
      'rows', coalesce((select jsonb_agg(jsonb_strip_nulls(jsonb_build_object('id', 'fy:' || y.fy, 'title', format('Fiscal year %s–%s', y.fy - 1, right(y.fy::text, 2)),
          'detail', format('July 1, %s to June 30, %s', y.fy - 1, y.fy), 'status', coalesce(f.status, 'Open'),
          'tone', case coalesce(f.status, 'Open') when 'Closed' then 'ok' when 'Open' then '' else 'warn' end,
          'next', case when f.status = 'Closed' then format('Closed by %s on %s. Reopening it happens on the K12 Stack website, with a reason.',
                                                            coalesce((select full_name from people where id = f.closed_by), 'the Finance chief'), business_app_day((f.closed_at at time zone 'UTC')::date))
                       when f.status = 'Adjusting' then 'Open for adjusting entries. Next step: the Finance chief closes it on the K12 Stack website.'
                       when f.status = 'Reopened' then format('Reopened: %s. Next step: the Finance chief closes it again on the K12 Stack website.', coalesce(f.reopen_reason, 'no reason given'))
                       when y.fy < fyr then 'Next step: the Finance chief closes it on the K12 Stack website, once June''s books are closed.'
                       else 'The year in progress. It is closed after June 30.' end,
          'facts', jsonb_build_array(jsonb_build_array('Status', coalesce(f.status, 'Open')), jsonb_build_array('Moved to fund balance', business_app_money(f.to_fund_balance)),
                                     jsonb_build_array('Closing entries', array_to_string(f.entries, ', ')), jsonb_build_array('Note', f.note)))) order by y.fy desc)
        from (select fiscal_year fy from fiscal_years union select fyr union select fyr - 1) y left join fiscal_years f on f.fiscal_year = y.fy), '[]')));

  -- ============================================================================================== Receipts
  elsif p_screen = 'Receipts' then
    intro := 'Money the district has received, the deposits that take it to the bank, and receipts waiting to be deposited.';
    nxt := 'Recording a receipt and a deposit happens on the K12 Stack website, by Accounts Payable.';
    sections := jsonb_build_array(
      jsonb_build_object('title', 'Waiting to be deposited', 'empty', 'Every receipt is in a deposit.',
        'rows', coalesce((select jsonb_agg(jsonb_strip_nulls(jsonb_build_object('id', u.id, 'title', coalesce(u.payer, 'Receipt ' || u.id),
            'detail', concat_ws(' · ', u.id, u.method, business_app_day(u.received_on)), 'value', business_app_money(u.amount),
            'status', u.days_held || case when u.days_held = 1 then ' day held' else ' days held' end, 'tone', case when u.past_district_rule then 'bad' else 'warn' end,
            'next', case when u.deposit is not null then format('In deposit %s, not recorded yet. Next step: Accounts Payable records it on the K12 Stack website.', u.deposit)
                         else 'Next step: Accounts Payable puts it in a deposit on the K12 Stack website.' end,
            'facts', jsonb_build_array(jsonb_build_array('From', u.payer), jsonb_build_array('How', u.method), jsonb_build_array('Received', business_app_day(u.received_on)),
                                       jsonb_build_array('Account', u.account), jsonb_build_array('Fund', u.fund), jsonb_build_array('What', u.description)))) order by u.received_on, u.id)
          from undeposited_receipts() u), '[]')),
      jsonb_build_object('title', 'Deposits', 'empty', 'No deposits yet.',
        'rows', coalesce((select jsonb_agg(jsonb_strip_nulls(jsonb_build_object('id', d.id, 'title', 'Deposit ' || d.id,
            'detail', concat_ws(' · ', (select name from records where id = d.bank_account), business_app_day(d.deposit_date)),
            'value', business_app_money((d_state.s ->> 'total')::numeric), 'status', d.status, 'tone', case d.status when 'Recorded' then 'ok' else 'warn' end,
            'next', case d.status when 'Recorded' then format('Recorded by %s on %s.', coalesce((select full_name from people where id = d.recorded_by), 'Accounts Payable'),
                                                               business_app_day((d.recorded_at at time zone 'UTC')::date))
                                  else 'Next step: Accounts Payable records it on the K12 Stack website, with the bank''s slip.' end,
            'facts', jsonb_build_array(jsonb_build_array('Bank account', (select name from records where id = d.bank_account)), jsonb_build_array('Date', business_app_day(d.deposit_date)),
                                       jsonb_build_array('Slip', d.slip_reference), jsonb_build_array('Journal entry', d.entry), jsonb_build_array('Note', d.note)),
            'lines', (select jsonb_agg(jsonb_strip_nulls(jsonb_build_object('title', coalesce(x ->> 'payer', x ->> 'id'), 'detail', concat_ws(' · ', x ->> 'method', x ->> 'description'),
                                                                             'value', business_app_money((x ->> 'amount')::numeric))))
                        from jsonb_array_elements(d_state.s -> 'receipts') x))) order by d.deposit_date desc, d.id desc)
          from deposits d cross join lateral (select deposit_state(d.id) s offset 0) d_state), '[]')));

  -- ============================================================================================== Receivables
  elsif p_screen = 'Receivables' then
    intro := 'Money outside parties owe the district. A bill posts the receivable and the revenue; a receipt coded to it clears it. Rental charges come from Facility Rentals.';
    nxt := 'Billing, applying a receipt and writing a balance off happen on the K12 Stack website, by Accounts Payable.';
    select jsonb_build_array(
      jsonb_build_object('label', 'Open', 'value', count(*)::text),
      jsonb_build_object('label', 'Owed', 'value', business_app_money(coalesce(sum(balance), 0))),
      jsonb_build_object('label', 'Past due', 'value', business_app_money(coalesce(sum(balance) filter (where due_on < today), 0)),
                         'tone', case when count(*) filter (where due_on < today) > 0 then 'bad' else '' end))
      into tiles from receivables_aging();
    sections := jsonb_build_array(jsonb_build_object('title', 'Receivables', 'empty', 'Nobody owes the district anything you can see.',
      'rows', coalesce((select jsonb_agg(jsonb_strip_nulls(jsonb_build_object('id', r.id, 'title', r.customer, 'detail', concat_ws(' · ', r.id, r.description),
          'value', business_app_money(coalesce(a.balance, case when r.status = 'Open' then r.amount else 0 end)), 'status', coalesce(a.bucket, r.status),
          'tone', case when r.status = 'Open' and r.due_on < today then 'bad' when r.status = 'Open' then 'warn' when r.status = 'Paid' then 'ok' else '' end,
          'next', case r.status when 'Open' then 'Next step: when it is paid, Accounts Payable records the receipt on the K12 Stack website, which clears it.'
                                when 'Paid' then 'Paid.' when 'Written off' then 'Written off: ' || coalesce(r.write_off_basis, 'no basis given') || '.' else 'Cancelled.' end,
          'facts', jsonb_build_array(jsonb_build_array('Who owes', r.customer), jsonb_build_array('For', r.description), jsonb_build_array('From', r.source),
                                     jsonb_build_array('Billed', business_app_day(r.billed_on)), jsonb_build_array('Due', business_app_day(r.due_on)), jsonb_build_array('Amount', business_app_money(r.amount)),
                                     jsonb_build_array('Balance', business_app_money(a.balance))),
          'lines', (select jsonb_agg(jsonb_build_object('title', 'Receipt ' || p.receipt, 'detail', business_app_day((p.applied_at at time zone 'UTC')::date), 'value', business_app_money(p.amount)) order by p.applied_at)
                      from receivable_applications p where p.receivable = r.id))) order by r.status = 'Open' desc, r.due_on, r.id)
        from receivables r left join receivables_aging() a on a.receivable = r.id), '[]')));

  -- ============================================================================================== Activity funds
  elsif p_screen = 'Activity funds' then
    intro := 'Campus sub-accounts. Cash is counted by two people before it is receipted; spending is approved by someone other than the person asking. Bookkeepers see only their campus.';
    nxt := 'Counting cash, recording a check, asking to spend and approving spending happen on the K12 Stack website.';
    sections := jsonb_build_array(
      jsonb_build_object('title', 'Waiting', 'empty', 'Nothing waiting.',
        'rows', coalesce((select jsonb_agg(w.r order by w.at) from (
            select c.counted_at at, jsonb_strip_nulls(jsonb_build_object('id', c.id, 'title', 'Second count: ' || coalesce(c.collected_for, c.account), 'detail', concat_ws(' · ', c.id, c.account),
              'value', business_app_money(c.first_count), 'status', 'Second count', 'tone', 'warn',
              'next', format('Next step: someone other than %s counts it again on the K12 Stack website, then it is receipted.',
                             coalesce((select full_name from people where id = c.counted_by), 'the first counter')))) r
              from activity_cash_counts c where c.confirmed_by is null
            union all
            select d.requested_at, jsonb_strip_nulls(jsonb_build_object('id', d.id, 'title', coalesce((select name from records where id = d.vendor), 'Spending') || ': ' || d.purpose,
              'detail', concat_ws(' · ', d.id, d.account), 'value', business_app_money(d.amount), 'status', 'Spending', 'tone', 'warn',
              'next', format('Next step: someone at the campus other than %s, or Finance, approves it on the K12 Stack website.',
                             coalesce((select full_name from people where id = d.requested_by), 'the person asking'))))
              from activity_disbursements d where d.status = 'Requested') w), '[]')),
      jsonb_build_object('title', 'Sub-accounts', 'empty', 'No sub-accounts you can see. Finance opens them.',
        'rows', coalesce((select jsonb_agg(jsonb_strip_nulls(jsonb_build_object('id', a.id, 'title', a.name,
            'detail', concat_ws(' · ', a.id, (select name from records where id = a.campus), (select full_name from people where id = a.sponsor)),
            'value', business_app_money((select coalesce(sum(r.amount), 0) from activity_receipts r where r.account = a.id)
                               - (select coalesce(sum(d.amount), 0) from activity_disbursements d where d.account = a.id and d.status = 'Approved')),
            'status', case when a.active then null else 'Closed' end,
            'next', 'Money in and out is recorded on the K12 Stack website, by the campus bookkeeper.',
            'facts', jsonb_build_array(jsonb_build_array('Campus', (select name from records where id = a.campus)), jsonb_build_array('Sponsor', (select full_name from people where id = a.sponsor)),
                                       jsonb_build_array('Ledger account', (select key from records where id = a.gl_account))),
            'lines', (select jsonb_agg(l.j order by l.d desc) from (
                        select r.received_on d, jsonb_build_object('title', coalesce(r.description, 'Receipt'), 'detail', business_app_day(r.received_on), 'value', business_app_money(r.amount)) j
                          from activity_receipts r where r.account = a.id
                        union all
                        select (d.decided_at at time zone 'UTC')::date, jsonb_build_object('title', d.purpose, 'detail', business_app_day((d.decided_at at time zone 'UTC')::date), 'value', business_app_money(-d.amount))
                          from activity_disbursements d where d.account = a.id and d.status = 'Approved') l))) order by a.id)
          from activity_accounts a), '[]')));

  -- ============================================================================================== Investments
  elsif p_screen = 'Investments' then
    intro := 'Holdings, earnings and the periodic report. Every trade is checked against the district''s own adopted investment policy.';
    nxt := 'Recording an investment, posting earnings and preparing the report happen on the K12 Stack website, by the district''s investment officers.';
    select jsonb_build_array(
      jsonb_build_object('label', 'Held', 'value', business_app_money(coalesce(sum(principal) filter (where status = 'Held'), 0))),
      jsonb_build_object('label', 'Market value', 'value', business_app_money(coalesce(sum(coalesce(market_value, principal)) filter (where status = 'Held'), 0))),
      jsonb_build_object('label', 'Waiting for approval', 'value', count(*) filter (where status = 'Pending approval')::text,
                         'tone', case when count(*) filter (where status = 'Pending approval') > 0 then 'warn' else '' end))
      into tiles from investments;
    sections := jsonb_build_array(
      jsonb_build_object('title', 'Policy', 'empty', 'No policy loaded. Nothing can be invested until the chief over finance uploads the adopted policy and attests it, on the K12 Stack website.',
        'rows', coalesce((select jsonb_agg(jsonb_strip_nulls(jsonb_build_object('id', p.id, 'title', 'Investment policy, version ' || p.version,
            'detail', concat_ws(' · ', 'adopted ' || business_app_day(p.adopted_on), p.board_action), 'status', p.status,
            'tone', case when p.status = 'Attested' and p.next_review_on < today then 'bad' when p.status = 'Attested' then 'ok' else '' end,
            'next', case when p.status = 'Attested' and p.next_review_on < today then 'The yearly review is overdue. The board reviews it, then the chief over finance attests it on the K12 Stack website.'
                         when p.status = 'Attested' then 'Next review ' || business_app_day(p.next_review_on) || '.' else 'Replaced by a newer version.' end,
            'facts', jsonb_build_array(jsonb_build_array('Allows', array_to_string(p.allowed_types, '; ')), jsonb_build_array('Longest maturity', p.max_maturity_days || ' days'),
                                       jsonb_build_array('Next review', business_app_day(p.next_review_on))))) order by p.attested_at desc)
          from investment_policies p), '[]')),
      jsonb_build_object('title', 'Holdings', 'empty', 'No investments you can see.',
        'rows', coalesce((select jsonb_agg(jsonb_strip_nulls(jsonb_build_object('id', i.id, 'title', i.instrument, 'detail', concat_ws(' · ', i.counterparty, 'fund ' || i.fund),
            'value', business_app_money(i.principal), 'status', i.status,
            'tone', case i.status when 'Pending approval' then 'warn' when 'Held' then 'ok' else '' end,
            'next', case i.status when 'Pending approval' then format('Next step: an investment officer other than %s approves it on the K12 Stack website.',
                                                                      coalesce((select full_name from people where id = i.recorded_by), 'who recorded it'))
                                  when 'Held' then case when i.maturity_date is not null then 'Matures ' || business_app_day(i.maturity_date) || '.' else 'No maturity date.' end
                                  else i.status || '.' end,
            'facts', jsonb_build_array(jsonb_build_array('With', i.counterparty), jsonb_build_array('Fund', i.fund), jsonb_build_array('Book', business_app_money(i.principal)),
                                       jsonb_build_array('Market', business_app_money(i.market_value)), jsonb_build_array('Market as of', business_app_day(i.market_as_of)),
                                       jsonb_build_array('Rate', case when i.rate is not null then trim_scale(round(i.rate * 100, 3))::text || '%' end),
                                       jsonb_build_array('Purchased', business_app_day(i.purchase_date)), jsonb_build_array('Matures', business_app_day(i.maturity_date)),
                                       jsonb_build_array('Rating', i.rating), jsonb_build_array('Approved by', (select full_name from people where id = i.approved_by))))) order by i.purchase_date desc)
          from investments i), '[]')),
      jsonb_build_object('title', 'Reports', 'empty', 'No investment report yet.',
        'rows', coalesce((select jsonb_agg(jsonb_strip_nulls(jsonb_build_object('id', r.id, 'title', format('%s to %s', business_app_day(r.period_start), business_app_day(r.period_end)),
            'status', r.status, 'tone', case r.status when 'Delivered' then 'ok' else 'warn' end,
            'next', case r.status when 'Prepared' then 'Next step: the investment officers sign it on the K12 Stack website.'
                                  when 'Signed' then 'Next step: Finance delivers it to the board and the superintendent and records that on the K12 Stack website.'
                                  else format('Delivered to the board %s.', coalesce(business_app_day(r.board_on), '')) end)) order by r.period_end desc)
          from investment_reports r), '[]')));

  -- ============================================================================================== Grants
  elsif p_screen = 'Grants' then
    intro := 'Each award with its period, budget by object and funding source. Budget to actual comes from the journal for the grant''s fund.';
    nxt := 'Setting up a grant, its budget and a drawdown happen on the K12 Stack website, by the Business Office.';
    sections := jsonb_build_array(jsonb_build_object('title', 'Grants', 'empty', 'No grants you can see.',
      'rows', coalesce((select jsonb_agg(jsonb_strip_nulls(jsonb_build_object('id', gr.id, 'title', gr.name, 'detail', concat_ws(' · ', gr.id, gr.agency, gr.funding_source),
          'value', business_app_money(gr.award_amount), 'status', gr.status,
          'tone', case when gr.status = 'Active' and gr.period_end < today then 'bad' when gr.status = 'Active' and gr.period_end <= today + 60 then 'warn' when gr.status = 'Active' then 'ok' else '' end,
          'next', case when gr.status = 'Closed' then 'Closed.'
                       when gr.period_end < today then 'The period has ended. Next step: the Business Office closes it out on the K12 Stack website.'
                       else format('Open through %s. Drawdowns are requested on the K12 Stack website, by the Business Office.', business_app_day(gr.period_end)) end,
          'facts', jsonb_build_array(jsonb_build_array('Agency', gr.agency), jsonb_build_array('Funding', gr.funding_source), jsonb_build_array('Fund', gr.fund),
                                     jsonb_build_array('Assistance listing', gr.listing_number), jsonb_build_array('Award number', gr.award_number),
                                     jsonb_build_array('Award', business_app_money(gr.award_amount)), jsonb_build_array('Period', concat_ws(' to ', business_app_day(gr.period_start), business_app_day(gr.period_end))),
                                     jsonb_build_array('Indirect rate', case when gr.indirect_rate is not null then trim_scale(round(gr.indirect_rate * 100, 2))::text || '%' end),
                                     jsonb_build_array('Drawn', business_app_money((select coalesce(sum(d.amount), 0) from grant_draws d where d.grant_id = gr.id)))),
          'lines', (select jsonb_agg(jsonb_build_object('title', 'Object ' || b.object, 'detail', format('Budget %s, spent %s', business_app_money(b.budget), business_app_money(b.actual)),
                                                        'value', business_app_money(b.remaining) || ' left') order by b.object)
                      from grant_budget_to_actual(gr.id) b))) order by gr.status, gr.period_end)
        from grants gr), '[]')));

  -- ============================================================================================== Capital assets
  elsif p_screen = 'Capital assets' then
    intro := 'The register: what the district owns above its threshold, where it is, who keeps it, and how it left. A received order at or above the threshold proposes an asset.';
    nxt := 'Confirming, counting and disposing of an asset happen on the K12 Stack website, by the Business Office. Disposal may need a board action.';
    sections := jsonb_build_array(jsonb_build_object('title', 'Assets', 'empty', 'No capital assets you can see.',
      'rows', coalesce((select jsonb_agg(jsonb_strip_nulls(jsonb_build_object('id', c.asset::text, 'title', coalesce(r.name, 'Asset'),
          'detail', concat_ws(' · ', 'Tag ' || c.tag, (select full_name from people where id = c.custodian)), 'value', business_app_money(c.cost), 'status', c.status,
          'tone', case c.status when 'Proposed' then 'warn' when 'Active' then 'ok' else '' end,
          'next', case c.status when 'Proposed' then 'Next step: the Business Office confirms it is a capital asset, or not, on the K12 Stack website.'
                                when 'Active' then 'On the register. It is counted each year on the K12 Stack website.'
                                when 'Disposed' then format('Disposed %s%s.', coalesce(business_app_day(c.disposed_on), ''), coalesce(', ' || c.disposal_method, ''))
                                else 'Not a capital asset.' end,
          'facts', jsonb_build_array(jsonb_build_array('Tag', c.tag), jsonb_build_array('Cost', business_app_money(c.cost)), jsonb_build_array('Acquired', business_app_day(c.acquired_on)),
                                     jsonb_build_array('From order', c.source_po), jsonb_build_array('Kept by', (select full_name from people where id = c.custodian)),
                                     jsonb_build_array('Account', (select key from records where id = c.gl_account)),
                                     jsonb_build_array('Last counted', (select business_app_day((max(k.counted_at) at time zone 'UTC')::date) from capital_asset_counts k where k.asset = c.asset)),
                                     jsonb_build_array('Board action', c.disposal_board_action), jsonb_build_array('Note', c.note)))) order by c.status = 'Proposed' desc, r.name)
        from capital_assets c left join records r on r.id = c.asset), '[]')));

  -- ============================================================================================== Leases
  elsif p_screen = 'Leases' then
    intro := 'Each lease or subscription with its terms and payment schedule. The schedule only: the accounting entries wait for an accountant''s review.';
    nxt := 'Adding or changing a lease or subscription happens on the K12 Stack website, by Accounts Payable. Payments go through Accounts Payable.';
    sections := jsonb_build_array(jsonb_build_object('title', 'Leases and subscriptions', 'empty', 'None recorded.',
      'rows', coalesce((select jsonb_agg(jsonb_strip_nulls(jsonb_build_object('id', l.id, 'title', l.what, 'detail', concat_ws(' · ', l.id, l.kind, (select name from records where id = l.vendor)),
          'value', business_app_money(l.payment) || ' ' || lower(l.frequency), 'status', case when l.ends < today then 'Ended' when l.ends <= today + 90 then 'Ends soon' else 'In force' end,
          'tone', case when l.ends < today then '' when l.ends <= today + 90 then 'warn' else 'ok' end,
          'next', case when l.ends < today then 'Ended.' when l.ends <= today + 90 then format('Ends %s. A renewal goes through Purchasing on the K12 Stack website.', business_app_day(l.ends))
                       else 'In force until ' || business_app_day(l.ends) || '.' end,
          'facts', jsonb_build_array(jsonb_build_array('Kind', l.kind), jsonb_build_array('Vendor', (select name from records where id = l.vendor)),
                                     jsonb_build_array('Term', concat_ws(' to ', business_app_day(l.starts), business_app_day(l.ends))), jsonb_build_array('Payment', business_app_money(l.payment) || ' ' || lower(l.frequency)),
                                     jsonb_build_array('Account', (select name from records where id = l.account)), jsonb_build_array('Contract', (select key from records where id = l.contract))),
          'lines', (select jsonb_agg(jsonb_build_object('title', 'Payment ' || s.n, 'detail', business_app_day(s.due_on) || ', then ' || business_app_money(s.remaining) || ' to pay', 'value', business_app_money(s.payment)) order by s.n)
                      from lease_schedule(l.id) s))) order by l.ends)
        from leases l), '[]')));

  -- ============================================================================================== Debt
  elsif p_screen = 'Debt' then
    intro := 'Each bond series or note, its debt service schedule, and what is still owed. Payments come from the district''s own debt service fund.';
    nxt := 'Setting up an issue, entering its schedule and recording a payment happen on the K12 Stack website, by Accounts Payable.';
    select jsonb_build_array(
      jsonb_build_object('label', 'Outstanding principal', 'value', business_app_money((select coalesce(sum(outstanding), 0) from outstanding_debt()))),
      jsonb_build_object('label', 'Due in the next 90 days', 'value', business_app_money((select coalesce(sum(principal + interest), 0) from debt_schedule where paid_on is null and due_on <= today + 90))))
      into tiles;
    sections := jsonb_build_array(jsonb_build_object('title', 'Issues', 'empty', 'No debt recorded.',
      'rows', coalesce((select jsonb_agg(jsonb_strip_nulls(jsonb_build_object('id', d.issue, 'title', coalesce(d.description, d.issue), 'detail', d.issue,
          'value', business_app_money(d.outstanding), 'status', 'outstanding',
          'tone', case when d.next_due is not null and d.next_due < today then 'bad' when d.next_due <= today + 30 then 'warn' else '' end,
          'next', case when d.next_due is null then 'Nothing scheduled.'
                       else format('Next payment %s on %s. Accounts Payable records it on the K12 Stack website.', business_app_money(d.next_amount), business_app_day(d.next_due)) end,
          'facts', jsonb_build_array(jsonb_build_array('Par', business_app_money(d.par)), jsonb_build_array('Principal paid', business_app_money(d.principal_paid)),
                                     jsonb_build_array('Outstanding', business_app_money(d.outstanding)), jsonb_build_array('Next due', business_app_day(d.next_due))),
          'lines', (select jsonb_agg(jsonb_build_object('title', business_app_day(s.due_on), 'detail', format('Principal %s, interest %s', business_app_money(s.principal), business_app_money(s.interest)),
                                                        'value', case when s.paid_on is not null then 'Paid ' || business_app_day(s.paid_on) else business_app_money(s.principal + s.interest) end) order by s.due_on)
                      from debt_schedule s where s.issue = d.issue))) order by d.issue)
        from outstanding_debt() d), '[]')));

  -- ============================================================================================== Working papers
  elsif p_screen = 'Working papers' then
    j := audit_working_papers(today);
    if not coalesce((j ->> 'allowed')::boolean, false) then
      return jsonb_build_object('allowed', false, 'reason', coalesce(j ->> 'reason', 'The working papers are for Accounts Payable and Purchasing. Ask the Business Office if your work needs them.'));
    end if;
    intro := format('Prepared by client, as of %s. %s', business_app_day(today), j ->> 'note');
    nxt := 'Downloading the papers for the auditor happens on the K12 Stack website, by Accounts Payable.';
    tiles := jsonb_build_array(
      jsonb_build_object('label', 'Trial balance', 'value', case when (j -> 'trial_balance' ->> 'balanced')::boolean then 'Debits equal credits' else 'Out of balance' end,
                         'detail', format('Debits %s, credits %s', business_app_money((j -> 'trial_balance' ->> 'debits')::numeric), business_app_money((j -> 'trial_balance' ->> 'credits')::numeric)),
                         'tone', case when (j -> 'trial_balance' ->> 'balanced')::boolean then 'ok' else 'bad' end),
      jsonb_build_object('label', 'Open payables', 'value', business_app_money((j -> 'payables' ->> 'total')::numeric),
                         'detail', case when (j -> 'payables' ->> 'total')::numeric = (j -> 'payables' ->> 'ledger')::numeric then 'Ties to the ledger'
                                        else 'Ledger ' || business_app_money((j -> 'payables' ->> 'ledger')::numeric) end,
                         'tone', case when (j -> 'payables' ->> 'total')::numeric = (j -> 'payables' ->> 'ledger')::numeric then 'ok' else 'warn' end),
      jsonb_build_object('label', 'Open receivables', 'value', business_app_money((j -> 'receivables' ->> 'total')::numeric),
                         'detail', business_app_money((j -> 'receivables' ->> 'tracked_only')::numeric) || ' tracked from Facility Rentals'),
      jsonb_build_object('label', format('Capital assets, fiscal year %s', j -> 'capital_assets' ->> 'fiscal_year'), 'value', business_app_money((j -> 'capital_assets' ->> 'ending')::numeric),
                         'detail', j -> 'capital_assets' ->> 'note'));
    sections := jsonb_build_array(
      jsonb_build_object('title', 'Bank reconciliations', 'empty', 'No bank accounts.',
        'rows', coalesce((select jsonb_agg(jsonb_strip_nulls(jsonb_build_object('id', 'bank:' || (x ->> 'bank_account'), 'title', x ->> 'name',
            'detail', case when x ->> 'statement_date' is not null then 'Statement ' || business_app_day((x ->> 'statement_date')::date) else 'No statement' end,
            'status', case when x ->> 'statement_date' is null then null when (x ->> 'signed')::boolean and coalesce((x ->> 'difference')::numeric, 0) = 0 then 'Reconciled and signed'
                           when (x ->> 'signed')::boolean then 'Differs by ' || business_app_money((x ->> 'difference')::numeric) else 'Not signed' end,
            'tone', case when (x ->> 'signed')::boolean and coalesce((x ->> 'difference')::numeric, 0) = 0 then 'ok' else 'warn' end,
            'next', case when (x ->> 'signed')::boolean then null else 'Signed off on Bank reconciliation, on the K12 Stack website, by Accounts Payable.' end,
            'facts', jsonb_build_array(jsonb_build_array('Adjusted bank balance', business_app_money((x ->> 'adjusted_balance')::numeric)),
                                       jsonb_build_array('Book balance', business_app_money((x ->> 'book_balance')::numeric))))))
          from jsonb_array_elements(j -> 'bank_reconciliations') x), '[]')),
      jsonb_build_object('title', 'Open payables', 'empty', 'No open payables.',
        'rows', coalesce((select jsonb_agg(jsonb_strip_nulls(jsonb_build_object('id', x ->> 'invoice', 'title', x ->> 'vendor',
            'detail', concat_ws(' · ', x ->> 'invoice', x ->> 'invoice_no', 'fund ' || (x ->> 'fund')), 'value', business_app_money((x ->> 'amount')::numeric), 'status', x ->> 'status',
            'next', 'Worked in Accounts payable, on the K12 Stack website.')))
          from jsonb_array_elements(j -> 'payables' -> 'rows') x), '[]')),
      jsonb_build_object('title', 'Open receivables', 'empty', 'No open receivables.',
        'rows', coalesce((select jsonb_agg(jsonb_strip_nulls(jsonb_build_object('id', x ->> 'receivable', 'title', x ->> 'customer',
            'detail', concat_ws(' · ', x ->> 'receivable', 'due ' || business_app_day((x ->> 'due')::date), case when (x ->> 'posted')::boolean then 'posted' else 'tracked only' end),
            'value', business_app_money((x ->> 'balance')::numeric))))
          from jsonb_array_elements(j -> 'receivables' -> 'rows') x), '[]')));

  -- ============================================================================================== Board report
  elsif p_screen = 'Board report' then
    j := board_financial_report(date_trunc('month', today)::date);
    if not coalesce((j ->> 'allowed')::boolean, false) then
      return jsonb_build_object('allowed', false, 'reason', coalesce(j ->> 'reason', 'The board report is for Accounts Payable and Purchasing. Ask the Business Office if your work needs it.'));
    end if;
    intro := format('%s through %s. %s', business_app_day((j ->> 'month')::date), business_app_day((j ->> 'through')::date), j ->> 'note');
    nxt := 'Saving the report to the record and printing it for the board happen on the K12 Stack website, by Finance.';
    sections := jsonb_build_array(
      jsonb_build_object('title', 'Budget to actual by fund', 'empty', 'No budget this fiscal year.',
        'rows', coalesce((select jsonb_agg(jsonb_strip_nulls(jsonb_build_object('id', 'fund:' || (x ->> 'fund'), 'title', 'Fund ' || (x ->> 'fund'),
            'detail', 'Budget ' || business_app_money((x ->> 'budget')::numeric), 'value', business_app_money((x ->> 'remaining')::numeric) || ' left',
            'facts', jsonb_build_array(jsonb_build_array('Budget', business_app_money((x ->> 'budget')::numeric)), jsonb_build_array('Encumbered', business_app_money((x ->> 'encumbered')::numeric)),
                                       jsonb_build_array('Spent', business_app_money((x ->> 'actual')::numeric)), jsonb_build_array('Left', business_app_money((x ->> 'remaining')::numeric))))))
          from jsonb_array_elements(j -> 'budget_to_actual') x), '[]')),
      jsonb_build_object('title', 'Cash by bank account', 'empty', 'No bank accounts.',
        'rows', coalesce((select jsonb_agg(jsonb_build_object('id', 'cash:' || (x ->> 'bank_account'), 'title', x ->> 'bank_account', 'value', business_app_money((x ->> 'balance')::numeric)))
          from jsonb_array_elements(j -> 'cash') x), '[]')),
      jsonb_build_object('title', 'Payments', 'empty', case when j -> 'payments_threshold' is null or j -> 'payments_threshold' = 'null'::jsonb
                                                             then 'The district has not set a reporting amount (Settings, on the website), so no payments are listed.'
                                                             else 'No payments at or over the reporting amount this month.' end,
        'rows', coalesce((select jsonb_agg(jsonb_strip_nulls(jsonb_build_object('id', 'pay:' || n, 'title', x ->> 'payee', 'detail', business_app_day((x ->> 'paid_on')::date),
            'value', business_app_money((x ->> 'amount')::numeric))) order by n)
          from jsonb_array_elements(j -> 'payments') with ordinality p(x, n)), '[]')),
      jsonb_build_object('title', 'Saved reports', 'empty', 'None saved yet.',
        'rows', coalesce((select jsonb_agg(jsonb_build_object('id', b.id, 'title', to_char(b.month, 'FMMonth YYYY'), 'detail', 'Saved ' || business_app_day((b.saved_at at time zone 'UTC')::date),
            'status', 'Sealed') order by b.saved_at desc)
          from board_financial_reports b), '[]')));

  -- ============================================================================================== Bank accounts
  elsif p_screen = 'Bank accounts' then
    intro := 'The district''s bank accounts and the cash of each fund pooled in them, from posted journal lines. Account and routing numbers stay on the website.';
    nxt := 'Adding a bank account and saying which funds it holds happen on the K12 Stack website, by Accounts Payable.';
    j := (select coalesce(jsonb_agg(to_jsonb(f)), '[]') from cash_by_fund f);   -- read once: each bank account lists its funds
    sections := jsonb_build_array(
      jsonb_build_object('title', 'Bank accounts', 'empty', 'No bank accounts you can see.',
        'rows', coalesce((select jsonb_agg(jsonb_strip_nulls(jsonb_build_object('id', c.key, 'title', c.name, 'detail', concat_ws(' · ', c.bank, c.purpose),
            'value', business_app_money(c.balance), 'status', c.cash_accounts || case when c.cash_accounts = 1 then ' fund' else ' funds' end,
            'tone', case when c.balance < 0 then 'bad' else '' end,
            'next', 'Reconciled each month on Bank reconciliation, on the K12 Stack website, by Accounts Payable.',
            'facts', jsonb_build_array(jsonb_build_array('Bank', c.bank), jsonb_build_array('Purpose', c.purpose), jsonb_build_array('Cash', business_app_money(c.balance)),
                                       jsonb_build_array('Funds in it', c.cash_accounts::text), jsonb_build_array('Account number', 'On the website only')),
            'lines', (select jsonb_agg(jsonb_build_object('title', 'Fund ' || (f ->> 'fund'), 'detail', f ->> 'fund_name', 'value', business_app_money((f ->> 'balance')::numeric))
                                       order by f ->> 'fund')
                        from jsonb_array_elements(j) f where f ->> 'bank_account' = c.bank_account::text))) order by c.key)
          from cash_by_bank_account c), '[]')),
      jsonb_build_object('title', 'Cash no bank account claims', 'empty', 'Every fund''s cash is in a bank account.',
        'rows', coalesce((select jsonb_agg(jsonb_build_object('id', 'unbanked:' || u.account_key, 'title', 'Fund ' || u.fund, 'detail', u.account_key,
            'value', business_app_money(u.balance), 'tone', 'bad',
            'next', 'It can''t be reconciled until Accounts Payable says which bank it is in, on the K12 Stack website.') order by u.fund)
          from cash_not_in_a_bank_account() u), '[]')));

  -- ============================================================================================== Bank reconciliation
  elsif p_screen = 'Bank reconciliation' then
    intro := 'Each bank statement against the books: matched lines, checks not yet cashed, deposits not yet credited, and the difference.';
    nxt := 'Importing a statement, matching lines and signing off happen on the K12 Stack website, by Accounts Payable. Whoever released or deposited that month''s money can''t sign.';
    sections := jsonb_build_array(jsonb_build_object('title', 'Statements', 'empty', 'No bank statements yet.',
      'rows', coalesce((select jsonb_agg(jsonb_strip_nulls(jsonb_build_object('id', s.id, 'title', coalesce((select name from records where id = s.bank_account), 'Bank account'),
          'detail', concat_ws(' · ', s.id, 'statement ' || business_app_day(s.statement_date)),
          'value', case when (st.r ->> 'difference')::numeric = 0 then 'Balanced' else 'Off by ' || business_app_money((st.r ->> 'difference')::numeric) end,
          'status', case when (st.r ->> 'signed')::boolean then 'Signed' else 'Not signed' end,
          'tone', case when (st.r ->> 'signed')::boolean and (st.r ->> 'difference')::numeric = 0 then 'ok' when (st.r ->> 'difference')::numeric <> 0 then 'bad' else 'warn' end,
          'next', case when (st.r ->> 'signed')::boolean then format('Signed off by %s.', coalesce((select full_name from people p join reconciliations rc on rc.signed_by = p.id where rc.statement = s.id limit 1), 'Accounts Payable'))
                       when (st.r ->> 'unmatched')::int > 0 then format('Next step: Accounts Payable matches the %s open %s on the K12 Stack website, then signs it off.',
                                                                      st.r ->> 'unmatched', case when (st.r ->> 'unmatched')::int = 1 then 'line' else 'lines' end)
                       else 'Next step: Accounts Payable signs it off on the K12 Stack website.' end,
          'facts', jsonb_build_array(jsonb_build_array('Statement date', business_app_day(s.statement_date)), jsonb_build_array('Opening balance', business_app_money(s.opening_balance)),
                                     jsonb_build_array('Bank balance', business_app_money((st.r ->> 'statement_balance')::numeric)),
                                     jsonb_build_array('Checks not cashed', format('%s (%s)', business_app_money((st.r ->> 'outstanding_checks')::numeric), st.r ->> 'outstanding_check_count')),
                                     jsonb_build_array('Deposits not credited', format('%s (%s)', business_app_money((st.r ->> 'deposits_in_transit')::numeric), st.r ->> 'deposits_in_transit_count')),
                                     jsonb_build_array('Adjusted bank balance', business_app_money((st.r ->> 'adjusted_balance')::numeric)),
                                     jsonb_build_array('Book balance', business_app_money((st.r ->> 'book_balance')::numeric)),
                                     jsonb_build_array('Lines matched', format('%s of %s', st.r ->> 'matched', st.r ->> 'lines'))),
          'lines', (select jsonb_agg(jsonb_build_object('title', business_app_day(b.posted_date), 'detail', case when b.matched_entry is not null then 'Matched' else 'Not matched' end,
                                                        'value', business_app_money(b.amount)) order by b.posted_date, b.id)
                      from bank_lines b where b.statement = s.id))) order by s.statement_date desc, s.id)
        from bank_statements s cross join lateral (select reconciliation_state(s.id) r offset 0) st), '[]')));

  -- ============================================================================================== Switching over
  elsif p_screen = 'Switching over' then
    intro := 'Bringing the district''s open orders, open invoices and opening balances over from its old system, running both side by side, and signing off the cut-over.';
    nxt := 'Loading files, posting opening balances, confirming carried-over invoices and signing off the cut-over happen on the K12 Stack website, by Accounts Payable.';
    tiles := jsonb_build_array(
      jsonb_build_object('label', 'Funds with an opening balance', 'value', (select count(*) from opening_balance_status())::text,
                         'detail', (select count(*) from opening_balance_status() where status = 'Posted') || ' posted'),
      jsonb_build_object('label', 'Orders brought over', 'value', (select count(*) from carried_over where kind = 'purchase_order')::text),
      jsonb_build_object('label', 'Invoices brought over', 'value', (select count(*) from carried_over where kind = 'invoice')::text),
      jsonb_build_object('label', 'Differences this month', 'value', (select count(*) from parallel_run_diff(date_trunc('month', today)::date))::text,
                         'tone', case when exists (select 1 from parallel_run_diff(date_trunc('month', today)::date)) then 'warn' else 'ok' end));
    select * into v from cutover_plans order by (status = 'Open') desc, created_at desc limit 1;
    sections := jsonb_build_array(
      jsonb_build_object('title', 'Opening balances', 'empty', 'None loaded yet. They are loaded on Import, on the K12 Stack website.',
        'rows', coalesce((select jsonb_agg(jsonb_strip_nulls(jsonb_build_object('id', 'ob:' || o.fund, 'title', 'Fund ' || o.fund, 'detail', concat_ws(' · ', o.entry, 'as of ' || business_app_day(o.as_of)),
            'value', case when o.difference <> 0 then 'Out by ' || business_app_money(abs(o.difference)) else business_app_money(o.debits) end, 'status', o.status,
            'tone', case when o.difference <> 0 then 'bad' when o.status = 'Posted' then 'ok' else 'warn' end,
            'next', case when o.status = 'Posted' then 'Posted.' else 'Next step: Accounts Payable posts it on the K12 Stack website, once debits equal credits.' end,
            'facts', jsonb_build_array(jsonb_build_array('Entry', o.entry), jsonb_build_array('Lines', o.lines::text), jsonb_build_array('Debits', business_app_money(o.debits)),
                                       jsonb_build_array('Credits', business_app_money(o.credits))))) order by o.fund)
          from opening_balance_status() o), '[]')),
      jsonb_build_object('title', 'Differences with the old system this month', 'footer', 'Until the old system''s trial balance for the month is loaded, every account with a balance shows here.',
        'empty', 'No differences.',
        'rows', coalesce((select jsonb_agg(jsonb_strip_nulls(jsonb_build_object('id', 'diff:' || d.account_key, 'title', d.account_name, 'detail', d.account_key,
            'value', business_app_money(d.difference), 'tone', 'warn',
            'facts', jsonb_build_array(jsonb_build_array('Here', business_app_money(d.ours)), jsonb_build_array('Old system', business_app_money(d.theirs)),
                                       jsonb_build_array('Budget difference', business_app_money(d.budget_difference))))) order by d.account_key)
          from parallel_run_diff(date_trunc('month', today)::date) d), '[]')),
      jsonb_build_object('title', 'Cut-over checklist', 'empty', 'No cut-over planned yet. Accounts Payable starts one on the K12 Stack website.',
        'rows', coalesce((select jsonb_agg(jsonb_strip_nulls(jsonb_build_object('id', 'step:' || s.n, 'title', s.step, 'detail', 'Due ' || business_app_day(s.due_on),
            'status', case when s.done_at is not null then 'Done' else 'To do' end, 'tone', case when s.done_at is not null then 'ok' when s.due_on < today then 'bad' else 'warn' end,
            'next', case when s.done_at is not null then format('Done %s by %s.', business_app_day((s.done_at at time zone 'UTC')::date), coalesce((select full_name from people where id = s.done_by), 'Accounts Payable'))
                         else 'Marked done on the K12 Stack website, by Accounts Payable.' end,
            'facts', jsonb_build_array(jsonb_build_array('Cut-over', business_app_day(v.cutover_on)), jsonb_build_array('Plan', v.id || ', ' || lower(v.status)), jsonb_build_array('Note', s.note)))) order by s.n)
          from cutover_steps s where s.plan = v.id), '[]')));
  end if;

  return jsonb_build_object('allowed', true, 'screen', p_screen, 'intro', intro, 'next', nxt, 'tiles', coalesce(tiles, '[]'), 'sections', coalesce(sections, '[]'));
end $$;
grant execute on function business_app_screen(text) to authenticated;
revoke execute on function business_app_screen(text) from public, anon;

-- ------------------------------------------------------------------------------------------------ the phone's screens
-- In the website's menu order, shown to the same people as the website's menu (0281's needs, through _app_menu_may).
-- Payroll, Pay runs and Payroll setup (0272) keep their own area; Signatures, Settings and Import (0278) stay at 900 and
-- after. Accounts payable, Payment runs and Journal stay on the website only.
select _register_app_screen('business_office', 'Overview', 'Business and Finance', 'Business and Finance overview', 'building.columns', '_app_menu_may(text,text)', 10);
select _register_app_screen('business_office', 'Budget', 'Business and Finance', 'Budget', 'chart.pie', '_app_menu_may(text,text)', 20);
select _register_app_screen('business_office', 'Next year''s budget', 'Business and Finance', 'Next year''s budget', 'calendar.badge.plus', '_app_menu_may(text,text)', 30);
select _register_app_screen('business_office', 'Chart of accounts', 'Business and Finance', 'Chart of accounts', 'list.number', '_app_menu_may(text,text)', 40);
select _register_app_screen('business_office', 'Requisitions', 'Business and Finance', 'Requisitions', 'cart', '_app_menu_may(text,text)', 50);
select _register_app_screen('business_office', 'Purchase orders', 'Business and Finance', 'Purchase orders', 'doc.text', '_app_menu_may(text,text)', 60);
select _register_app_screen('business_office', 'Contracts', 'Business and Finance', 'Contracts', 'signature', '_app_menu_may(text,text)', 70);
select _register_app_screen('business_office', 'Procurements', 'Business and Finance', 'Procurements', 'megaphone', '_app_menu_may(text,text)', 80);
select _register_app_screen('business_office', 'Vendors', 'Business and Finance', 'Vendors', 'storefront', '_app_menu_may(text,text)', 90);
select _register_app_screen('business_office', 'Inventory', 'Business and Finance', 'Inventory', 'shippingbox', '_app_menu_may(text,text)', 100);
select _register_app_screen('business_office', 'Cards and travel', 'Business and Finance', 'Cards and travel', 'creditcard', '_app_menu_may(text,text)', 110);
select _register_app_screen('business_office', 'Payments by year', 'Business and Finance', 'Payments to vendors by year', 'calendar', '_app_menu_may(text,text)', 120);
select _register_app_screen('business_office', 'General ledger', 'Business and Finance', 'Budget ledger', 'book.closed', '_app_menu_may(text,text)', 130);
select _register_app_screen('business_office', 'Financial statements', 'Business and Finance', 'Financial statements', 'doc.richtext', '_app_menu_may(text,text)', 140);
select _register_app_screen('business_office', 'Year end', 'Business and Finance', 'Year end', 'calendar.badge.checkmark', '_app_menu_may(text,text)', 150);
select _register_app_screen('business_office', 'Receipts', 'Business and Finance', 'Receipts and deposits', 'tray.and.arrow.down', '_app_menu_may(text,text)', 160);
select _register_app_screen('business_office', 'Receivables', 'Business and Finance', 'Receivables', 'arrow.down.circle', '_app_menu_may(text,text)', 170);
select _register_app_screen('business_office', 'Activity funds', 'Business and Finance', 'Activity funds', 'figure.2.and.child.holdinghands', '_app_menu_may(text,text)', 180);
select _register_app_screen('business_office', 'Investments', 'Business and Finance', 'Investments', 'chart.line.uptrend.xyaxis', '_app_menu_may(text,text)', 190);
select _register_app_screen('business_office', 'Grants', 'Business and Finance', 'Grants', 'gift', '_app_menu_may(text,text)', 200);
select _register_app_screen('business_office', 'Capital assets', 'Business and Finance', 'Capital assets', 'building.2', '_app_menu_may(text,text)', 210);
select _register_app_screen('business_office', 'Leases', 'Business and Finance', 'Leases and subscriptions', 'key', '_app_menu_may(text,text)', 220);
select _register_app_screen('business_office', 'Debt', 'Business and Finance', 'Debt', 'banknote', '_app_menu_may(text,text)', 230);
select _register_app_screen('business_office', 'Working papers', 'Business and Finance', 'Working papers', 'folder', '_app_menu_may(text,text)', 240);
select _register_app_screen('business_office', 'Board report', 'Business and Finance', 'Monthly board financial report', 'doc.plaintext', '_app_menu_may(text,text)', 250);
select _register_app_screen('business_office', 'Bank accounts', 'Business and Finance', 'Bank accounts', 'building.columns.fill', '_app_menu_may(text,text)', 260);
select _register_app_screen('business_office', 'Bank reconciliation', 'Business and Finance', 'Bank reconciliation', 'checkmark.rectangle.stack', '_app_menu_may(text,text)', 270);
select _register_app_screen('business_office', 'Switching over', 'Business and Finance', 'Switching over', 'arrow.left.arrow.right', '_app_menu_may(text,text)', 280);

select _hand_functions_to_app();
