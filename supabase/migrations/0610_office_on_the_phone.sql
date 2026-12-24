-- 0610: the iPhone side of 0602 to 0609 (docs/work-orders/2026-12-23-erp-office-speed.md).
--   * Reports, and Bank and tax files, to read on the phone. A file is made, and money sent, on the website only.
--   * Long lists: a screen sent every order or account to the phone (8.5 MB at 20,000 orders). It sends 200 now, and a search
--     finds the rest. Money approvals waiting on the person are always sent.
--   * A pay run for thousands of people: the ones to look at first, 200 at a time, with a search. Payroll setup the same.
create or replace function pg_temp.remake(p_fn text, p_args_from text, p_args_to text, p_swaps text[]) returns void language plpgsql as $$
declare def text; i int; n int;
begin
  select replace(pg_get_functiondef(p.oid), E'\r', '') into strict def from pg_proc p where p.proname = p_fn and p.pronamespace = 'public'::regnamespace;
  execute format('drop function %I', p_fn);
  p_swaps := array[p_args_from, p_args_to] || p_swaps;
  for i in 1 .. cardinality(p_swaps) / 2 loop
    n := (length(def) - length(replace(def, p_swaps[2 * i - 1], ''))) / length(p_swaps[2 * i - 1]);
    if n <> 1 then raise exception '0610: % changed (found % of "%"); update this migration', p_fn, n, left(p_swaps[2 * i - 1], 60); end if;
    def := replace(def, p_swaps[2 * i - 1], p_swaps[2 * i]);
  end loop;
  execute def;
end $$;

