-- 0841: a budget book, a public budget page, a real spreadsheet of the budget, and one page of pictures for the Board each month.
--
-- 1. The book is written from the live budget: where the money comes from and goes (fund, function, object, campus or department),
--    the positions behind it, and this year beside next year. Finance writes the words at the front. It prints, and it downloads as
--    a spreadsheet with one sheet for each part.
-- 2. The public page shows a sealed copy of the book. It is off until the finance chief publishes one, for a proposed or an adopted
--    budget only, and the chief can take it down. The page never reads the live budget, so nothing changes there by itself.
-- 3. Tex. Educ. Code § 44.0041 asks for a summary of the proposed budget in categories the statute names. This book is not that
--    summary, and the screen says so: which accounts belong in each category, and the wording, are for counsel to confirm.
--    UNVERIFIED — LEGAL REVIEW REQUIRED.
-- 4. The monthly picture: spent against the budget and against the same time last year, cash, and the functions furthest along.
create table budget_books (
  version text not null, opening text check (length(opening) <= 8000), changes text check (length(changes) <= 8000), updated_by uuid references people(id), updated_at timestamptz not null default now());
comment on table budget_books is 'The words finance writes at the front of a budget version''s book: an opening, and what changed and why (0841).';
select _org_table('budget_books');
alter table budget_books add primary key (org_id, version), add foreign key (org_id, version) references budget_versions (org_id, id);
create table budget_publications (
  id uuid primary key default gen_random_uuid(), fiscal_year int not null, version text not null, kind text not null check (kind in ('Proposed', 'Adopted')), book jsonb not null, sha256 text not null, published_by uuid references people(id), published_at timestamptz not null default now(), ended_by uuid references people(id), ended_at timestamptz);
comment on table budget_publications is 'A sealed copy of a budget book the finance chief put on the district''s public page, and when it came down (0841).';
select _org_table('budget_publications');
create unique index budget_publications_one on budget_publications (org_id, fiscal_year) where ended_at is null;
select _legal_hold_guard_on(t) from unnest(array['budget_books', 'budget_publications']::regclass[]) t;
create policy finance_reads on budget_books for select to authenticated using ((select finance_staff()));
create policy superintendent_reads on budget_books for select to authenticated using ((select reads_all()));
create policy finance_reads on budget_publications for select to authenticated using ((select finance_staff()));
create policy superintendent_reads on budget_publications for select to authenticated using ((select reads_all()));

