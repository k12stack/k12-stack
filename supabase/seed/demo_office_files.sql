-- Demo district: a released pay run, sealed made-up numbers, TRS details, and the finance lists of 0604 to 0609.
-- Synthetic only; never run in a real district. Run after demo_payroll.sql, demo_business_screens.sql and demo_time_pay.sql.
-- EVERY NUMBER HERE IS MADE UP: 666 is a Social Security area and 00 an EIN prefix that are never given out, and no bank has
-- a routing number that starts with 99.
do $key$
declare k text;
begin
  begin execute 'select decrypted_secret from vault.decrypted_secrets where name = ''k12_numbers_key'' limit 1' into k; exception when others then k := null; end;
  if k is null then
    begin execute 'select vault.create_secret(encode(extensions.gen_random_bytes(32), ''hex''), ''k12_numbers_key'', ''K12 Stack: full numbers of staff and vendors (demo: made up)'')';
    exception when others then   -- no vault here, as on a test database
      k := coalesce(nullif(current_setting('k12.numbers_key', true), ''), encode(extensions.gen_random_bytes(32), 'hex'));
      execute format('alter database %I set k12.numbers_key = %L', current_database(), k);
      perform set_config('k12.numbers_key', k, false);
    end;
  end if;
end $key$;

do $seed$
declare
  t uuid := 'a0000000-0000-0000-0000-000000000001'; dir uuid := 'db000000-0000-0000-0000-000000000001'; mgr uuid := 'db000000-0000-0000-0000-000000000002'; spec uuid := 'db000000-0000-0000-0000-000000000003';
  p record; uid uuid := 'd0000000-0000-0000-0000-0000000000fe'; i int := 0; n bigint; last_pay date := case when extract(day from current_date) > 15 then date_trunc('month', current_date)::date + 14 else (date_trunc('month', current_date) - interval '1 day')::date end; r text; x jsonb; v record; ap uuid; buyer uuid; fy int; before_ text := current_setting('request.jwt.claim.sub', true);