-- A phone screen's sections, cut to what a phone can use: rows that match the search, 200 to a section, and how many there are.
create function business_app_short(p_sections jsonb, p_q text) returns jsonb language sql immutable set search_path = public as $$
  select coalesce(jsonb_agg(case when jsonb_typeof(s -> 'rows') is distinct from 'array' or (q is null and jsonb_array_length(s -> 'rows') <= 200) then s else
      s || (select jsonb_strip_nulls(jsonb_build_object('rows', coalesce(jsonb_agg(r order by n) filter (where place <= 200 or mine), '[]'),
          'footer', case when count(*) > 200 then concat_ws(' ', s ->> 'footer', format('Showing 200 of %s. Search to find another.', to_char(count(*), 'FM999,999,999'))) else s ->> 'footer' end,
          'empty', case when q is not null then 'Nothing here matches.' else s ->> 'empty' end))
        from (select r, n, r ? 'todo' as mine, row_number() over (order by n) as place from jsonb_array_elements(s -> 'rows') with ordinality x(r, n)
               where q is null or concat_ws(' ', r ->> 'title', r ->> 'detail', r ->> 'value', r ->> 'status') ilike '%' || q || '%') z) end order by o), '[]')
    from (select nullif(replace(replace(replace(trim(p_q), '\', '\\'), '%', '\%'), '_', '\_'), '') as q) q, jsonb_array_elements(coalesce(p_sections, '[]')) with ordinality y(s, o) $$;

-- One saved report for the phone: its first column names the row, its last figure is the value, the rest are facts.
create function business_app_report(p_id uuid, p_q text) returns jsonb language plpgsql stable set search_path = public as $$
declare r jsonb; a jsonb; cols jsonb;
begin
  select x into r from jsonb_array_elements(my_reports() -> 'reports') x where x ->> 'id' = p_id::text;
  if r is null then return jsonb_build_object('intro', 'That report is gone, or its owner stopped sharing it. Go back for the others.'); end if;
  a := run_report(r -> 'spec' || case when nullif(trim(p_q), '') is null then '{}'::jsonb else jsonb_build_object('q', trim(p_q)) end, 0, 200);
  if not coalesce((a ->> 'allowed')::boolean, false) then return jsonb_build_object('intro', a ->> 'reason'); end if;
  cols := a -> 'columns';
  return jsonb_build_object('intro', concat_ws(' ', (r ->> 'source') || '.', r ->> 'note'), 'next', 'Changing or downloading a report happens on the K12 Stack website.',
    'sections', jsonb_build_array(jsonb_build_object('title', r ->> 'name', 'empty', 'No rows.', 'share', r -> 'spec' ->> 'source' not in ('pay', 'paychecks'),   -- a report about pay stays on the screen, as on the website
     
      'footer', case when (a ->> 'total')::int > 200 then format('Showing 200 of %s. Search to find another.', to_char((a ->> 'total')::int, 'FM999,999,999')) end,
      'rows', (select coalesce(jsonb_agg(jsonb_strip_nulls(jsonb_build_object('id', n::text, 'title', coalesce(nullif(f.said -> 0 ->> 1, ''), 'Not set'),
          'detail', nullif((select string_agg(v ->> 1, ' · ' order by k) from jsonb_array_elements(f.said) with ordinality z(v, k) where k between 2 and 3 and k <> f.money and v ->> 1 <> ''), ''),
          'value', f.said -> (f.money - 1)::int ->> 1, 'facts', f.said)) order by n), '[]')
        from jsonb_array_elements(a -> 'rows') with ordinality w(row, n), lateral (
          select jsonb_agg(jsonb_build_array(c ->> 'label', case when row -> (c ->> 'k') is null or row ->> (c ->> 'k') is null then '' when c ->> 't' = 'money' then business_app_money((row ->> (c ->> 'k'))::numeric)
                   when c ->> 't' = 'date' then business_app_day((row ->> (c ->> 'k'))::date) else row ->> (c ->> 'k') end) order by o) as said, max(o) filter (where c ->> 't' = 'money' and o > 1) as money
            from jsonb_array_elements(cols) with ordinality q(c, o)) f))));
end $$;

-- Reports, and Bank and tax files. Each part answers from the function the website's own screen asks, with its own checks.
create function business_app_more(p_screen text, p_q text, p_today date) returns jsonb language plpgsql stable set search_path = public as $$
declare h jsonb; m jsonb; f jsonb; w jsonb; b jsonb; s jsonb; q int := extract(quarter from p_today); y int := extract(year from p_today);
begin
  if p_screen = 'Reports' then
    if p_q ~ '^report:[0-9a-f-]{36}' then return business_app_report(substr(p_q, 8, 36)::uuid, substr(p_q, 45)); end if;
    return jsonb_build_object('intro', 'Your saved reports, and the ones other people in the office share.', 'next', 'Building, changing and downloading a report happens on the K12 Stack website.',
      'sections', jsonb_build_array(jsonb_build_object('title', 'Reports', 'empty', 'No saved reports yet. Save one on the website and it shows here.',
        'rows', (select coalesce(jsonb_agg(jsonb_strip_nulls(jsonb_build_object('id', r ->> 'id', 'title', r ->> 'name', 'detail', r ->> 'note', 'value', null, 'report', r ->> 'id',
            'status', r ->> 'source' || case when (r ->> 'mine')::boolean then case when (r ->> 'shared')::boolean then ', yours, shared' else ', yours' end else ', shared by ' || (r ->> 'by') end)) order by o), '[]')
          from jsonb_array_elements(my_reports() -> 'reports') with ordinality x(r, o)))));
  end if;
  h := number_files_home('payroll');
  m := trs_month(date_trunc('month', p_today)::date, null, true, 0); f := form_941(y, q); b := numbers_missing('person', 'bank', null, 0); s := numbers_missing('person', 'tax', null, 0); w := payroll_owed();
  return jsonb_build_object('intro', case h ->> 'mode' when 'made-up' then 'Practice district: every number is made up, and no bank or agency would take these files.' when 'off' then 'Full numbers are off for this district, so no file can be made yet.' end,
    'next', 'Files are made, and numbers entered and verified, on the K12 Stack website. K12 Stack never sends a file: the district uploads each one itself.',
    'tiles', jsonb_build_array(
      jsonb_build_object('label', 'Paid by check until a bank account is verified', 'value', coalesce(b ->> 'total', '0'), 'tone', case when (b ->> 'total')::int > 0 then 'warn' else 'ok' end),
      jsonb_build_object('label', 'No verified Social Security number', 'value', coalesce(s ->> 'total', '0'), 'tone', case when (s ->> 'total')::int > 0 then 'warn' else 'ok' end),
      jsonb_strip_nulls(jsonb_build_object('label', format('TRS, %s', to_char(coalesce((m ->> 'month')::date, p_today), 'FMMonth YYYY')), 'value', business_app_money(coalesce((m -> 'sums' ->> 'owed')::numeric, 0)),
        'detail', case when (m ->> 'gaps')::int > 0 then format('%s of %s people are missing something', m ->> 'gaps', m ->> 'people') end, 'tone', case when (m ->> 'gaps')::int > 0 then 'warn' else 'ok' end)),
      jsonb_build_object('label', format('Form 941, %s Q%s so far', y, q), 'value', business_app_money(coalesce((select (l ->> 3)::numeric from jsonb_array_elements(f -> 'lines') l where l ->> 0 = '12'), 0)),
        'detail', 'Due ' || business_app_day((f ->> 'due')::date))),
    'sections', jsonb_build_array(
      jsonb_build_object('title', 'Withheld and not paid out yet', 'share', false, 'empty', 'Everything withheld has been paid out.',
        'rows', (select coalesce(jsonb_agg(jsonb_build_object('id', (r ->> 'run') || ':' || (r ->> 'payee'), 'title', coalesce(pay_code_names() ->> (r ->> 'payee'), r ->> 'payee'), 'detail', (r ->> 'run') || ' · paid ' || business_app_day((r ->> 'pay_date')::date),
            'value', business_app_money((r ->> 'amount')::numeric), 'next', 'Next step: a Payroll Manager records the payment on the K12 Stack website.',
            'facts', (select jsonb_agg(jsonb_build_array(coalesce(pay_code_names() ->> (c ->> 'code'), c ->> 'code'), business_app_money((c ->> 'amount')::numeric))) from jsonb_array_elements(r -> 'codes') c))
            order by r ->> 'pay_date', r ->> 'payee'), '[]') from jsonb_array_elements(w -> 'open') r)),
      jsonb_build_object('title', 'Direct deposit', 'share', false, 'empty', 'No released pay runs yet.',
        'rows', (select coalesce(jsonb_agg(jsonb_strip_nulls(jsonb_build_object('id', r ->> 'id', 'title', r ->> 'id', 'detail', business_app_day((r ->> 'date')::date) || ' · ' || (r ->> 'group'), 'value', business_app_money((r ->> 'amount')::numeric),
            'status', case when (r ->> 'deposits')::int = 0 then 'All by check' when r ->> 'made' is null then 'No bank file yet' else 'Bank file made ' || business_app_day(((r ->> 'made')::timestamptz at time zone 'America/Chicago')::date) end,
            'tone', case when (r ->> 'deposits')::int > 0 and r ->> 'made' is null then 'warn' else 'ok' end,
            'facts', jsonb_build_array(jsonb_build_array('By deposit', r ->> 'deposits'), jsonb_build_array('By check', r ->> 'checks')))) order by o), '[]') from jsonb_array_elements(h -> 'runs') with ordinality z(r, o))),
      jsonb_build_object('title', 'Files made', 'share', false, 'empty', 'None yet.', 'footer', 'K12 Stack keeps each file''s totals, never the numbers in it.',
        'rows', (select coalesce(jsonb_agg(jsonb_strip_nulls(jsonb_build_object('id', r ->> 'id', 'title', r ->> 'kind', 'detail', concat_ws(' · ', r ->> 'source', business_app_day(((r ->> 'at')::timestamptz at time zone 'America/Chicago')::date), r ->> 'by'),
            'value', business_app_money((r ->> 'total')::numeric), 'status', case when (r ->> 'left_out')::int > 0 then (r ->> 'left_out') || ' left out' end, 'tone', case when (r ->> 'left_out')::int > 0 then 'warn' else 'ok' end,
            'facts', jsonb_build_array(jsonb_build_array('Records', r ->> 'lines'), jsonb_build_array('File', r ->> 'name'), jsonb_build_array('Made again because', r ->> 'again')))) order by o), '[]') from jsonb_array_elements(h -> 'files') with ordinality z(r, o)))));
end $$;

-- The 1099 list on the phone, from the same function as the website's: this year and last.
create function business_app_1099(p_year int, p_q text) returns jsonb language plpgsql stable set search_path = public as $$
declare v jsonb := vendor_tax_forms(p_year, null, p_q, 0);
begin
  if not coalesce((v ->> 'allowed')::boolean, false) then return jsonb_build_object('title', p_year::text, 'rows', '[]'::jsonb, 'empty', v ->> 'reason'); end if;
  return jsonb_strip_nulls(jsonb_build_object('title', p_year::text, 'empty', format('No payments in %s.', p_year),
    'footer', case when (v ->> 'total')::int > jsonb_array_length(v -> 'rows') then format('Showing %s of %s. Search to find another.', jsonb_array_length(v -> 'rows'), v ->> 'total') end,
    'rows', (select coalesce(jsonb_agg(jsonb_strip_nulls(jsonb_build_object('id', p_year || ':' || (r ->> 'vendor_key'), 'title', r ->> 'name', 'detail', r ->> 'vendor_key', 'value', business_app_money((r ->> 'paid')::numeric), 'status', r ->> 'state',
        'tone', case when r ->> 'state' ilike 'Report%' then 'ok' when r ->> 'state' ilike 'Need%' then 'warn' else '' end, 'next', 'Which payments are reported, and the file itself, are settled on the K12 Stack website by Accounts Payable.',
        'facts', jsonb_build_array(jsonb_build_array('Paid', business_app_money((r ->> 'paid')::numeric)), jsonb_build_array('1099-NEC', business_app_money(nullif((r ->> 'nec')::numeric, 0))), jsonb_build_array('1099-MISC, rents', business_app_money(nullif((r ->> 'rent')::numeric, 0))),
          jsonb_build_array('1099-MISC, medical', business_app_money(nullif((r ->> 'medical')::numeric, 0))), jsonb_build_array('Tax classification', r ->> 'classification'), jsonb_build_array('Tax number', case when r ->> 'tin' is null then 'Not on file' else 'On file' end), jsonb_build_array('Why', r ->> 'why')))) order by o), '[]')
      from jsonb_array_elements(v -> 'rows') with ordinality z(r, o))));
end $$;

do $$
declare old text; y1 int; y2 int; src text;
begin
  select prosrc into strict src from pg_proc where proname = 'business_app_screen' and pronamespace = 'public'::regnamespace;
  -- the whole Payments by year branch, from its first line to the next screen's
  y1 := strpos(src, '  elsif p_screen = ''Payments by year'' then'); y2 := strpos(src, '  -- ============================================================================================== General ledger');
  if y1 = 0 or y2 <= y1 then raise exception '0610: business_app_screen changed; update this migration'; end if;
  old := replace(substr(src, y1, y2 - y1), E'\r', '');
  perform pg_temp.remake('business_app_screen', '(p_screen text)', '(p_screen text, p_q text default null)', array[
    old, $n$  elsif p_screen = 'Payments by year' then
    intro := 'What the district paid each vendor in a calendar year, and what goes on a 1099: released payments that were not voided, by the date paid.';
    nxt := 'Which payments are reported, and the 1099 files, are made on the K12 Stack website by Accounts Payable. Tax numbers stay there.';
    sections := jsonb_build_array(business_app_1099(extract(year from today)::int, p_q), business_app_1099(extract(year from today)::int - 1, p_q));

  -- ============================================================================================== Reports, Bank and tax files (0610)
  elsif p_screen in ('Reports', 'Bank and tax files') then
    j := business_app_more(p_screen, p_q, today); intro := j ->> 'intro'; nxt := j ->> 'next'; tiles := j -> 'tiles'; sections := j -> 'sections';

$n$,
    $o$'sections', coalesce(sections, '[]'));
end $o$, $n$'sections', business_app_short(sections, case when p_screen in ('Payments by year') or p_q ~ '^report:' then null else p_q end));
end $n$]);
end $$;
do $$ begin
  perform pg_temp.remake('business_app_gate', '''Old checks'', ''Switching over'')', '''Old checks'', ''Switching over'', ''Reports'', ''Bank and tax files'')', array[
    'then ''This screen is for Accounts Payable and Purchasing.', 'then case when p_screen = ''Bank and tax files'' then ''This screen is for Payroll.'' else ''This screen is for Accounts Payable and Purchasing.'' end || ''']);
end $$;

select _register_app_screen('business_office', 'Reports', 'Business and Finance', 'Reports', 'tablecells', '_app_menu_may(text,text)', 28);
select _register_app_screen('business_office', 'Bank and tax files', 'Business and Finance', 'Bank and tax files', 'doc.badge.gearshape', '_app_menu_may(text,text)', 325);

-- The superintendent reads what the offices read (0224). Sealed numbers stay out: no one reads those (0606).
do $$ declare t text; begin
  foreach t in array array['payroll_remittances', 'payroll_calendars', 'payroll_next_pay', 'repeating_bills', 'next_year_requests', 'district_filing', 'number_files', 'tax_form_objects', 'vendor_tax_choices', 'trs_people', 'trs_months'] loop
    execute format('create policy superintendent_reads on %I for select to authenticated using ((select reads_all()))', t);
  end loop;
end $$;

-- A pay run on the phone: who to look at first, 200 at a time.
do $$ begin
  perform pg_temp.remake('payroll_run_app', '(p_run text)', '(p_run text, p_q text default null)', array[
    'declare r pay_runs;', 'declare v_people int; v_glance jsonb; r pay_runs;',
    'from pay_run_exceptions e where e.run = r.id;', $n$from (select * from pay_run_exceptions where run = r.id order by blocking desc, kind = 'no_w4', person limit 200) e;
  select count(distinct person) into v_people from pay_run_lines where run = r.id;
  v_glance := pay_run_review(r.id, 'attention', null, 0, 1) -> 'counts';$n$,
    'from pay_run_lines l where l.run = r.id group by l.person) y;', $n$from pay_run_lines l where l.run = r.id and l.person in (
        select u.person from (select distinct person from pay_run_lines where run = r.id) u join people n on n.id = u.person
         where nullif(trim(p_q), '') is null or n.full_name ilike '%' || trim(p_q) || '%'
         order by not exists (select 1 from pay_run_exceptions e where e.run = r.id and e.person = u.person and e.blocking), not exists (select 1 from pay_run_exceptions e where e.run = r.id and e.person = u.person and e.kind <> 'no_w4'), n.full_name, u.person limit 200)
      group by l.person) y;$n$,
    $o$'people', jsonb_array_length(people)),
    'next', step,$o$, $n$'people', v_people),
    'glance', v_glance, 'shown', case when v_people > jsonb_array_length(people) and nullif(trim(p_q), '') is null then format('Showing %s of %s, the ones to look at first. Search to find anyone else.', jsonb_array_length(people), to_char(v_people, 'FM999,999')) end,
    'next', step,$n$,
    'jsonb_build_array(''People'', jsonb_array_length(people))', 'jsonb_build_array(''People'', v_people)',
    'from paychecks c where c.run = r.id)', 'from (select * from paychecks where run = r.id order by number limit 200) c)']);
  perform pg_temp.remake('payroll_setup_app', 'payroll_setup_app()', 'payroll_setup_app(p_q text default null)', array[
    '''people'', (select', '''total'', (select count(*) from payroll_people where org_id = current_org()), ''people'', (select',
    'from payroll_people p where p.org_id = current_org()),', $n$from (select w.* from payroll_people w join people n on n.id = w.person where w.org_id = current_org()
                          and (nullif(trim(p_q), '') is null or n.full_name ilike '%' || trim(p_q) || '%' or w.employee_id = trim(p_q)) order by n.full_name, w.person limit 200) p),$n$]);
end $$;

select _hand_functions_to_app();