-- ---------------------------------------------------------------- the book, from the live budget
create function _budget_book(p_version text) returns jsonb language plpgsql stable security definer set search_path = public set jit = off as $$
declare v budget_versions; ad budget_adoptions; out jsonb;
begin
  select * into v from budget_versions where org_id = current_org() and id = p_version;
  if v.id is null then return null; end if;
  select * into ad from budget_adoptions where org_id = v.org_id and version = v.id;
  with a as materialized (select r.id, r.data -> 'fasrg' ->> 'fund' as fund, r.data -> 'fasrg' ->> 'function' as fn, r.data -> 'fasrg' ->> 'object' as object, r.data -> 'fasrg' ->> 'org' as org, fasrg_class(r.data -> 'fasrg') as class from records r where r.org_id = current_org() and r.kind = 'account_code'),
    m as (select account, sum(n) as n, sum(l) as l from (select account, amount as n, 0::numeric as l from budget_version_lines where org_id = v.org_id and version = v.id union all select account, 0, amount from budget_lines where org_id = v.org_id and fiscal_year = v.fiscal_year - 1) q group by 1),
    x as materialized (select a.*, m.n, m.l, a.class in ('revenue', 'other_source') as money_in from m join a on a.id = m.account where a.class in ('revenue', 'other_source', 'expenditure', 'other_use') and (m.n <> 0 or m.l <> 0)),
    fn_names as (select code, name, area_name as group_name from fasrg_functions where edition = fasrg_edition()),
    past as (select function_code as fn, sum(actual) as spent from budget_to_actual(v.fiscal_year - 2, fiscal_year_start(v.fiscal_year - 1) - 1) group by 1),
    pos as (select a.fn, count(*) filter (where p.status = 'Filled') as filled, count(*) filter (where p.status = 'Vacant') as vacant, count(*) filter (where p.status = 'Proposed') as new_, sum(p.fte) as fte from position_budget p join a on a.id = p.account where p.org_id = v.org_id and (p.status in ('Filled', 'Vacant') or p.status = 'Proposed' and p.decided = 'Approved') group by 1)
  select jsonb_build_object('district', _district_display(), 'version', v.id, 'kind', v.kind, 'fiscal_year', v.fiscal_year, 'starts', fiscal_year_start(v.fiscal_year), 'ends', fiscal_year_start(v.fiscal_year + 1) - 1, 'adopted_on', ad.adopted_on, 'board_action', ad.board_action,
    'opening', (select opening from budget_books b where b.org_id = v.org_id and b.version = v.id), 'changes', (select changes from budget_books b where b.org_id = v.org_id and b.version = v.id),
    'money_in', (select coalesce(sum(n), 0) from x where money_in), 'money_out', (select coalesce(sum(n), 0) from x where not money_in), 'last_in', (select coalesce(sum(l), 0) from x where money_in), 'last_out', (select coalesce(sum(l), 0) from x where not money_in),
    'past_year', case when exists (select 1 from past where spent <> 0) then v.fiscal_year - 2 end,
    'revenue', (select coalesce(jsonb_agg(jsonb_build_object('name', label, 'next', n, 'last', l) order by sort), '[]') from (select g.label, g.sort, sum(x.n) n, sum(x.l) l from x join _fc_groups() g on g.grp = _fc_group(x.object) where x.money_in group by 1, 2) z),
    'functions', (select coalesce(jsonb_agg(jsonb_build_object('code', fn, 'name', coalesce(f.name, 'Function ' || fn), 'group', f.group_name, 'next', z.n, 'last', z.l, 'past', z.spent) order by fn), '[]') from (select coalesce(q.fn, past.fn) as fn, coalesce(q.n, 0) as n, coalesce(q.l, 0) as l, past.spent from (select fn, sum(n) n, sum(l) l from x where not money_in group by 1) q left join past on past.fn = q.fn) z left join fn_names f on f.code = z.fn),
    'objects', (select coalesce(jsonb_agg(jsonb_build_object('name', label, 'next', n, 'last', l) order by sort), '[]') from (select g.label, g.sort, sum(x.n) n, sum(x.l) l from x join _fc_groups() g on g.grp = _fc_group(x.object) where not x.money_in group by 1, 2) z),
    'funds', (select coalesce(jsonb_agg(jsonb_build_object('code', fund, 'name', coalesce((select f.name from fasrg_funds f where f.edition = fasrg_edition() and z.fund::int between f.low and f.high order by f.high - f.low limit 1), 'Fund ' || fund), 'in', i, 'out', o, 'last_out', lo) order by fund), '[]') from (select fund, coalesce(sum(n) filter (where money_in), 0) i, coalesce(sum(n) filter (where not money_in), 0) o, coalesce(sum(l) filter (where not money_in), 0) lo from x group by 1) z),
    'places', (select coalesce(jsonb_agg(jsonb_build_object('code', org, 'name', coalesce(b.name, 'Organization ' || z.org), 'next', n, 'last', l) order by n desc), '[]') from (select org, sum(n) n, sum(l) l from x where not money_in group by 1) z left join budget_organizations b on b.org_id = v.org_id and b.code = z.org),
    'staff', (select coalesce(jsonb_agg(jsonb_build_object('code', pos.fn, 'name', coalesce(f.name, 'Function ' || pos.fn), 'filled', filled, 'vacant', vacant, 'new', new_, 'fte', fte) order by pos.fn), '[]') from pos left join fn_names f on f.code = pos.fn)) into out;
  return out;
end $$;
create function _book_version(p_ref text) returns text language sql stable security definer set search_path = public as $$
  select id from budget_versions where org_id = current_org() and (p_ref is null or id = p_ref) order by (status = 'Open') desc, fiscal_year desc, (kind = 'Adopted') desc, created_at desc limit 1 $$;
create function budget_book(p_version text) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare b jsonb;
begin
  if not (finance_staff() or reads_all()) then return jsonb_build_object('allowed', false, 'reason', 'The budget book is for finance until it is published. Ask finance for a copy.'); end if;
  b := _budget_book(p_version);
  if b is null then return jsonb_build_object('allowed', false, 'reason', format('There is no budget version %s. Open Budget book again.', p_version)); end if;
  return jsonb_build_object('allowed', true) || b;