begin
  perform set_config('k12.org', t::text, true);
  if (select kind from organizations where id = t) is distinct from 'demo' then return; end if;
  insert into district_filing (org_id, legal_name, ein, street, city, state, zip, contact_name, contact_phone, contact_email, ssa_user_id, bank_name, bank_routing, bank_company, trs_number, saved_by)
    values (t, 'Demo Independent School District', '007654321', '100 Practice Way', 'Demo', 'TX', '770000000', 'Avery Brooks', '5550100100', 'avery.brooks@demo.example', 'DEMO1234', 'Demo Practice Bank', '990000013', 'DEMO ISD PAY', '9999', dir)
    on conflict (org_id) do nothing;
  update deduction_codes set w2_box = null where org_id = t and code = 'DENTAL';

  -- Staff on the salaried group: a number, an address, TRS details. One person is left without, so the lists have work in them.
  if not exists (select 1 from locked_numbers where org_id = t) then
    for p in select w.person, q.full_name, w.employee_id, w.pay_type, w.pay_group, w.starts, w.check_amount from payroll_people w join people q on q.id = w.person where w.org_id = t and w.status = 'Active' and w.employee_id is not null order by w.employee_id loop
      i := i + 1;
      n := _keep_number('person', p.person, 'facts', null, jsonb_build_object('first', split_part(p.full_name, ' ', 1), 'last', coalesce(nullif(regexp_replace(substr(p.full_name, strpos(p.full_name, ' ') + 1), ' ?\(.*', ''), ''), 'Demo'), 'street', (100 + i) || ' Made Up Ln', 'city', 'Demo', 'state', 'TX', 'zip', '77000', 'born', to_char(date '1980-01-01' + i * 97, 'YYYY-MM-DD'), 'sex', case when i % 2 = 0 then 'F' else 'M' end), '{}');
      if i <> 5 then
        n := _keep_number('person', p.person, 'tax', 'ssn', jsonb_build_object('number', '666' || lpad((120000 + i * 37)::text, 6, '0')), '{}');
        update locked_numbers set entered_by = spec, status = case when i = 7 then 'Entered' else 'Verified' end, verified_by = case when i = 7 then null else mgr end, verified_at = case when i = 7 then null else now() end, how_confirmed = case when i = 7 then null else 'Typed again and it matched.' end where id = n;
      end if;
      if i not in (3, 5) then
        n := _keep_number('person', p.person, 'bank', null, jsonb_build_object('routing', case when i % 3 = 0 then '990000026' else '990000013' end, 'account', '5500' || coalesce((select '00' || e.last4 from deposit_elections e where e.org_id = t and e.person = p.person order by e.effective desc, e.entered_at desc limit 1), lpad((i * 1117)::text, 6, '0'))), jsonb_build_object('bank_name', case when i % 3 = 0 then 'Demo Credit Union' else 'Demo Community Bank' end, 'account_type', case when i % 4 = 0 then 'savings' else 'checking' end));
        update locked_numbers set entered_by = p.person, effective = date '2026-07-01', status = case when i = 8 then 'Entered' else 'Verified' end, verified_by = case when i = 8 then null else spec end, verified_at = case when i = 8 then null else now() end, how_confirmed = case when i = 8 then null else 'Called them on the number in their file.' end where id = n;
      end if;
    end loop;
    insert into trs_people (org_id, person, position_code, employment_type, starts, contract_from, contract_to, hours_week, state_minimum, first_day, changed_by)
      select t, w.person, case when q.title ilike '%teacher%' then '02' when q.title ilike '%aide%' or w.pay_type = 'Hourly' then '03' when q.title ilike '%nurse%' or q.title ilike '%counsel%' then '05' else '01' end, 'F', coalesce(w.starts, date '2024-08-01'), date '2026-08-01', date '2027-06-30', 40,
             case when q.title ilike '%teacher%' then least(round(w.check_amount * 2 * 0.8, 2), 4500) end, case when w.starts >= date '2026-11-01' then w.starts end, spec
        from payroll_people w join people q on q.id = w.person where w.org_id = t and w.pay_group = 'SALARIED' and w.status = 'Active' and w.employee_id is not null
         and w.person <> (select person from payroll_people where org_id = t and pay_group = 'SALARIED' and status = 'Active' order by employee_id desc limit 1)
      on conflict do nothing;
  end if;
  -- Vendors: the full account behind the one already verified, and tax numbers for two.
  for v in select k.id, k.key, k.name, b.id as detail, b.last4, b.bank_name, b.account_type, w.tax_id_last4, w.tax_classification from records k left join vendor_bank_details b on b.vendor = k.id and b.status = 'Verified' left join vendor_compliance w on w.vendor = k.id and w.kind = 'w9'
            where k.org_id = t and k.kind = 'vendor' and (b.id is not null or w.tax_id_last4 is not null) and not exists (select 1 from locked_numbers l where l.vendor = k.id) loop
    if v.detail is not null then
      n := _keep_number('vendor', v.id, 'bank', null, jsonb_build_object('routing', '990000013', 'account', '880011' || v.last4), jsonb_build_object('bank_name', v.bank_name, 'account_type', v.account_type, 'detail', v.detail));
      update locked_numbers set status = 'Verified', verified_at = now(), how_confirmed = 'Called the vendor on the number on file.' where id = n;
    end if;
    if v.tax_id_last4 is not null then
      n := _keep_number('vendor', v.id, 'tax', 'ein', jsonb_build_object('number', '00100' || v.tax_id_last4), '{}');
      update locked_numbers set status = 'Verified', verified_at = now(), how_confirmed = 'Typed again and it matched.' where id = n;
      n := _keep_number('vendor', v.id, 'facts', null, jsonb_build_object('business', regexp_replace(v.name, ' ?\(.*', ''), 'street', '9 Practice Plaza', 'city', 'Demo', 'state', 'TX', 'zip', '77001'), '{}');
    end if;
  end loop;

  -- The architects are a partnership paid for services, so this year's 1099 list has someone on it.
  insert into vendor_tax_choices (vendor, tax_year, choice, reason, set_by, org_id)
    select k.id, extract(year from current_date)::int, 'Report', 'Paid for design services from a construction object code.', null, t from records k where k.org_id = t and k.kind = 'vendor' and k.key = 'V-ARCH' on conflict do nothing;

  -- The last pay day, drafted, submitted, approved and released by the three Payroll people, so there is pay to report.
  -- The run waiting for the Manager is built again after it, so its check numbers follow.
  if not exists (select 1 from pay_runs where org_id = t and pay_group = 'SALARIED' and status = 'Released') then
    insert into pay_runs (pay_group, pay_date, drafted_by, org_id) values ('SALARIED', last_pay, spec, t) returning id into r;
    perform _payroll_build(r);
    if not exists (select 1 from pay_run_exceptions where org_id = t and run = r and blocking) and exists (select 1 from pay_run_lines where run = r) then
      update pay_runs set status = 'Approved', approved_by = dir, approved_at = now() where id = r;
      insert into auth.users (id, is_anonymous) values (uid, true) on conflict do nothing;
      insert into demo_sessions (auth_user_id, persona) values (uid, (select key from demo_personas where person = mgr limit 1)) on conflict (auth_user_id) do update set persona = excluded.persona;
      perform set_config('request.jwt.claim.sub', uid::text, true);
      perform set_config('request.jwt.claims', json_build_object('sub', uid, 'role', 'authenticated', 'is_anonymous', true)::text, true);
      x := release_pay_run(r);
      delete from demo_sessions where auth_user_id = uid;
      delete from auth.users where id = uid;
      perform set_config('request.jwt.claim.sub', coalesce(before_, ''), true); perform set_config('request.jwt.claims', '', true);
      if not coalesce((x ->> 'allowed')::boolean, false) then raise notice 'Office files seed: the run was not released: %', x ->> 'reason'; delete from pay_run_exceptions where run = r; delete from pay_run_lines where run = r; delete from pay_runs where id = r; end if;
    else delete from pay_run_exceptions where run = r; delete from pay_run_lines where run = r; delete from pay_runs where id = r;
    end if;
    select id into r from pay_runs where org_id = t and pay_group = 'SALARIED' and status in ('Draft', 'Submitted') and drafted_by = spec order by drafted_at limit 1;
    if r is not null then perform _payroll_build(r); end if;
  end if;

  -- Bills that come every month, a request written for next year, and two shared reports.
  select person into ap from demo_personas where stack = 'business_office' and role_label = 'AP Manager' order by sort limit 1;
  select requested_by into buyer from requisitions where org_id = t and requested_by is not null order by id limit 1;
  if ap is not null and not exists (select 1 from repeating_bills where org_id = t) then
    insert into repeating_bills (name, vendor, category, amount, accounts, day_of_month, created_by, org_id)
      select 'Electricity, all campuses', k.id, 'Utilities', 18400, jsonb_build_array(jsonb_build_object('account', (select key from records where org_id = t and kind = 'account_code' and data -> 'fasrg' ->> 'object' = '6259' order by key limit 1), 'amount', 18400)), 5, ap, t from records k where k.org_id = t and k.kind = 'vendor' and k.key = 'V-POWER' and exists (select 1 from records where org_id = t and kind = 'account_code' and data -> 'fasrg' ->> 'object' = '6259');
  end if;
  fy := extract(year from current_date)::int + case when extract(month from current_date) >= 7 then 2 else 1 end;
  if buyer is not null and not exists (select 1 from next_year_requests where org_id = t) then
    insert into next_year_requests (fiscal_year, title, department, category, vendor, amount, requested_by, note, org_id)
      select fy, 'Copy paper for the start of school', (select department_id from role_assignments where person_id = buyer order by department_id limit 1), 'General supplies', k.id, 2400, buyer, 'Goes out for approval on the first day of the new year.', t from records k where k.org_id = t and k.kind = 'vendor' and k.key = 'V-LONESTAR' and exists (select 1 from role_assignments where person_id = buyer);
  end if;
  if ap is not null and not exists (select 1 from saved_reports where org_id = t) then
    insert into saved_reports (owner, name, note, spec, shared, org_id) values
      (ap, 'Orders open more than 60 days', 'Read on Mondays, before calling vendors.', '{"source":"orders","columns":["id","issued","vendor","title","amount"],"filters":[{"k":"status","op":"is","v":"Issued"}],"sort":{"k":"issued","desc":false}}', true, t),
      (ap, 'Spent by vendor this year', 'For the budget meeting.', '{"source":"payments","group":["vendor"],"columns":["amount"],"filters":[{"k":"paid_on","op":"in","v":"this_year"},{"k":"status","op":"is","v":"Issued"}],"sort":{"k":"amount","desc":true}}', true, t);
  end if;
end $seed$;
