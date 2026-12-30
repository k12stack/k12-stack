-- 0865: each employee sees and prints their own W-2 figures.
-- When a year is over and its W-2s are right, Payroll gives everyone a copy: the figures are kept as given, so what a person printed stays what the
-- district says it gave. A correction makes a new copy and keeps the old one. It sits behind the same lock as the W-2 file (_file_stop, 0607): off in real
-- districts, a fresh code, and the district's own details. A Social Security number shows its last four digits only.
--
-- THE RULES USED, AND WHERE THEY WERE READ (Dec 30, 2026). Not confirmed by counsel or a CPA.
--   Copies B, C and 2 go to employees by January 31, or the next business day (Feb 1, 2027 for 2026); the number may be shortened on the employee's copy.
--     IRS General Instructions for Forms W-2 and W-3 (2026), https://www.irs.gov/instructions/iw2w3
--   A copy may be given only on screen when the employee has agreed to it first.   IRS Publication 1141, https://www.irs.gov/pub/irs-pdf/p1141.pdf
--     So this copy does not replace the paper one, and it says so. Taking an employee's agreement is not built.
create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> 1 then raise exception '0865: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

create table w2_copies (
  id bigserial primary key, tax_year int not null, person uuid not null references people(id) on delete cascade deferrable,
  figures jsonb not null, corrected boolean not null default false, given_by uuid references people(id) on delete set null deferrable, given_at timestamptz not null default now(), replaced_at timestamptz);
comment on table w2_copies is 'The W-2 figures each person was given for a year (0865). No Social Security number. A correction makes a new one and keeps the old.';
select _org_table('w2_copies');
create unique index w2_copies_one on w2_copies (org_id, person, tax_year) where replaced_at is null;
create policy payroll_staff on w2_copies for select to authenticated using ((select payroll_staff()));
create policy superintendent_reads on w2_copies for select to authenticated using ((select reads_all()));
grant select on w2_copies to authenticated;
select _legal_hold_guard_on('w2_copies');
insert into notification_topics (topic, module, label, required, default_channels, subject, body, link) values
  ('payroll.w_two', 'payroll', 'Your W-2 figures', true, '{inapp,email}', 'Your W-2 figures for {year}', 'Your W-2 figures for {year} are ready to view and print in My HR.', '#/campus/my-hr') on conflict (topic) do nothing;

-- One person's figures for the year, ready to keep; or why not
create function _w2_ready(p_year int) returns table (person uuid, figures jsonb, why text) language sql stable security definer set search_path = public as $$
  select x.person, jsonb_strip_nulls(jsonb_build_object('wages', x.wages, 'fit', x.fit, 'ss_wages', nullif(x.ss_wages, 0), 'ss', nullif(x.ss, 0), 'med_wages', x.med_wages, 'med', x.med, 'dependent_care', (x.boxes ->> '10')::numeric,
           'box12', (select nullif(jsonb_object_agg(b.key, b.value), '{}') from jsonb_each(x.boxes) b where b.key <> '10'), 'trs', nullif(x.trs, 0), 'retirement', x.trs > 0 or x.boxes ?| array['D', 'E', 'F', 'G', 'H', 'AA', 'BB'])),
         case when x.gap is not null then x.gap when not exists (select 1 from locked_numbers n where n.person = x.person and n.kind = 'tax' and n.status = 'Verified') then 'No verified Social Security number.'
              when not exists (select 1 from locked_numbers n where n.person = x.person and n.kind = 'facts' and n.status in ('Entered', 'Verified')) then 'No legal name and address.'
              when least(x.wages, x.fit, x.ss_wages, x.ss, x.med_wages, x.med) < 0 then 'A total for the year is below zero. Correct it with an adjustment.' end
    from _w2_rows(p_year) x where x.wages <> 0 or x.med_wages <> 0 or x.fit <> 0
$$;