end $$;
-- Every line, for the spreadsheet. The download goes in the audit log like any other list.
create function budget_book_lines(p_version text) returns jsonb language plpgsql security definer set search_path = public as $$
declare rows_ jsonb;
begin
  if not (finance_staff() or reads_all()) then return refuse('finance.budget.download', 'The budget''s lines are for finance. Ask finance for a copy.', p_version); end if;
  if not exists (select 1 from budget_versions where org_id = current_org() and id = p_version) then return refuse('finance.budget.download', format('There is no budget version %s. Open Budget book again.', p_version)); end if;
  select coalesce(jsonb_agg(jsonb_build_array(r.key, r.name, r.data -> 'fasrg' ->> 'fund', r.data -> 'fasrg' ->> 'function', r.data -> 'fasrg' ->> 'object', l.organization, b.amount, l.starting, l.asked, l.recommended, l.decided, l.amount) order by r.key), '[]') into rows_
    from budget_version_lines l join budget_versions v on v.org_id = l.org_id and v.id = l.version join records r on r.id = l.account left join budget_lines b on b.org_id = l.org_id and b.account = l.account and b.fiscal_year = v.fiscal_year - 1 where l.org_id = current_org() and l.version = p_version;
  perform write_audit('finance.budget.download', 'Allowed', format('%s: %s lines as a spreadsheet', p_version, jsonb_array_length(rows_)));
  return jsonb_build_object('allowed', true, 'rows', rows_);
