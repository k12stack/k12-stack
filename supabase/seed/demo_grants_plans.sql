-- Demo district: two award years in one fund, one grant kept once, and a plan on the public page (0357, 0365).
-- Synthetic only; never run in a real district. Run after demo_business_screens.sql and demo_planning.sql.
--   Title II, Part A (sample) has last year's award, still open until fall, and this year's. Both are in fund 255. Each has
--   its own supplies account with its award year on it, a few posted costs, and one cost entered by mistake and reversed.
--   This year's award and its grant record in Planning and Funding are linked, so either opens the other.
--   Title I is left as two records that don't know of each other yet, so a visitor can link them.
--   The approved district plan is on the public page.
-- It only adds rows. Safe to run again: what is there already is left alone.
do $seed$
declare
  t uuid := 'a0000000-0000-0000-0000-000000000001';
  chief uuid; mgr uuid := 'd0000000-0000-0000-0000-000000000004'; fed uuid := 'df000000-0000-0000-0000-000000000003'; pdir uuid := 'df000000-0000-0000-0000-000000000001';
  today date; y int; s date; y1 text; y0 text; ap uuid; a1 uuid; a0 uuid; g uuid; x record; je text; pl pf_plans;
begin
  perform set_config('k12.org', t::text, true);
  if not exists (select 1 from pg_tables where tablename = 'fp_awards') then return; end if;
  if not exists (select 1 from grants where org_id = t) or not exists (select 1 from fp_grants where org_id = t) then
    raise notice 'Load demo_business_screens.sql and demo_planning.sql first; skipping grants and plans.'; return;
  end if;
  today := _access_today();
  select saved_by into chief from grants where org_id = t and id = 'TITLE-I-DEMO';
  y := case when extract(month from today) >= 7 then extract(year from today)::int + 1 else extract(year from today)::int end;   -- the fiscal year
  s := make_date(y - 1, 7, 1); y1 := right(y::text, 1); y0 := right((y - 1)::text, 1);

  if not exists (select 1 from grants where org_id = t and id = 'TITLE-II-A-' || y) then
    insert into records (org_id, kind, key, name, data, owner_stack) values
      (t, 'account_code', 'T2-SUP-' || y0, 'Title II training supplies, ' || (y - 1) || ' award (sample)', jsonb_build_object('fasrg', jsonb_build_object('fund', '255', 'function', '13', 'object', '6399', 'sub', '00', 'org', '999', 'pic', '99', 'year', y0)), 'finance'),
      (t, 'account_code', 'T2-SUP-' || y1, 'Title II training supplies, ' || y || ' award (sample)', jsonb_build_object('fasrg', jsonb_build_object('fund', '255', 'function', '13', 'object', '6399', 'sub', '00', 'org', '999', 'pic', '99', 'year', y1)), 'finance'),
      (t, 'account_code', '255-2110', 'Title II accounts payable (sample)', '{"fasrg":{"fund":"255","function":"00","object":"2110","sub":"00","org":"999","pic":"99"}}', 'finance')
    on conflict do nothing;
    select id into a0 from records where org_id = t and kind = 'account_code' and key = 'T2-SUP-' || y0;
    select id into a1 from records where org_id = t and kind = 'account_code' and key = 'T2-SUP-' || y1;
    select id into ap from records where org_id = t and kind = 'account_code' and key = '255-2110';
    -- last year's award can still be spent until September 30 of this fiscal year, so the two overlap
    insert into grants (org_id, id, name, fund, funding_source, agency, listing_number, award_number, award_date, period_start, period_end, award_amount, status, saved_by, year_code) values
      (t, 'TITLE-II-A-' || (y - 1), 'Title II, Part A, ' || (y - 1) || ' award (sample)', '255', 'Federal through the state', 'Texas Education Agency', '84.367A', 'SAMPLE-' || (y - 1) || '-T2A', s - interval '1 year', s - interval '1 year', make_date(y, 9, 30), 88000, 'Active', chief, y0),
      (t, 'TITLE-II-A-' || y, 'Title II, Part A, ' || y || ' award (sample)', '255', 'Federal through the state', 'Texas Education Agency', '84.367A', 'SAMPLE-' || y || '-T2A', s, s, make_date(y + 1, 9, 30), 91500, 'Active', chief, y1);
    insert into grant_budget_lines (org_id, grant_id, object, amount) values (t, 'TITLE-II-A-' || (y - 1), '6399', 40000), (t, 'TITLE-II-A-' || y, '6399', 42000);
    for x in select * from (values (a0, 4200.00, 0, 'Coaching guides, spent from last year''s award (sample)'), (a1, 2650.00, 0, 'Reading academy materials (sample)'), (a1, 1000.00, 1, 'Reading academy materials, entered twice (sample)')) v(acct, amt, undo, what) loop
      insert into journal_entries (org_id, entry_date, period, source, description, status, created_by) values (t, today, date_trunc('month', today)::date, 'Manual', x.what, 'Draft', chief) returning id into je;
      insert into journal_lines (org_id, entry, account, fund, debit, credit) values (t, je, x.acct, '255', x.amt, 0), (t, je, ap, '255', 0, x.amt);
      update journal_entries set status = 'Posted', posted_by = mgr, posted_at = now() where id = je;
      if x.undo = 1 then
        insert into journal_entries (org_id, entry_date, period, source, description, status, reverses, created_by) values (t, today, date_trunc('month', today)::date, 'Manual', format('Reverses %s: entered twice (sample)', je), 'Draft', je, chief) returning id into je;
        insert into journal_lines (org_id, entry, account, fund, debit, credit) values (t, je, x.acct, '255', 0, x.amt), (t, je, ap, '255', x.amt, 0);
        update journal_entries set status = 'Posted', posted_by = mgr, posted_at = now() where id = je;
        update journal_entries e set status = 'Reversed', reversed_by = je where e.id = (select reverses from journal_entries where id = je);
      end if;
    end loop;
    insert into fp_grants (org_id, name, program, agency, identifier, grant_ref, school_year, period_start, period_end, award, director, sample, created_by)
      values (t, 'Title II, Part A', 'Title II, Part A', 'Texas Education Agency', 'SAMPLE-' || y || '-T2A', 'TITLE-II-A-' || y, (y - 1) || '-' || right(y::text, 2), s, make_date(y + 1, 9, 30), 91500, fed, true, fed);
  end if;

  -- What each side has heard from the other, for grants loaded without their events
  insert into fp_awards (org_id, id, name, funding_source, agency, listing_number, award_number, period_start, period_end, amount, status)
    select org_id, id, name, funding_source, agency, listing_number, award_number, period_start, period_end, award_amount, status from grants where org_id = t on conflict do nothing;
  insert into grant_program_records (org_id, record, name, program, school_year, agency, identifier, period_start, period_end, amount, director, status, award)
    select f.org_id, f.id, f.name, f.program, f.school_year, f.agency, f.identifier, f.period_start, f.period_end, f.award + coalesce((select sum(change) from fp_amendments m where m.grant_id = f.id), 0), f.director, f.status, f.grant_ref
      from fp_grants f where f.org_id = t on conflict do nothing;

  -- The district plan, in public
  select * into pl from pf_plans where org_id = t and kind = 'District' and status = 'Approved' order by school_year desc limit 1;
  if pl.id is not null and not exists (select 1 from pf_publications where plan = pl.id) and _pf_private_words((select string_agg(z #>> '{}', ' . ') from jsonb_path_query(_pf_paper(pl.id, true), 'strict $.**{1 to last} ? (@.type() == "string")') z)) is null then
    insert into pf_publications (org_id, plan, content, content_sha256, published_by, published_at) values (t, pl.id, _pf_paper(pl.id, true), pl.content_sha256, pdir, now() - interval '20 days');
  end if;
  perform set_config('k12.org', '', true);
end $seed$;
