-- 0842: what was spent beside what was planned, and files on a plan review.
--
-- 1. A plan said what each strategy would cost and never what was spent. Planning keeps no books of its own (0214), so it asks Finance
--    by an event and Finance answers with its own figures for the accounts and awards the plan names. An amount is shown as spent only
--    where it can be tied: the account or the award is named by that strategy and by no other plan. Everything else says plainly why it
--    can't be. Nothing is split by guesswork. The answer is kept for an hour, so opening a plan does not ask every time.
-- 2. It is for whoever leads the plan, Planning and Accountability, finance and the superintendent. Others see what was planned.
-- 3. A review names the evidence it rests on. Now the files can be on it, until it is filed.
create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare d text := pg_get_functiondef(p_fn); n int;
begin
  n := (length(d) - length(replace(d, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception '% has % places to change in %, expected %', p_fn, n, left(p_from, 60), p_times; end if;
  execute replace(d, p_from, p_to);
end $$;

create table pf_spending (
  fiscal_year int not null, kind text not null check (kind in ('account', 'award')), ref text not null, name text, award text, spent numeric(14,2), held numeric(14,2), heard_at timestamptz not null default now());
comment on table pf_spending is 'What Finance last said was spent on an account or an award a plan names (0842). award is the award an account''s spending counts on. No spent figure means Finance does not know that account or award.';
select _org_table('pf_spending');
alter table pf_spending add primary key (org_id, fiscal_year, kind, ref);
create policy pf_spending_reads on pf_spending for select to authenticated using ((select finance_staff()));
create policy superintendent_reads on pf_spending for select to authenticated using ((select reads_all()));

-- ---------------------------------------------------------------- Finance answers from the general ledger
create function finance_on_plan_spending_asked(p_event bigint) returns void language plpgsql security definer set search_path = public set jit = off as $$
declare e events; out jsonb;
begin
  select * into e from events where id = p_event;
  with i as (select x ->> 'kind' as kind, x ->> 'ref' as ref, (x ->> 'fiscal_year')::int as fy from jsonb_array_elements(e.payload -> 'items') x),
    y as (select i.*, fiscal_year_start(i.fy) as a, fiscal_year_start(i.fy + 1) - 1 as z from i),
    ac as (select y.*, r.id, r.name, r.key, r.data -> 'fasrg' as f from y join records r on y.kind = 'account' and r.org_id = e.org_id and r.kind = 'account_code' and r.id::text = y.ref),
    aw as (select y.*, g.id, g.name, g.fund from y join grants g on y.kind = 'award' and g.org_id = e.org_id and g.id = y.ref)
  select jsonb_agg(q.j) into out from (
    select jsonb_build_object('kind', 'account', 'ref', ref, 'fiscal_year', fy, 'name', key, 'award', _award_for(f ->> 'fund', f ->> 'year', f ->> 'sub', least(z, greatest(a, current_date))),
        'spent', (select coalesce(sum(l.debit - l.credit), 0) from journal_lines l join journal_entries j on j.id = l.entry where l.account = ac.id and journal_in_books(j.status) and not journal_is_closing(j.source) and j.entry_date between a and z),
        'held', (select coalesce(sum(case g.kind when 'encumbrance' then g.amount when 'liquidation' then -g.amount else 0 end), 0) from ledger g where g.account = ac.id and g.fiscal_year = ac.fy)) as j from ac
    union all select jsonb_build_object('kind', 'award', 'ref', ref, 'fiscal_year', fy, 'name', name, 'award', id, 'spent', (select coalesce(sum(c.amount), 0) from _grant_costs(aw.fund) c where c.award = aw.id and c.cost_date between a and z)) from aw
    union all select jsonb_build_object('kind', kind, 'ref', ref, 'fiscal_year', fy) from y where not exists (select 1 from ac where ac.ref = y.ref and ac.fy = y.fy) and not exists (select 1 from aw where aw.ref = y.ref and aw.fy = y.fy)) q;
  perform _publish('finance.plan_spending.sent', jsonb_build_object('items', coalesce(out, '[]')), p_event);
end $$;
create function planning_on_plan_spending(p_event bigint) returns void language plpgsql security definer set search_path = public as $$
declare e events;
begin
  select * into e from events where id = p_event;
  insert into pf_spending (org_id, fiscal_year, kind, ref, name, award, spent, held, heard_at)
    select e.org_id, (x ->> 'fiscal_year')::int, x ->> 'kind', x ->> 'ref', x ->> 'name', x ->> 'award', (x ->> 'spent')::numeric, (x ->> 'held')::numeric, now() from jsonb_array_elements(e.payload -> 'items') x
  on conflict (org_id, fiscal_year, kind, ref) do update set name = excluded.name, award = excluded.award, spent = excluded.spent, held = excluded.held, heard_at = excluded.heard_at;
end $$;
insert into subscriptions (stack, pattern, purpose, handler) values
  ('finance', 'planning.plan_spending.asked', 'A plan is open: answer with what was spent on the accounts and awards it names', 'finance_on_plan_spending_asked'),
  ('planning', 'finance.plan_spending.sent', 'What was spent on each account and award a plan names, beside what was planned', 'planning_on_plan_spending')
on conflict (stack, pattern) do update set purpose = excluded.purpose, handler = excluded.handler;

-- ---------------------------------------------------------------- what can be tied, and what can't
-- Every planned amount this plan names, and every one another plan in force names. A version and the one it replaces are one plan.
create function _pf_named(p_plan uuid) returns table (id uuid, strategy uuid, plan uuid, mine boolean, source text, planned numeric, fy int, kind text, ref text, award text, name text, spent numeric, held numeric, heard timestamptz) language sql stable security definer set search_path = public as $$
  select f.id, f.strategy, p.id, p.id = p_plan, f.source, f.planned, f.fiscal_year, k.kind, k.ref, case k.kind when 'award' then k.ref else s.award end, coalesce(s.name, (select r.key from records r where r.id = f.account), f.grant_ref), s.spent, s.held, s.heard_at
    from pf_funding f join pf_strategies t on t.id = f.strategy join pf_objectives o on o.id = t.objective join pf_goals g on g.id = o.goal join pf_plans p on p.id = g.plan
    cross join lateral (select case when f.account is not null then 'account' when nullif(f.grant_ref, '') is not null then 'award' end as kind, coalesce(f.account::text, nullif(f.grant_ref, '')) as ref) k
    left join pf_spending s on s.org_id = f.org_id and s.fiscal_year = f.fiscal_year and s.kind = k.kind and s.ref = k.ref
   where f.org_id = current_org() and not f.withdrawn and (p.id = p_plan or p.status in ('Approved', 'Submitted') and p.id is distinct from (select revises from pf_plans where id = p_plan) and p.revises is distinct from p_plan) $$;

create function _pf_money(p_plan uuid) returns jsonb language sql stable security definer set search_path = public as $$
  with n as materialized (select * from _pf_named(p_plan)),
    -- Another amount that names the same money: the same account, the same award, or an account whose spending counts on the award
    m as (select a.*, exists (select 1 from n b where b.id <> a.id and b.fy = a.fy and b.kind is not null and (b.kind = a.kind and b.ref = a.ref or a.kind = 'award' and b.award = a.ref)) as twin,
        (select count(*) from n b where b.id <> a.id and b.fy = a.fy and b.kind is not null and b.strategy <> a.strategy and (b.kind = a.kind and b.ref = a.ref or a.kind = 'award' and b.award = a.ref)) as elsewhere,
        exists (select 1 from n b where not b.mine and b.fy = a.fy and b.kind is not null and (b.kind = a.kind and b.ref = a.ref or a.kind = 'award' and b.award = a.ref)) as other_plan from n a where a.mine),
    l as (select m.*, case when kind is null then 'no name' when heard is null then 'not heard' when spent is null then 'not known' when elsewhere > 0 then 'shared' when twin then 'together' else 'tied' end as state from m),
    -- One figure for each account or award, and an account inside an award that is counted is not counted again
    st as (select strategy, fy, kind, ref, max(award) as award, max(spent) as spent, max(held) as held from l where state in ('tied', 'together') group by 1, 2, 3, 4),
    st2 as (select * from st x where not (x.kind = 'account' and exists (select 1 from st w where w.strategy = x.strategy and w.fy = x.fy and w.kind = 'award' and w.ref = x.award))),
    pl as (select fy, kind, ref, max(award) as award, max(spent) as spent, max(held) as held from l where spent is not null and not other_plan group by 1, 2, 3),
    pl2 as (select * from pl x where not (x.kind = 'account' and exists (select 1 from pl w where w.fy = x.fy and w.kind = 'award' and w.ref = x.award)))
  select jsonb_build_object(
    'planned', (select coalesce(sum(planned), 0) from l), 'spent', (select sum(spent) from pl2), 'held', (select coalesce(sum(held), 0) from pl2),
    'planned_tied', (select coalesce(sum(planned), 0) from l where spent is not null and not other_plan), 'planned_untied', (select coalesce(sum(planned), 0) from l where spent is null or other_plan),
    'as_of', (select min(heard) from l),
    'lines', (select coalesce(jsonb_agg(jsonb_build_object('id', id, 'strategy', strategy, 'state', state, 'spent', case when state = 'tied' then spent end, 'held', case when state = 'tied' then nullif(held, 0) end, 'say', case state
        when 'tied' then format('%s spent on %s in FY %s', to_char(spent, 'FM$999,999,999,990'), case kind when 'account' then 'account ' || name else name end, fy)
        when 'together' then format('Counted with this strategy''s other amount on %s', name)
        when 'shared' then format('Can''t be tied: %s names %s too. %s was spent on it in all in FY %s.', case when elsewhere = 1 then 'another planned amount' else elsewhere || ' other planned amounts' end, case when other_plan then case kind when 'account' then 'account ' else '' end || name || ', in another plan' else case kind when 'account' then 'account ' else '' end || name end, to_char(spent, 'FM$999,999,999,990'), fy)
        when 'not known' then format('Can''t be tied: Business and Finance has no %s named %s', kind, name)
        when 'not heard' then 'Can''t be tied: Business and Finance has not sent its figures'
        else 'Can''t be tied: no account or award is named' end)), '[]') from l),
    'strategies', (select coalesce(jsonb_object_agg(strategy, jsonb_build_object('planned', p, 'spent', sp, 'held', nullif(h, 0), 'untied', u)), '{}') from (select l.strategy, sum(l.planned) as p, (select sum(spent) from st2 where st2.strategy = l.strategy) as sp, (select sum(held) from st2 where st2.strategy = l.strategy) as h, coalesce(sum(l.planned) filter (where state not in ('tied', 'together')), 0) as u from l group by l.strategy) z)) $$;

create function pf_plan_money(p_plan uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare p pf_plans; items jsonb; out jsonb;
begin
  select * into p from pf_plans where id = p_plan and org_id = current_org();
  if p.id is null or not _pf_can_see(p_plan) then return jsonb_build_object('allowed', false, 'reason', 'This plan is not one you can open, or it does not exist.'); end if;
  if not (p.owner = current_person_id() or _pf_leads(p.unit) or _pf_can('planning.view') or finance_staff() or reads_all()) then return jsonb_build_object('allowed', false, 'reason', 'What was spent is for whoever leads the plan, Planning and Accountability, and finance.'); end if;
  select jsonb_agg(distinct jsonb_build_object('kind', kind, 'ref', ref, 'fiscal_year', fy)) into items from _pf_named(p_plan) where mine and kind is not null and (heard is null or heard < now() - interval '1 hour');
  if items is not null then perform _publish('planning.plan_spending.asked', jsonb_build_object('plan', p_plan, 'items', items), null); end if;
  out := _pf_money(p_plan);
  return jsonb_build_object('allowed', true, 'finance', exists (select 1 from org_stacks where stack_id = 'finance')) || out;
end $$;

-- ---------------------------------------------------------------- files on a review
create table pf_review_files (
  id uuid primary key default gen_random_uuid(), review uuid not null references pf_reviews(id), document uuid not null references documents(id), title text not null check (length(trim(title)) between 1 and 200), added_by uuid references people(id), added_at timestamptz not null default now(), unique (review, document));
comment on table pf_review_files is 'The files a plan review rests on (0842). Each is a Core document, stored once.';
select _org_table('pf_review_files');
select _legal_hold_guard_on('pf_review_files');
create function _pf_review_files(p_review uuid) returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('id', f.id, 'document', f.document, 'title', f.title, 'path', d.storage_path, 'added_by', _pf_person(f.added_by), 'dated_on', f.added_at::date) order by f.added_at), '[]') from pf_review_files f join documents d on d.id = f.document where f.review = p_review $$;
-- The same people who write the review, and only while it is open
create function _pf_review_open(p_objective uuid, p_window uuid, out a jsonb, out r pf_reviews) language plpgsql security definer set search_path = public as $$
declare form jsonb := planning_review_form(p_objective, p_window);
begin
  a := authorize('planning.plan.contribute');
  if not (a ->> 'allowed')::boolean then return; end if;
  if not coalesce((form ->> 'allowed')::boolean, false) then a := refuse('planning.plan.contribute', 'The objective''s responsible person, whoever leads the plan, or Planning and Accountability adds files to its review.'); return; end if;
  if not (form ->> 'may_write')::boolean then a := refuse('planning.plan.contribute', case when form ->> 'status' = 'Filed' then 'This review was filed, so its files stay as they are.' else 'This review is not open yet.' end); return; end if;
  select * into r from pf_reviews where objective = p_objective and review_window = p_window for update;
  if r.id is null then insert into pf_reviews (objective, review_window, reviewer) values (p_objective, p_window, current_person_id()) returning * into r; end if;
end $$;
create function pf_add_review_file(p_objective uuid, p_window uuid, p_document uuid, p_title text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare e record; d documents; id_ uuid;
begin
  select * into e from _pf_review_open(p_objective, p_window);
  if not (e.a ->> 'allowed')::boolean then return e.a; end if;
  select * into d from documents where id = p_document and org_id = current_org();
  if d.id is null then return refuse('planning.plan.contribute', 'That file is not on record. Upload it first.'); end if;
  if (select count(*) from pf_review_files where review = (e.r).id) >= 10 then return refuse('planning.plan.contribute', 'Ten files are on this review already. Take one off, or put them together in one file.'); end if;
  insert into pf_review_files (review, document, title, added_by) values ((e.r).id, p_document, left(coalesce(nullif(trim(p_title), ''), d.title), 200), current_person_id()) on conflict (review, document) do nothing returning id into id_;
  if id_ is null then return refuse('planning.plan.contribute', 'That file is on this review already.'); end if;
  return e.a || jsonb_build_object('id', id_, 'files', _pf_review_files((e.r).id));
end $$;
create function pf_add_review_upload(p_objective uuid, p_window uuid, p_doc jsonb, p_title text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare form jsonb := planning_review_form(p_objective, p_window); d jsonb;
begin
  if not coalesce((form ->> 'allowed')::boolean, false) or not (form ->> 'may_write')::boolean then return jsonb_build_object('allowed', false, 'reason', coalesce(form ->> 'reason', 'This review was filed, so its files stay as they are.')); end if;
  if p_doc is null then return jsonb_build_object('allowed', false, 'reason', 'Choose a file to send.'); end if;
  d := _uploaded_doc(p_doc, coalesce(nullif(trim(p_title), ''), form ->> 'window_name'), 'plan_review_evidence', jsonb_build_array(jsonb_build_object('kind', 'plan_objective', 'id', p_objective)));
  if d is null or not coalesce((d ->> 'allowed')::boolean, false) then return coalesce(d, jsonb_build_object('allowed', false, 'reason', 'The file did not finish uploading. Try again.')); end if;
  return pf_add_review_file(p_objective, p_window, (d ->> 'id')::uuid, p_title);
end $$;
create function pf_remove_review_file(p_id uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare f pf_review_files; r pf_reviews; e record;
begin
  select * into f from pf_review_files where id = p_id and org_id = current_org();
  if f.id is null then return refuse('planning.plan.contribute', 'That file is not on the review any more.'); end if;
  select * into r from pf_reviews where id = f.review;
  select * into e from _pf_review_open(r.objective, r.review_window);
  if not (e.a ->> 'allowed')::boolean then return e.a; end if;
  begin delete from pf_review_files where id = p_id; exception when others then if sqlerrm ~ 'legal_hold' or sqlerrm ~* 'legal hold' then return refuse('planning.plan.contribute', 'A legal hold covers this file, so it stays on the review.'); end if; raise; end;
  perform write_audit('planning.plan.contribute', 'Allowed', format('Review file taken off: %s', f.title));
  return e.a || jsonb_build_object('files', _pf_review_files(f.review));
end $$;

do $$ begin
  perform pg_temp.swap('planning_review_form(uuid,uuid)', $x$'status', coalesce(r.status, 'Not started'),$x$, $x$'status', coalesce(r.status, 'Not started'), 'files', _pf_review_files(r.id),$x$);
  perform pg_temp.swap('pf_reviews_overview()', $x$'implementation', r.implementation, 'evidence', r.evidence,$x$, $x$'implementation', r.implementation, 'files', _pf_review_files(r.id), 'evidence', r.evidence,$x$);
  perform pg_temp.swap('pf_plan_more(uuid)', $x$jsonb_build_object('objective', r.objective, 'window_name', w.name,$x$, $x$jsonb_build_object('objective', r.objective, 'files', _pf_review_files(r.id), 'window_name', w.name,$x$);
  -- The phone's plan: spent beside planned, in the same words as the website
  perform pg_temp.swap('_pp_pf_plan(jsonb)', $x$  need_fields jsonb; versions jsonb;$x$, $x$  need_fields jsonb; versions jsonb; mon jsonb;$x$);
  perform pg_temp.swap('_pp_pf_plan(jsonb)', $x$  secs := secs || jsonb_build_array(_pp_s('Where this plan stands', rows));$x$, $x$  secs := secs || jsonb_build_array(_pp_s('Where this plan stands', rows));
  mon := pf_plan_money(id_);
  if (mon ->> 'allowed')::boolean and (mon ->> 'planned')::numeric > 0 then
    secs := secs || jsonb_build_array(_pp_s('Planned and spent', jsonb_build_array(
      _pp_r('money:spent', case when mon ->> 'spent' is null then 'Spending can''t be tied to this plan yet' else format('%s spent', _pp_m(mon -> 'spent')) end, case when mon ->> 'spent' is null then 'Name the account or the award on a planned amount. Each amount below says what is missing.' else format('Beside %s planned where the account or award is this plan''s alone.', _pp_m(mon -> 'planned_tied')) end, _pp_m(mon -> 'planned') || ' planned')
      || jsonb_build_object('facts', _pp_facts('Planned in all', _pp_m(mon -> 'planned'), 'Spent', _pp_m(mon -> 'spent'), 'On order', case when (mon ->> 'held')::numeric <> 0 then _pp_m(mon -> 'held') end, 'Planned and can''t be tied', case when (mon ->> 'planned_untied')::numeric <> 0 then _pp_m(mon -> 'planned_untied') end, 'From', case when mon ->> 'as_of' is not null then 'Business and Finance' end)))));
  end if;$x$);
  perform pg_temp.swap('_pp_pf_plan(jsonb)', $x$'Planned in all', _pp_m(s -> 'planned'),$x$, $x$'Planned in all', _pp_m(s -> 'planned'), 'Spent', _pp_m(mon #> array['strategies', s ->> 'id', 'spent']), 'Planned and can''t be tied', case when (mon #>> array['strategies', s ->> 'id', 'untied'])::numeric <> 0 then _pp_m(mon #> array['strategies', s ->> 'id', 'untied']) end,$x$);
  perform pg_temp.swap('_pp_pf_plan(jsonb)', $x$'Grant ' || (f ->> 'grant_ref'), f ->> 'note'), _pp_m(f -> 'planned')))$x$, $x$'Grant ' || (f ->> 'grant_ref'), f ->> 'note', (select y ->> 'say' from jsonb_array_elements(coalesce(mon -> 'lines', '[]')) y where y ->> 'id' = f ->> 'id')), _pp_m(f -> 'planned')))$x$);
  perform pg_temp.swap('_pp_pf_plan(jsonb)', $x$'Evidence: ' || (r ->> 'evidence'),$x$, $x$'Evidence: ' || (r ->> 'evidence'), 'Files: ' || (select string_agg(y ->> 'title', '; ') from jsonb_array_elements(coalesce(r -> 'files', '[]')) y),$x$);
end $$;

revoke all on function finance_on_plan_spending_asked(bigint), planning_on_plan_spending(bigint), _pf_named(uuid), _pf_money(uuid), pf_plan_money(uuid), _pf_review_files(uuid), _pf_review_open(uuid, uuid), pf_add_review_file(uuid, uuid, uuid, text), pf_add_review_upload(uuid, uuid, jsonb, text), pf_remove_review_file(uuid) from public, anon, authenticated;
grant execute on function pf_plan_money(uuid), pf_add_review_file(uuid, uuid, uuid, text), pf_add_review_upload(uuid, uuid, jsonb, text), pf_remove_review_file(uuid) to authenticated;
select _hand_functions_to_app();