-- Payroll gives the year's copies: new ones, and corrected ones where the figures changed since
create function give_w2_copies(p_year int, p_reason text default null) returns jsonb language plpgsql security definer set search_path = public set statement_timeout to '90s' set jit to off as $$
declare a jsonb; x record; n int := 0; fixed int := 0; left_ jsonb; practice boolean := (select kind <> 'district' from organizations where id = current_org());
begin
  a := _file_stop('payroll.file.make', 'payroll');
  if a is not null then return a; end if;
  if p_year is null or p_year < 2026 or p_year > extract(year from current_date)::int then return refuse('payroll.file.make', 'Choose 2026 or a later year that has been paid.'); end if;
  if p_year = extract(year from current_date)::int and not practice then return refuse('payroll.file.make', format('%s isn''t over. Give the copies in January, once the last pay of the year is released.', p_year)); end if;
  if exists (select 1 from pay_runs where status <> 'Released' and extract(year from pay_date) = p_year and exists (select 1 from pay_run_lines l where l.run = pay_runs.id)) and not practice then
    return refuse('payroll.file.make', format('A pay run dated in %s isn''t released yet. Release it, or send it back and move its date, first.', p_year)); end if;
  if exists (select 1 from _w2_ready(p_year) r join w2_copies c on c.person = r.person and c.tax_year = p_year and c.replaced_at is null where r.why is null and c.figures <> r.figures) and length(trim(coalesce(p_reason, ''))) < 5 then
    return refuse('payroll.file.make', 'Some people already have a copy and their figures have changed since. Say why, and each of them gets a corrected one.') || '{"again": true}'; end if;
  select coalesce(jsonb_agg(jsonb_build_object('name', p.full_name, 'why', r.why) order by p.full_name), '[]') into left_ from _w2_ready(p_year) r join people p on p.id = r.person where r.why is not null;
  for x in select r.person, r.figures, c.id as old from _w2_ready(p_year) r left join w2_copies c on c.person = r.person and c.tax_year = p_year and c.replaced_at is null where r.why is null and (c.id is null or c.figures <> r.figures) loop
    if x.old is not null then update w2_copies set replaced_at = now() where id = x.old; fixed := fixed + 1; else n := n + 1; end if;
    insert into w2_copies (tax_year, person, figures, corrected, given_by) values (p_year, x.person, x.figures, x.old is not null, current_person_id());
    perform notify(x.person, 'payroll.w_two', jsonb_build_object('year', p_year), null);
  end loop;
  perform write_audit('payroll.file.make', 'Allowed', format('W-2 figures for %s: %s given, %s corrected, %s left out%s', p_year, n, fixed, jsonb_array_length(left_), coalesce('; ' || nullif(left(trim(p_reason), 200), ''), '')));
  return jsonb_build_object('allowed', true, 'given', n, 'corrected', fixed, 'left_out', left_);
end $$;

create function w2_copies_status(p_year int) returns jsonb language plpgsql stable security definer set search_path = public as $$
begin
  if not payroll_staff() then return jsonb_build_object('allowed', false, 'reason', 'Payroll staff and the chief over Payroll see this.'); end if;
  return (select jsonb_build_object('allowed', true, 'stop', _numbers_stop(), 'given', count(*) filter (where c.replaced_at is null), 'corrected', count(*) filter (where c.replaced_at is null and c.corrected), 'at', max(c.given_at),
    'people', (select coalesce(jsonb_agg(jsonb_build_object('person', z.person, 'name', z.name) order by z.name), '[]') from (select y.person, _payroll_name(y.person) as name from w2_copies y join people p on p.id = y.person where y.tax_year = p_year and y.replaced_at is null and not p.active limit 200) z)) from w2_copies c where c.tax_year = p_year);
end $$;

-- What an employee sees: the years there is a copy for
create function my_w2s() returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('allowed', current_person_id() is not null, 'stop', _numbers_stop(), 'person', current_person_id(),
    'years', case when _numbers_stop() is null then (select coalesce(jsonb_agg(jsonb_build_object('year', tax_year, 'corrected', corrected, 'given_at', given_at) order by tax_year desc), '[]') from w2_copies where person = current_person_id() and replaced_at is null) else '[]'::jsonb end) $$;

-- The copy, as a paper both the website and the phone print. The person's own, or Payroll printing one for someone who can't sign in.
create function w2_paper(p_person uuid, p_year int) returns jsonb language plpgsql volatile security definer set search_path = public as $$
declare me uuid := current_person_id(); who uuid := coalesce(p_person, me); c w2_copies; f jsonb; d district_filing; t record; x record; why text; m text := 'FM$999,999,990.00'; b12 text[] := '{}'; k text; v numeric;
        names jsonb := '{"D":"before-tax 401(k)","E":"before-tax 403(b)","F":"before-tax 408(k)(6)","G":"457(b)","H":"501(c)(18)(D)","W":"health savings account, through the district","AA":"Roth 401(k)","BB":"Roth 403(b)","DD":"cost of health cover, not taxed"}';