end $$;
create function save_budget_words(p_version text, p_opening text default null, p_changes text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('finance.budget.prepare', dept_for('accounts_payable'));
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if not exists (select 1 from budget_versions where org_id = current_org() and id = p_version) then return refuse('finance.budget.prepare', format('There is no budget version %s. Open Budget book again.', p_version)); end if;
  if greatest(length(coalesce(p_opening, '')), length(coalesce(p_changes, ''))) > 8000 then return refuse('finance.budget.prepare', 'That is longer than the page holds. Keep each part under 8,000 letters.', p_version); end if;
  insert into budget_books (version, opening, changes, updated_by) values (p_version, nullif(trim(p_opening), ''), nullif(trim(p_changes), ''), current_person_id())
    on conflict (org_id, version) do update set opening = excluded.opening, changes = excluded.changes, updated_by = excluded.updated_by, updated_at = now();
  return a;
end $$;

-- ---------------------------------------------------------------- the public page
create function publish_budget_book(p_version text) returns jsonb language plpgsql security definer set search_path = public as $$
declare b jsonb; id_ uuid;
begin
  if not finance_chief() then return refuse('finance.budget.publish', 'Only the finance chief puts the budget on the public page. Ask them to publish it.', p_version); end if;
  b := _budget_book(p_version);
  if b is null then return refuse('finance.budget.publish', format('There is no budget version %s. Open Budget book again.', p_version)); end if;
  if b ->> 'kind' not in ('Proposed', 'Adopted') then return refuse('finance.budget.publish', 'A working budget is not published. Make it the proposed budget first, or publish it once the Board adopts it.', p_version); end if;
  update budget_publications set ended_at = now(), ended_by = current_person_id() where org_id = current_org() and fiscal_year = (b ->> 'fiscal_year')::int and ended_at is null;
  insert into budget_publications (fiscal_year, version, kind, book, sha256, published_by) values ((b ->> 'fiscal_year')::int, p_version, b ->> 'kind', b, encode(sha256(convert_to(b::text, 'UTF8')), 'hex'), current_person_id()) returning id into id_;
  perform write_audit('finance.budget.publish', 'Allowed', format('%s, %s, fiscal year %s', p_version, b ->> 'kind', b ->> 'fiscal_year'));
  return jsonb_build_object('allowed', true, 'id', id_);
end $$;
create function take_down_budget_book(p_id uuid) returns jsonb language plpgsql security definer set search_path = public as $$
begin
  if not finance_chief() then return refuse('finance.budget.publish', 'Only the finance chief takes the budget off the public page. Ask them to do it.', p_id::text); end if;
  update budget_publications set ended_at = now(), ended_by = current_person_id() where org_id = current_org() and id = p_id and ended_at is null;
  if not found then return refuse('finance.budget.publish', 'That copy is not on the public page any more. Open the page to see what is there now.', p_id::text); end if;
  perform write_audit('finance.budget.publish', 'Allowed', 'Taken down: ' || p_id);
  return jsonb_build_object('allowed', true);
end $$;
create function public_budget(p_district text, p_year int default null) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare o record; p budget_publications;
begin
  select * into o from _hire_orgs(p_district) limit 1;
  if o.id is null then return jsonb_build_object('found', false); end if;
  perform set_config('k12.org', o.id::text, true);
  select * into p from budget_publications where org_id = o.id and ended_at is null and (p_year is null or fiscal_year = p_year) order by fiscal_year desc limit 1;
  if p.id is null then return jsonb_build_object('found', true, 'open', false); end if;
  return jsonb_build_object('found', true, 'open', true, 'years', (select jsonb_agg(fiscal_year order by fiscal_year desc) from budget_publications where org_id = o.id and ended_at is null), 'published_on', (p.published_at at time zone _tz())::date, 'sha256', p.sha256, 'book', p.book - 'version');
end $$;
create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare d text := pg_get_functiondef(p_fn); n int;
begin
  n := (length(d) - length(replace(d, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception '% has % places to change in %, expected %', p_fn, n, left(p_from, 60), p_times; end if;
  execute replace(d, p_from, p_to);
end $$;
do $$ begin
  perform pg_temp.swap('_district_portals()', $x$      jsonb_build_object('key', 'board', 'name', 'Board meetings',$x$, $x$      jsonb_build_object('key', 'budget', 'name', 'The budget', 'open', exists (select 1 from budget_publications where org_id = current_org() and ended_at is null),
        'blurb', 'Where the district''s money comes from, where it goes, and what changed from last year.'),
      jsonb_build_object('key', 'board', 'name', 'Board meetings',$x$);
end $$;

-- ---------------------------------------------------------------- the screen, for the website and the phone
create function _book_pct(p_next numeric, p_last numeric) returns text language sql immutable set search_path = public as $$
  select case when coalesce(p_last, 0) = 0 then case when coalesce(p_next, 0) = 0 then 'No change' else 'New' end when round(100 * (p_next - p_last) / abs(p_last), 1) = 0 then 'No change' else case when p_next > p_last then 'Up ' else 'Down ' end || _sc_pct(abs(100 * (p_next - p_last) / p_last)) end $$;
create function _book_section(p_title text, p_rows jsonb, p_year int, p_empty text) returns jsonb language sql stable set search_path = public as $$
  select _gc_sec(p_title, (select jsonb_agg(_gc_row(jsonb_build_object('id', coalesce(r ->> 'code', r ->> 'name'), 'title', r ->> 'name', 'value', _sc_money((r ->> 'next')::numeric), 'detail', _book_pct((r ->> 'next')::numeric, (r ->> 'last')::numeric) || ' from ' || _sc_money((r ->> 'last')::numeric))) order by n) from jsonb_array_elements(p_rows) with ordinality w(r, n)), p_empty,
    jsonb_build_object('table', _sc_table(array[p_title, _fy(p_year), _fy(p_year - 1), 'Change'], (select jsonb_agg(jsonb_build_array(r ->> 'name', _sc_money((r ->> 'next')::numeric), _sc_money((r ->> 'last')::numeric), _book_pct((r ->> 'next')::numeric, (r ->> 'last')::numeric)) order by n) from jsonb_array_elements(p_rows) with ordinality w(r, n))))) $$;
-- The figures as tiles, a chart and lists: the same on the staff screen and on the public page
create function _book_parts(b jsonb) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare fy int := (b ->> 'fiscal_year')::int;
begin
  return jsonb_build_object('tiles', jsonb_build_array(_gc_tile('Money in', _sc_money((b ->> 'money_in')::numeric), null, _book_pct((b ->> 'money_in')::numeric, (b ->> 'last_in')::numeric) || ' from ' || _fy(fy - 1)), _gc_tile('Money out', _sc_money((b ->> 'money_out')::numeric), null, _book_pct((b ->> 'money_out')::numeric, (b ->> 'last_out')::numeric) || ' from ' || _fy(fy - 1)),
      _gc_tile('Left over', case when (b ->> 'money_in')::numeric = 0 then 'No revenue entered' else _sc_money((b ->> 'money_in')::numeric - (b ->> 'money_out')::numeric) end, case when (b ->> 'money_in')::numeric > 0 and (b ->> 'money_in')::numeric < (b ->> 'money_out')::numeric then 'warn' end), _gc_tile('Positions', (select _sc_int(coalesce(sum((s ->> 'filled')::int + (s ->> 'vacant')::int + (s ->> 'new')::int), 0)) from jsonb_array_elements(b -> 'staff') s), null, 'Filled, vacant and approved new')),
    'chart', case when jsonb_array_length(b -> 'objects') > 0 then jsonb_build_object('kind', 'bar', 'title', 'What the money buys', 'unit', 'money', 'x', (select jsonb_agg(o ->> 'name' order by n) from jsonb_array_elements(b -> 'objects') with ordinality w(o, n)), 'series', jsonb_build_array(jsonb_build_object('name', _fy(fy - 1), 'values', (select jsonb_agg((o ->> 'last')::numeric order by n) from jsonb_array_elements(b -> 'objects') with ordinality w(o, n))), jsonb_build_object('name', _fy(fy), 'values', (select jsonb_agg((o ->> 'next')::numeric order by n) from jsonb_array_elements(b -> 'objects') with ordinality w(o, n))))) end,
    'sections', case when b ->> 'opening' is not null or b ->> 'changes' is not null then jsonb_build_array(_gc_sec('The front page', (select jsonb_agg(_gc_row(jsonb_build_object('id', k, 'title', t, 'body', w))) from (values ('opening', 'Opening', b ->> 'opening'), ('changes', 'What changed and why', b ->> 'changes')) z(k, t, w) where w is not null), null, '{"read":true}')) else '[]'::jsonb end
      || jsonb_build_array(_book_section('Where the money comes from', b -> 'revenue', fy, 'No revenue is in this version yet.'), _book_section('What the money does', b -> 'functions', fy, 'No spending is in this version yet.'), _book_section('What the money buys', b -> 'objects', fy, 'No spending is in this version yet.'), _book_section('Campuses and departments', b -> 'places', fy, 'No spending is in this version yet.'),
        _gc_sec('Funds', (select jsonb_agg(_gc_row(jsonb_build_object('id', f ->> 'code', 'title', f ->> 'name', 'value', _sc_money((f ->> 'out')::numeric), 'detail', format('Fund %s · %s in · %s in %s', f ->> 'code', _sc_money((f ->> 'in')::numeric), _sc_money((f ->> 'last_out')::numeric), _fy(fy - 1)))) order by n) from jsonb_array_elements(b -> 'funds') with ordinality w(f, n)), 'No fund yet.'),
        _gc_sec('Positions', (select jsonb_agg(_gc_row(jsonb_build_object('id', s ->> 'code', 'title', s ->> 'name', 'value', trim_scale((s ->> 'fte')::numeric) || ' FTE', 'detail', format('%s filled, %s vacant, %s new', s ->> 'filled', s ->> 'vacant', s ->> 'new'))) order by n) from jsonb_array_elements(b -> 'staff') with ordinality w(s, n)), 'No position has an account yet.', '{"footer":"Counted from Human Resources by the account each position is paid from. Nothing is kept from last year to compare with."}')));
end $$;
create function finance_budget_book_screen(p_args jsonb) returns jsonb language plpgsql stable security definer set search_path = public set jit = off as $$
declare vid text := _book_version(p_args ->> 'ref'); b jsonb; pub budget_publications; may boolean := check_authority(current_person_id(), 'finance.budget.prepare', dept_for('accounts_payable')) is null; acts jsonb := '[]'; fy int; stale boolean;
begin
  if not (finance_staff() or reads_all()) then return null; end if;
  if vid is null then
    if p_args ->> 'ref' is not null then return null; end if;
    return jsonb_build_object('intro', 'The budget as a book: where the money comes from, where it goes, and what changed.', 'empty', 'No budget version yet. Start one under Next year''s budget.', 'tiles', '[]'::jsonb, 'sections', '[]'::jsonb, 'actions', '[]'::jsonb);
  end if;
  b := _budget_book(vid); fy := (b ->> 'fiscal_year')::int;
  select * into pub from budget_publications where org_id = current_org() and fiscal_year = fy and ended_at is null;
  stale := pub.id is not null and pub.sha256 <> encode(sha256(convert_to(b::text, 'UTF8')), 'hex');
  if may then acts := acts || jsonb_build_array(_gc_a('words', 'Write the front page', 'save_budget_words', jsonb_build_object('p_version', vid), jsonb_build_array(_gc_f('p_opening', 'Opening', 'long', false, b ->> 'opening', '{"help":"A few sentences from the superintendent or the finance chief, in plain words."}'), _gc_f('p_changes', 'What changed and why', 'long', false, b ->> 'changes')), '{"done":"Saved."}')); end if;
  if finance_chief() and b ->> 'kind' in ('Proposed', 'Adopted') and (pub.id is null or stale) then acts := acts || jsonb_build_array(_gc_a('publish', case when pub.id is null then 'Put it on the public page' else 'Publish the newer figures' end, 'publish_budget_book', jsonb_build_object('p_version', vid), '[]',
      jsonb_build_object('style', 'primary', 'done', 'It is on the public page.', 'confirm', format('Anyone can read this %s budget on the district''s public page. It shows totals and counts of positions, and no one''s name or pay. Publish it?', lower(b ->> 'kind'))))); end if;
  if finance_chief() and pub.id is not null then acts := acts || jsonb_build_array(_gc_a('down', 'Take it off the public page', 'take_down_budget_book', jsonb_build_object('p_id', pub.id), '[]', '{"style":"destructive","done":"It is off the public page.","confirm":"Take this budget off the public page?"}')); end if;
  return jsonb_build_object('intro', format('%s budget for fiscal year %s to %s, written from the live figures.', b ->> 'kind', fy - 1, right(fy::text, 2)),
    'note', concat_ws(' ', case when pub.id is null then 'It is not on the public page.' else format('On the public page since %s%s.', _gc_day((pub.published_at at time zone _tz())::date), case when stale then ', and the figures have changed since' else '' end) end,
      case when b ->> 'kind' = 'Working' then 'A working budget can''t be published.' end, 'This book is not the summary Tex. Educ. Code § 44.0041 asks a district to post with its notice. Counsel confirms that summary''s categories and wording.'),
    'pick', (select case when count(*) > 1 then jsonb_build_object('label', 'Budget', 'ref', vid, 'options', jsonb_agg(jsonb_build_object('value', id, 'label', format('%s, %s (%s)', _fy(fiscal_year), lower(kind), id)) order by fiscal_year desc, created_at desc)) end from budget_versions where org_id = current_org()),
    'version', vid, 'actions', acts) || _book_parts(b);
end $$;

-- The public page, described once for the website's phone view and the app (public_board_screen, 0362)
create function _portal_budget(p_district text, p_ref text) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare r jsonb := public_budget(p_district, case when p_ref ~ '^[0-9]{4}$' then p_ref::int end); b jsonb := r -> 'book';
begin
  if not coalesce((r ->> 'open')::boolean, false) then return jsonb_build_object('title', 'The budget', 'intro', 'This district has not published its budget here.', 'sections', '[]'::jsonb, 'empty', 'Nothing is published yet. Ask the district.'); end if;
  return jsonb_build_object('title', 'The budget', 'intro', format('%s for fiscal year %s to %s. Published %s.', case b ->> 'kind' when 'Adopted' then format('The budget the Board adopted on %s,', _gc_day((b ->> 'adopted_on')::date)) else 'The proposed budget. The Board has not adopted it. It is' end, (b ->> 'fiscal_year')::int - 1, right(b ->> 'fiscal_year', 2), _gc_day((r ->> 'published_on')::date)),
    'pick', case when jsonb_array_length(r -> 'years') > 1 then jsonb_build_object('label', 'Year', 'ref', b ->> 'fiscal_year', 'options', (select jsonb_agg(jsonb_build_object('value', y, 'label', 'FY ' || y) order by y desc) from jsonb_array_elements_text(r -> 'years') y)) end) || _book_parts(b);
end $$;
do $$ begin
  perform pg_temp.swap('public_board_screen(text,text,text,text)', $x$ when 'Packet' then _gov_portal_packet(p_district, ref) end;$x$, $x$ when 'Packet' then _gov_portal_packet(p_district, ref) when 'Budget' then _portal_budget(p_district, ref) end;$x$);
end $$;

-- ---------------------------------------------------------------- one page for the Board each month
create function _board_picture(p_month date) returns jsonb language plpgsql stable security definer set search_path = public set jit = off as $$
declare m0 date := date_trunc('month', p_month)::date; m1 date := (date_trunc('month', p_month) + interval '1 month - 1 day')::date; fy int := fiscal_year(m1); s0 date := fiscal_year_start(fy); share numeric; out jsonb;
begin
  share := (extract(year from m0) * 12 + extract(month from m0) - extract(year from s0) * 12 - extract(month from s0) + 1) / 12.0;
  with nowx as materialized (select * from budget_to_actual(fy, m1)), was as materialized (select * from budget_to_actual(fy - 1, (m1 - interval '1 year')::date)),
    f as (select n.function_code as code, sum(n.budget) as budget, sum(n.actual) as spent, sum(n.encumbered) as held, sum(n.remaining) as remaining_ from nowx n group by 1),
    rv as (select sum(case when l.d >= m0 then l.v else 0 end) as in_month, sum(l.v) as so_far from (select e.entry_date as d, sum(l.credit - l.debit) as v from journal_lines l join journal_entries e on e.id = l.entry join records r on r.id = l.account where e.org_id = current_org() and journal_in_books(e.status) and not journal_is_closing(e.source) and fasrg_class(r.data -> 'fasrg') = 'revenue' and e.entry_date between s0 and m1 group by 1) l),
    mm as (select g::date as m from generate_series(s0, m0, interval '1 month') g),
    sp as (select date_trunc('month', e.entry_date)::date as m, sum(l.debit - l.credit) as v from journal_lines l join journal_entries e on e.id = l.entry join records r on r.id = l.account where e.org_id = current_org() and journal_in_books(e.status) and not journal_is_closing(e.source) and fasrg_class(r.data -> 'fasrg') = 'expenditure' and r.data -> 'fasrg' ->> 'function' <> '00' and e.entry_date between s0 and m1 group by 1)
  select jsonb_build_object('month', m0, 'through', m1, 'fiscal_year', fy, 'year_share', round(100 * share, 0), 'district', _district_display(),
    'budget', (select coalesce(sum(budget), 0) from f), 'spent', (select coalesce(sum(spent), 0) from f), 'held', (select coalesce(sum(held), 0) from f), 'left', (select coalesce(sum(remaining_), 0) from f), 'spent_last_year', (select sum(actual) from was having sum(abs(actual)) > 0),
    'came_in', (select so_far from rv), 'came_in_month', (select in_month from rv),
    'months', (select jsonb_agg(jsonb_build_object('month', mm.m, 'spent', coalesce(sp.v, 0)) order by mm.m) from mm left join sp on sp.m = mm.m),
    'functions', (select coalesce(jsonb_agg(jsonb_build_object('code', code, 'name', coalesce((select name from fasrg_functions z where z.edition = fasrg_edition() and z.code = f.code), 'Function ' || code), 'budget', budget, 'spent', spent, 'held', held, 'used', case when budget > 0 then round(100 * (spent + held) / budget, 0) end) order by budget desc), '[]') from f where budget <> 0 or spent <> 0),
    'funds', (select coalesce(jsonb_agg(jsonb_build_object('code', fund, 'name', coalesce((select z.name from fasrg_funds z where z.edition = fasrg_edition() and q.fund::int between z.low and z.high order by z.high - z.low limit 1), 'Fund ' || fund), 'budget', budget, 'spent', spent, 'held', held) order by fund), '[]') from (select fund, sum(budget) budget, sum(actual) spent, sum(encumbered) held from nowx group by 1 having sum(abs(budget) + abs(actual)) <> 0) q),
    'cash', (select coalesce(jsonb_agg(jsonb_build_object('name', name, 'balance', _bank_cash_on(bank_account, m1)) order by key), '[]') from cash_by_bank_account)) into out;
  return out;
end $$;
create function finance_board_picture_screen(p_args jsonb) returns jsonb language plpgsql stable security definer set search_path = public set jit = off as $$
declare m date; b jsonb; last_ date;
begin
  if not (finance_staff() or reads_all()) then return null; end if;
  -- The month that ended last, unless another is chosen
  last_ := (date_trunc('month', (now() at time zone _tz())::date) - interval '1 month')::date;
  begin m := coalesce((nullif(p_args ->> 'ref', '') || '-01')::date, last_); exception when others then return null; end;
  if m > (now() at time zone _tz())::date or m < last_ - interval '5 years' then return null; end if;
  b := _board_picture(m);
  return jsonb_build_object('intro', format('%s on one page, for the Board: money spent against the budget, and cash.', to_char(m, 'FMMonth YYYY')), 'picture', b,
    'pick', jsonb_build_object('label', 'Month', 'ref', to_char(m, 'YYYY-MM'), 'options', (select jsonb_agg(jsonb_build_object('value', to_char(g, 'YYYY-MM'), 'label', to_char(g, 'FMMonth YYYY')) order by g desc) from (select generate_series(last_ - interval '17 months', last_ + interval '1 month', interval '1 month') g union select m) q)),
    'note', case when m = date_trunc('month', (now() at time zone _tz())::date)::date then 'This month is not over, so the figures will change.' end,
    'tiles', jsonb_build_array(_gc_tile('Spent so far', _sc_money((b ->> 'spent')::numeric), null, case when (b ->> 'budget')::numeric > 0 then format('%s of the budget, with %s percent of the year gone', _sc_pct(100 * (b ->> 'spent')::numeric / (b ->> 'budget')::numeric), b ->> 'year_share') end),
      _gc_tile('On order', _sc_money((b ->> 'held')::numeric), null, 'Promised on purchase orders'), _gc_tile('Left', _sc_money((b ->> 'left')::numeric), case when (b ->> 'left')::numeric < 0 then 'bad' end), _gc_tile('Same time last year', coalesce(_sc_money((b ->> 'spent_last_year')::numeric), 'Not on file'), null, 'Spent'), _gc_tile('Came in so far', coalesce(_sc_money((b ->> 'came_in')::numeric), '$0'))),
    'chart', jsonb_build_object('kind', 'bar', 'title', 'Spent each month', 'unit', 'money', 'x', (select jsonb_agg(to_char((x ->> 'month')::date, 'FMMon') order by n) from jsonb_array_elements(b -> 'months') with ordinality w(x, n)), 'series', jsonb_build_array(jsonb_build_object('name', 'Spent', 'values', (select jsonb_agg((x ->> 'spent')::numeric order by n) from jsonb_array_elements(b -> 'months') with ordinality w(x, n))))),
    'sections', jsonb_build_array(_gc_sec('What the money does', (select jsonb_agg(_gc_row(jsonb_build_object('id', x ->> 'code', 'title', x ->> 'name', 'value', case when x ->> 'used' is not null then (x ->> 'used') || ' percent used' else 'No budget' end, 'tone', case when (x ->> 'used')::numeric > 100 or x ->> 'used' is null then 'bad' when (x ->> 'used')::numeric > (b ->> 'year_share')::numeric + 10 then 'warn' end, 'status', case when (x ->> 'used')::numeric > 100 or x ->> 'used' is null then 'Over' when (x ->> 'used')::numeric > (b ->> 'year_share')::numeric + 10 then 'Ahead of the year' end,
            'detail', format('%s spent and %s on order, of %s', _sc_money((x ->> 'spent')::numeric), _sc_money((x ->> 'held')::numeric), _sc_money((x ->> 'budget')::numeric)))) order by n) from jsonb_array_elements(b -> 'functions') with ordinality w(x, n)), 'No budget for this year yet.', jsonb_build_object('footer', format('%s percent of the fiscal year is over. More than ten points ahead of that says so, because many costs come once a year.', b ->> 'year_share'))),
      _gc_sec('By fund', (select jsonb_agg(_gc_row(jsonb_build_object('id', x ->> 'code', 'title', (x ->> 'code') || ' ' || (x ->> 'name'), 'value', _sc_money((x ->> 'spent')::numeric), 'detail', format('of %s, with %s on order', _sc_money((x ->> 'budget')::numeric), _sc_money((x ->> 'held')::numeric)))) order by n) from jsonb_array_elements(b -> 'funds') with ordinality w(x, n)), 'No fund yet.'),
      _gc_sec('Cash in the bank', (select jsonb_agg(_gc_row(jsonb_build_object('id', x ->> 'name', 'title', x ->> 'name', 'value', _sc_money((x ->> 'balance')::numeric))) order by n) from jsonb_array_elements(b -> 'cash') with ordinality w(x, n)), 'No bank account yet.', jsonb_build_object('footer', format('From posted entries through %s.', _gc_day((b ->> 'through')::date))))), 'actions', '[]'::jsonb);
end $$;

insert into app_menu_screens (stack, screen, needs) values
  ('business_office', 'Budget book', array['part:work:accounts_payable', 'part:work:purchasing']::text[]), ('business_office', 'Monthly picture', array['part:work:accounts_payable', 'part:work:purchasing']::text[]);
select _register_app_screen('business_office', 'Budget book', 'Business and Finance', 'Budget book', 'book', '_app_menu_may(text,text)', 31);
select _register_app_screen('business_office', 'Monthly picture', 'Business and Finance', 'Monthly picture', 'chart.bar.xaxis', '_app_menu_may(text,text)', 251);
select _register_provider('screen', 'finance.budget_book', 'finance', 'finance_budget_book_screen(jsonb)', 'business_office/Budget book');
select _register_provider('screen', 'finance.board_picture', 'finance', 'finance_board_picture_screen(jsonb)', 'business_office/Monthly picture');
revoke all on function _budget_book(text), _book_version(text), budget_book(text), budget_book_lines(text), save_budget_words(text, text, text), publish_budget_book(text), take_down_budget_book(uuid), public_budget(text, int), _book_pct(numeric, numeric), _book_section(text, jsonb, int, text), finance_budget_book_screen(jsonb), _book_parts(jsonb), _portal_budget(text, text), _board_picture(date), finance_board_picture_screen(jsonb) from public, anon, authenticated;
grant execute on function budget_book(text), budget_book_lines(text), save_budget_words(text, text, text), publish_budget_book(text), take_down_budget_book(uuid) to authenticated;
grant execute on function public_budget(text, int) to anon, authenticated;
select _hand_functions_to_app();