begin
  if me is null or not (who = me or payroll_manager()) then return jsonb_build_object('allowed', false, 'reason', 'That W-2 isn''t yours to open.'); end if;
  why := _numbers_stop();
  if why is not null then return jsonb_build_object('allowed', false, 'reason', why); end if;
  if who <> me and not _mfa_fresh() then return jsonb_build_object('allowed', false, 'reason', 'Enter a code from your authenticator app again first. Then do this step once more.'); end if;
  select * into c from w2_copies where person = who and tax_year = p_year and replaced_at is null;
  if c.id is null then return jsonb_build_object('allowed', false, 'reason', format('There is no W-2 copy for %s yet. Payroll gives them after the year ends.', p_year)); end if;
  select * into d from district_filing; f := c.figures;
  select o.last4 into t from _open_numbers('tax', 'person', array[who]) o; select o.d into x from _open_numbers('facts', 'person', array[who]) o;
  for k, v in select key, value::numeric from jsonb_each_text(coalesce(f -> 'box12', '{}')) order by key loop b12 := b12 || array[format('12 %s, %s', k, coalesce(names ->> k, 'see the IRS''s list')), to_char(v, m)]; end loop;
  if who <> me then perform write_audit('payroll.w_two.open', 'Allowed', format('W-2 copy for %s opened for %s', p_year, who)); end if;
  return jsonb_build_object('allowed', true, 'title', format('W-2 figures for %s, %s', p_year, (select full_name from people where id = who)), 'made_at', c.given_at, 'blocks',
    _paper('h1', format('W-2, Wage and Tax Statement, %s', p_year)) || _paper('p', 'Copy for the employee''s records') || case when c.corrected then _paper('note', 'Corrected. This takes the place of the one you had before.') else '[]'::jsonb end
    || _paper_facts('a  Social Security number', 'XXX-XX-' || t.last4, 'b  Employer identification number', left(regexp_replace(d.ein, '\D', '', 'g'), 2) || '-' || substr(regexp_replace(d.ein, '\D', '', 'g'), 3),
         'c  Employer', concat_ws(', ', d.legal_name, d.street, d.street2, d.city, d.state || ' ' || d.zip),
         'e  Employee', concat_ws(' ', x.d ->> 'first', x.d ->> 'middle', x.d ->> 'last', x.d ->> 'suffix'), 'f  Address', concat_ws(', ', x.d ->> 'street', x.d ->> 'street2', x.d ->> 'city', concat_ws(' ', x.d ->> 'state', x.d ->> 'zip')))
    || _paper_facts('1  Wages, tips, other compensation', to_char((f ->> 'wages')::numeric, m), '2  Federal income tax withheld', to_char((f ->> 'fit')::numeric, m), '3  Social Security wages', to_char((f ->> 'ss_wages')::numeric, m), '4  Social Security tax withheld', to_char((f ->> 'ss')::numeric, m),
         '5  Medicare wages and tips', to_char((f ->> 'med_wages')::numeric, m), '6  Medicare tax withheld', to_char((f ->> 'med')::numeric, m), '10  Dependent care benefits', to_char((f ->> 'dependent_care')::numeric, m),
         '13  Retirement plan', case when (f ->> 'retirement')::boolean then 'Yes' end, '14a  Other: TRS member contributions', to_char((f ->> 'trs')::numeric, m))
    || case when cardinality(b12) > 0 then _paper_facts(variadic b12) else '[]'::jsonb end
    || _paper('p', 'Texas has no state income tax, so the state boxes are empty. Box 1 is lower than your pay because TRS and other before-tax amounts come out first.'),
    'foot', 'These are the figures on your Form W-2. The district still gives you the form itself on paper, unless you agreed to get it only on screen. If something is wrong, tell Payroll.');
end $$;

revoke all on function _w2_ready(int), give_w2_copies(int, text), w2_copies_status(int), my_w2s(), w2_paper(uuid, int) from public, anon, authenticated;
grant execute on function give_w2_copies(int, text), w2_copies_status(int), my_w2s(), w2_paper(uuid, int) to authenticated;
select _hand_functions_to_app();
