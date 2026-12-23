-- 0365: a plan on paper, in public and from last year's sheet; reminders and one download for federal programs
-- (docs/work-orders/2026-12-23-grants-and-plans.md).
--
-- What was missing, checked on a copy of the demo before this file: an approved plan could not be printed or handed to the
-- board; no page a family can open showed one; a plan written in another program could only be typed in again; a federal
-- requirement came due without a word to the person who owns it; and an audit package was an index with none of its files.
--
-- What the law says, as docs/knowledge-base/planning-funding/ records it, read on the official page on 2026-12-11 (the
-- statutes site could not be reached to read it again for this file):
--   * Educ. Code 11.252(b), as recorded: the district plan is not filed with the agency and is available to it on request.
--   * No rule that a plan must be posted was found in 11.251 to 11.253. So posting is a person's choice, plan by plan, and
--     no screen says the law asks for it. Whether another section asks for it: UNVERIFIED, LEGAL REVIEW REQUIRED.
--   * 11.252(a) and 11.253(d) say what a plan provides for. The paper lists what a person pointed at each item. It never
--     says the plan meets the law.
--
-- How a plan reaches the public. Only an approved, sealed plan can be put on the district's page, by Planning and
-- Accountability, after someone says they read it for students. What is public is a copy made at that moment, so nothing
-- typed later can appear on it. Action steps are left out: they are not sealed and go on changing. A responsible person is
-- shown by job title. A plan with a student's or parent's name in it, an email address or an id number is refused. When a
-- new version is approved the old one comes off the page, and the new one goes on only when a person puts it there.

create function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception 'plans: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

-- ================================================================== the plan as a paper
-- One list of blocks, drawn the same way by the print page, the phone and the public page: {"k": kind, "x": words}.
-- Kinds: h1 to h4, p, note, facts (pairs), list.
create function _paper_facts(variadic p text[]) returns jsonb language sql immutable set search_path = public as $$
  select case when jsonb_array_length(f) = 0 then '[]'::jsonb else jsonb_build_array(jsonb_build_object('k', 'facts', 'x', f)) end from (select _pp_facts(variadic p) f) y
$$;
create function _paper(p_kind text, p_words text) returns jsonb language sql immutable set search_path = public as $$
  select case when nullif(trim(p_words), '') is null then '[]'::jsonb else jsonb_build_array(jsonb_build_object('k', p_kind, 'x', trim(p_words))) end
$$;

create function _pf_paper(p_plan uuid, p_public boolean) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare pl pf_plans; b jsonb := '[]'; g record; o record; s record; r record; gi int := 0; oi int; si int; tot numeric;
begin
  select * into pl from pf_plans where id = p_plan;
  b := _paper('h1', pl.title)
    || _paper('p', concat_ws('. ', _district_display(), case pl.kind when 'District' then 'District improvement plan' else pl.kind || ' improvement plan, ' || _pf_unit_name(pl.unit) end, 'School year ' || pl.school_year, 'Version ' || pl.version) || '.')
    || case when pl.sample then _paper('note', 'Sample data. The plan, its numbers and its names are made up.') else '[]' end
    || case when pl.status = 'Superseded' then _paper('note', 'A newer version of this plan has replaced this one.') else '[]' end
    || _paper_facts('Approved', to_char(pl.approved_at at time zone _tz(), 'FMMonth FMDD, YYYY'), 'Approved by', case when not p_public then _pf_person(pl.approved_by) end,
                    'Board action', concat_ws(', ', pl.board_action, to_char(pl.board_action_on, 'FMMonth FMDD, YYYY')),
                    'Fingerprint', case when not p_public then pl.content_sha256 end);
  if exists (select 1 from pf_needs where plan = p_plan) then
    b := b || _paper('h2', 'What the plan is built on');
    for r in select * from pf_needs where plan = p_plan order by priority desc, category, created_at loop
      b := b || _paper('h3', r.category || case when r.priority then ' (a priority)' else '' end) || _paper('p', r.statement) || _paper_facts('Where the finding comes from', r.data_source, 'Why, as the committee sees it', r.root_cause);
    end loop;
  end if;
  for g in select x.*, (select name from pf_priorities where id = x.priority) as pri, (select title from pf_goals where id = x.supports) as sup from pf_goals x where x.plan = p_plan order by x.seq, x.created_at, x.id loop
    gi := gi + 1; oi := 0;
    b := b || _paper('h2', format('Goal %s. %s', gi, g.title)) || _paper('p', g.description) || _paper_facts('Serves the priority', g.pri, 'Supports the district goal', g.sup);
    for o in select x.*, p.full_name, coalesce(nullif(trim(p.title), ''), case when p.id is not null then 'Staff member' end) as job from pf_objectives x left join people p on p.id = x.owner where x.goal = g.id order by x.seq, x.created_at, x.id loop
      oi := oi + 1; si := 0;
      b := b || _paper('h3', format('Objective %s.%s', gi, oi)) || _paper('p', o.statement)
        || _paper_facts('Measure', o.measure, 'Who it is for', o.population, 'Baseline', _pp_val(to_jsonb(o.baseline), o.unit), 'Target', _pp_val(to_jsonb(o.target), o.unit),
             'Dates', concat_ws(' to ', to_char(o.starts_on, 'FMMonth FMDD, YYYY'), to_char(o.due_on, 'FMMonth FMDD, YYYY')), 'Responsible', case when p_public then o.job else concat_ws(', ', o.full_name, o.job) end);
      for s in select x.*, p.full_name, coalesce(nullif(trim(p.title), ''), case when p.id is not null then 'Staff member' end) as job from pf_strategies x left join people p on p.id = x.owner where x.objective = o.id order by x.seq, x.created_at, x.id loop
        si := si + 1;
        select sum(planned) into tot from pf_funding where strategy = s.id and not withdrawn;
        b := b || _paper('h4', format('Strategy %s.%s.%s', gi, oi, si)) || _paper('p', s.description)
          || _paper_facts('Responsible', case when p_public then s.job else concat_ws(', ', s.full_name, s.job) end, 'Department', s.department,
               'Dates', concat_ws(' to ', to_char(s.starts_on, 'FMMonth FMDD, YYYY'), to_char(s.ends_on, 'FMMonth FMDD, YYYY')), 'How it is monitored', s.monitoring, 'How we will know it is working', s.formative,
               'Planned money', (select string_agg(format('%s, %s, fiscal year %s', f.source, money_text(f.planned), f.fiscal_year), '; ' order by f.created_at, f.id) from pf_funding f where f.strategy = s.id and not f.withdrawn));
        if not p_public and exists (select 1 from pf_actions where strategy = s.id) then
          b := b || _paper('p', 'Action steps on the day this was printed:') || jsonb_build_array(jsonb_build_object('k', 'list', 'x', (select jsonb_agg(concat_ws(', ', a.title, _pf_person(a.owner),
                 case when a.status = 'Open' then coalesce('due ' || to_char(a.due_on, 'FMMonth FMDD, YYYY'), 'no due date') else lower(a.status) end) order by a.due_on nulls last, a.created_at) from pf_actions a where a.strategy = s.id)));
        end if;
      end loop;
    end loop;
  end loop;
  if exists (select 1 from pf_funding f where not f.withdrawn and _pf_plan_of('strategy', f.strategy) = p_plan) then
    b := b || _paper('h2', 'Planned money, by source') || _paper('p', 'These are plans, not spending. What was spent is in the district''s books.')
      || jsonb_build_array(jsonb_build_object('k', 'facts', 'x', (select jsonb_agg(jsonb_build_array(source, money_text(n)) order by source) from (select f.source, sum(f.planned) n from pf_funding f where not f.withdrawn and _pf_plan_of('strategy', f.strategy) = p_plan group by 1) z)));
  end if;
  if not p_public and pl.kind in ('District', 'Campus') then
    b := b || _paper('h2', 'What the law asks, and what in this plan was pointed at it') || _paper('note', 'This lists what a person pointed at each item. It does not decide whether the plan meets the law.');
    for r in with gl as (select id, row_number() over (order by seq, created_at, id) n from pf_goals where plan = p_plan),
                  ob as (select x.id, x.addresses, gl.n * 1000 + row_number() over (partition by x.goal order by x.seq, x.created_at, x.id) as pos, gl.n || '.' || row_number() over (partition by x.goal order by x.seq, x.created_at, x.id) as num from pf_objectives x join gl on gl.id = x.goal)
             select q.label, q.cite, (select string_agg(z.w, ', ' order by z.pos) from (
                select 0 as pos, 'the needs assessment' as w where exists (select 1 from pf_needs n where n.plan = p_plan and q.code = any (n.addresses))
                union all select ob.pos, 'objective ' || ob.num from ob where q.code = any (ob.addresses) or exists (select 1 from pf_strategies s2 where s2.objective = ob.id and q.code = any (s2.addresses))) z) as at
               from pf_requirements q where q.applies_to = pl.kind order by q.sort loop
      b := b || _paper_facts(format('%s (Educ. Code %s)', r.label, r.cite), coalesce('Pointed at from ' || r.at, 'Nothing in the plan was pointed at it'));
    end loop;
  end if;
  return b;
end $$;

create function pf_plan_paper(p_id uuid) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare pl pf_plans;
begin
  select * into pl from pf_plans where id = p_id and _pf_can_see(p_id);
  if pl.id is null then return jsonb_build_object('allowed', false, 'reason', 'This plan is not one you can open, or it does not exist.'); end if;
  if pl.status not in ('Approved', 'Superseded') then return jsonb_build_object('allowed', false, 'reason', 'A plan prints once it is approved and sealed. This one is ' || lower(pl.status) || '.'); end if;
  return jsonb_build_object('allowed', true, 'title', pl.title || ', version ' || pl.version, 'made_at', now(), 'blocks', _pf_paper(p_id, false),
    'foot', format('Printed %s by %s.', to_char(now() at time zone _tz(), 'FMMonth FMDD, YYYY'), _pf_person(current_person_id())));
end $$;

-- ================================================================== the public page
-- Student Records answers whether some words hold the name of a student or of a parent on file. It is asked only for someone
-- who may already write or publish the plan, and the answer says the name back without saying who it is.
create function _family_names_in(p_text text) returns text[]
language sql stable security definer set search_path = public as $$
  with w as (select m[1] as x, o from regexp_matches(coalesce(p_text, ''), '([[:alpha:]]+(?:[''’-][[:alpha:]]+)*)', 'g') with ordinality t(m, o)),
       c as (select distinct x || ' ' || lead(x) over (order by o) as n from w where true),
       c3 as (select distinct x || ' ' || lead(x) over (order by o) || ' ' || lead(x, 2) over (order by o) as n from w),
       said as (select n, lower(n) as l from (select n from c union select n from c3) z where n is not null and n ~ '^[[:upper:]]\S* (\S+ )?[[:upper:]]\S*$')
  select coalesce(array_agg(distinct s.n), '{}') from said s
   where (exists (select 1 from students t where s.l in (lower(t.first_name || ' ' || t.last_name), lower(t.last_name || ' ' || t.first_name)))
       or exists (select 1 from guardians g where s.l in (lower(g.full_name), _ai_first_last(g.full_name)))
       or exists (select 1 from registrations r where s.l in (lower(r.first_name || ' ' || r.last_name), lower(r.last_name || ' ' || r.first_name), lower(r.adult_name))))
     and not exists (select 1 from org_units u where lower(u.name) like '%' || s.l || '%')   -- a campus named for someone
$$;

-- What must not be on a public page, in plain words, or null
create function _pf_private_words(p_words text) returns text
language plpgsql stable security definer set search_path = public as $$
declare n text[]; m text;
begin
  n := _family_names_in(p_words);
  if cardinality(n) > 0 then return format('a person''s name to take out (%s)', array_to_string(n, ', ')); end if;
  m := (regexp_match(p_words, '[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}'))[1];
  if m is not null then return format('an email address (%s)', m); end if;
  m := (regexp_match(p_words, '(?<![$0-9,.])[0-9]{6,}(?![0-9])'))[1];
  if m is not null then return format('a long number that could be someone''s id (%s)', m); end if;
  return null;
end $$;

create table pf_publications (
  id uuid primary key default gen_random_uuid(), plan uuid not null references pf_plans(id),
  content jsonb not null, content_sha256 text not null,      -- the plan's own fingerprint when this copy was made
  published_by uuid references people(id), published_at timestamptz not null default now(),
  ended_by uuid references people(id), ended_at timestamptz, ended_why text
);
select _org_table('pf_publications');
select _legal_hold_guard_on('pf_publications');
create unique index pf_publications_open on pf_publications (plan) where ended_at is null;
create index pf_publications_plan on pf_publications (plan);

insert into authority_rules (action, role_min, note, org_id, department)
select 'planning.plan.publish', 'Manager', 'Planning and Accountability Manager and above put an approved plan on the district''s public page, and take it off', o.id,
       (select u.id from org_units u where u.org_id = o.id and u.id = 'improvement_planning')
  from organizations o where not exists (select 1 from authority_rules r where r.org_id = o.id and r.action = 'planning.plan.publish');

create function pf_publish_plan(p_id uuid, p_read boolean) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('planning.plan.publish', 'improvement_planning'); pl pf_plans; paper jsonb; bad text; id_ uuid;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into pl from pf_plans where id = p_id for update;
  if pl.id is null then return refuse('planning.plan.publish', 'No such plan.'); end if;
  if pl.status <> 'Approved' or pl.content_sha256 is null then return refuse('planning.plan.publish', case when pl.status = 'Superseded' then 'A newer version replaced this one. Put that one on the page.' else 'Only an approved, sealed plan goes on the public page. A draft never does.' end); end if;
  if exists (select 1 from pf_publications where plan = p_id and ended_at is null) then return refuse('planning.plan.publish', 'This plan is on the public page already.'); end if;
  if not coalesce(p_read, false) then return refuse('planning.plan.publish', 'Read the plan first, and say that no student can be told from it: no name, and no number about a group so small that people would know who it is.'); end if;
  paper := _pf_paper(p_id, true);
  bad := _pf_private_words((select string_agg(x #>> '{}', ' . ') from jsonb_path_query(paper, 'strict $.**{1 to last} ? (@.type() == "string")') x));
  if bad is not null then
    perform write_audit('planning.plan.publish', 'Denied', format('%s: private words found', pl.title));    -- the words themselves stay out of the log
    return jsonb_build_object('allowed', false, 'reason', format('This plan has %s in it, so it can''t go on a public page. Start a new version, take it out, and put that version on the page.', bad));
  end if;
  insert into pf_publications (plan, content, content_sha256, published_by) values (p_id, paper, pl.content_sha256, current_person_id()) returning id into id_;
  perform write_audit('planning.plan.publish', 'Allowed', format('%s, version %s, is on the public page', pl.title, pl.version));
  perform _publish('planning.plan.published', jsonb_build_object('plan', p_id, 'publication', id_, 'school_year', pl.school_year, 'version', pl.version), null);
  return a || jsonb_build_object('id', id_);
end $$;

create function pf_unpublish_plan(p_id uuid, p_why text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('planning.plan.publish', 'improvement_planning');
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if length(trim(coalesce(p_why, ''))) < 3 then return refuse('planning.plan.publish', 'Say why it is coming off the page.'); end if;
  update pf_publications set ended_at = now(), ended_by = current_person_id(), ended_why = trim(p_why) where plan = p_id and ended_at is null;
  if not found then return refuse('planning.plan.publish', 'This plan is not on the public page.'); end if;
  perform write_audit('planning.plan.publish', 'Allowed', format('%s is off the public page: %s', (select title from pf_plans where id = p_id), trim(p_why)));
  perform _publish('planning.plan.unpublished', jsonb_build_object('plan', p_id), null);
  return a || jsonb_build_object('id', p_id);
end $$;

create function _pf_replaced() returns trigger language plpgsql security definer set search_path = public as $$
begin
  update pf_publications set ended_at = now(), ended_by = current_person_id(), ended_why = 'A newer version was approved' where plan = new.id and ended_at is null;
  return null;
end $$;
create trigger pf_plans_replaced after update of status on pf_plans for each row when (old.status = 'Approved' and new.status <> 'Approved') execute function _pf_replaced();

-- No sign-in: the plans a person put on the page, from the copy made then. Nothing else about a plan is said here.
create function public_plans(p_district text, p_plan uuid default null) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare o record; one jsonb;
begin
  select * into o from _hire_orgs(p_district) limit 1;
  if o.id is null then return jsonb_build_object('found', false); end if;
  perform set_config('k12.org', o.id::text, true);
  if p_plan is not null then
    select jsonb_build_object('id', x.id, 'title', p.title, 'blocks', x.content, 'published_at', x.published_at, 'sha256', x.content_sha256) into one
      from pf_publications x join pf_plans p on p.id = x.plan where x.id = p_plan and x.ended_at is null and p.status = 'Approved';
  end if;
  return jsonb_build_object('found', true, 'district', _district_display(), 'plan', one,
    'plans', (select coalesce(jsonb_agg(jsonb_build_object('id', x.id, 'title', p.title, 'kind', p.kind, 'unit_name', _pf_unit_name(p.unit), 'school_year', p.school_year, 'approved_at', p.approved_at)
                order by p.school_year desc, p.kind = 'District' desc, _pf_unit_name(p.unit)), '[]')
                from pf_publications x join pf_plans p on p.id = x.plan where x.ended_at is null and p.status = 'Approved'));
end $$;

do $$ begin
  perform pg_temp.swap('_district_portals()', $x$      jsonb_build_object('key', 'trustee',$x$, $x$      jsonb_build_object('key', 'plans', 'name', 'Improvement plans',
        'open', exists (select 1 from pf_publications x join pf_plans p on p.id = x.plan where x.ended_at is null and p.status = 'Approved'),
        'blurb', 'The district''s and the campuses'' approved improvement plans.'),
      jsonb_build_object('key', 'trustee',$x$);
  perform pg_temp.swap('pf_plan_more(uuid)', $x$    'draft_version', (select$x$, $x$    'can_print', p.status in ('Approved', 'Superseded'),
    'can_publish', p.status = 'Approved' and _pf_can('planning.plan.publish'),
    'public', (select jsonb_build_object('at', x.published_at, 'by', _pf_person(x.published_by), 'url', _portal_base() || '/#/d/' || (select slug from organizations where id = current_org()) || '/plans/plan/' || x.id, 'path', x.id)
                 from pf_publications x where x.plan = p.id and x.ended_at is null),
    'was_public', p.status = 'Approved' and not exists (select 1 from pf_publications x where x.plan = p.id) and exists (select 1 from pf_publications x join pf_plans v on v.id = x.plan
                    where v.kind = p.kind and v.unit is not distinct from p.unit and v.school_year = p.school_year and x.ended_why = 'A newer version was approved'),
    'draft_version', (select$x$);
end $$;

-- ================================================================== last year's plan, from a sheet
-- One row for each action step, or for a strategy or objective with no step. The words that repeat find what they made
-- before, so the sheet can be loaded twice. It only ever writes to a draft, and nobody is told until the plan is worked on.
create function _pf_import_line(r jsonb) returns text
language plpgsql security definer set search_path = public as $$
declare plan_for text := trim(_cell(r, 'plan_for')); yr text := _cell(r, 'school_year'); u org_units; kind_ text; pl pf_plans; gid uuid; oid_ uuid; sid uuid; aid uuid; made text[] := '{}'; blank text[] := '{}'; bad text; res jsonb;
        who uuid; f record;
begin
  if lower(plan_for) = 'district' then kind_ := 'District';
  else
    select x.* into u from org_units x left join records l on l.kind = 'location' and l.key = plan_for
     where x.kind in ('campus', 'department') and (x.id = plan_for or lower(x.name) = lower(plan_for) or x.id = 'campus_' || lower(plan_for) or (l.id is not null and lower(l.name) = lower(x.name))) order by (x.id = plan_for) desc limit 1;
    if u.id is null then raise exception 'plan_for is District, or a campus or department by its name or id. There is no %.', plan_for; end if;
    kind_ := initcap(u.kind);
  end if;
  select * into pl from pf_plans where kind = kind_ and unit is not distinct from u.id and school_year = yr order by version desc limit 1;
  if pl.id is null then
    res := _ok(pf_create_plan(kind_, u.id, yr, _cell(r, 'title')));
    select * into pl from pf_plans where id = (res ->> 'id')::uuid; made := made || 'the draft plan'::text;
  elsif pl.status = 'Approved' then raise exception 'The % plan for % is approved and sealed. Open it, start a new version, then load the sheet into that.', yr, _pf_unit_name(u.id);
  end if;
  if _pf_edit_refusal(pl.id) is not null then raise exception '%', _pf_edit_refusal(pl.id); end if;
  bad := _pf_private_words((select string_agg(value, ' . ') from jsonb_each_text(r) where key !~ 'email'));   -- asked only once the person may write in this plan
  if bad is not null then raise exception 'The row has % in it. A plan names no student or family member. Take it out and load the row again.', bad; end if;

  select id into gid from pf_goals where plan = pl.id and lower(trim(title)) = lower(trim(_cell(r, 'goal'))) order by seq limit 1;
  if gid is null then gid := (_ok(pf_save_goal(pl.id, null, jsonb_build_object('title', _cell(r, 'goal'), 'description', _cell(r, 'goal_description')))) ->> 'id')::uuid; made := made || 'the goal'::text; end if;

  if _cell(r, 'objective') is not null then
    select id into oid_ from pf_objectives where goal = gid and lower(trim(statement)) = lower(trim(_cell(r, 'objective'))) order by seq limit 1;
    if oid_ is null then
      oid_ := (_ok(pf_save_objective(gid, null, jsonb_build_object('statement', _cell(r, 'objective'), 'measure', _cell(r, 'measure'), 'population', _cell(r, 'population'), 'unit', _cell(r, 'unit'),
        'baseline', replace(replace(_cell(r, 'baseline'), '%', ''), ',', ''), 'target', replace(replace(_cell(r, 'target'), '%', ''), ',', ''), 'starts_on', _cell(r, 'objective_starts'), 'due_on', _cell(r, 'objective_due')))) ->> 'id')::uuid;
      made := made || 'the objective'::text;
    end if;
  end if;
  if _cell(r, 'strategy') is not null then
    if oid_ is null then raise exception 'A strategy belongs to an objective. Fill in objective on the same row.'; end if;
    select id into sid from pf_strategies where objective = oid_ and lower(trim(description)) = lower(trim(_cell(r, 'strategy'))) order by seq limit 1;
    if sid is null then
      sid := (_ok(pf_save_strategy(oid_, null, jsonb_build_object('description', _cell(r, 'strategy'), 'department', _cell(r, 'strategy_department'), 'starts_on', _cell(r, 'strategy_starts'), 'ends_on', _cell(r, 'strategy_ends'),
        'monitoring', _cell(r, 'monitoring'), 'formative', _cell(r, 'formative')))) ->> 'id')::uuid;
      made := made || 'the strategy'::text;
    end if;
  end if;
  if _cell(r, 'action_step') is not null then
    if sid is null then raise exception 'An action step belongs to a strategy. Fill in strategy on the same row.'; end if;
    select id into aid from pf_actions where strategy = sid and lower(trim(title)) = lower(trim(_cell(r, 'action_step'))) limit 1;
    if aid is null then aid := (_ok(pf_save_action(sid, null, _cell(r, 'action_step'), null, _cell(r, 'action_due')::date)) ->> 'id')::uuid; made := made || 'the action step'::text; end if;
  end if;

  -- Who is responsible, set quietly: the plan is last year's, and nobody has been asked yet
  for f in select * from (values ('objective_owner_email', 'pf_objectives', oid_), ('strategy_owner_email', 'pf_strategies', sid), ('action_owner_email', 'pf_actions', aid)) v(col, tbl, row_id) where row_id is not null and _cell(r, col) is not null loop
    select id into who from people where lower(email) = lower(_cell(r, f.col)) and active and level between 1 and 5;
    if who is null then blank := blank || _cell(r, f.col); else execute format('update %I set owner = $1 where id = $2 and owner is null', f.tbl) using who, f.row_id; end if;
  end loop;
  return case when cardinality(made) = 0 then 'Already in the draft' else 'Added ' || array_to_string(made, ', ') end
    || case when cardinality(blank) > 0 then format('. No current staff member has %s, so who is responsible is blank', array_to_string(blank, ' or ')) else '' end;
end $$;
do $$ begin
  perform pg_temp.swap('_import_row(text,jsonb)', $x$    when 'planning_review_windows' then$x$, $x$    when 'planning_plans' then
      return _pf_import_line(r);
    when 'planning_review_windows' then$x$);
end $$;
insert into import_kinds (kind, title, description, who, columns, sort) values
  ('planning_plans', 'Improvement plans', 'Last year''s improvement plan, or one written in another program: goals, objectives, strategies and action steps. One row for each action step; repeat the goal, objective and strategy on each row that belongs to them. It goes into a draft that a person then checks, finishes and submits. An approved plan is never changed. Name no student. Loading the sheet again adds only what is new.', 'Planning and Accountability, or whoever leads the campus or department the plan is for', '[{"name": "plan_for", "required": true, "type": "text", "help": "District, or a campus or department by its name or id.", "example": "Riverbend Elementary"}, {"name": "school_year", "required": true, "type": "text", "help": "The year the draft is for, written like 2026-27.", "example": "2027-28"}, {"name": "title", "required": false, "type": "text", "help": "The plan''s title. Left blank, it is named for the campus and the year.", "example": ""}, {"name": "goal", "required": true, "type": "text", "help": "", "example": "Every student reads on grade level"}, {"name": "goal_description", "required": false, "type": "text", "help": "", "example": ""}, {"name": "objective", "required": false, "type": "text", "help": "In a sentence.", "example": "Raise the share of grade 3 students reading on grade level from 58 to 66 percent."}, {"name": "measure", "required": false, "type": "text", "help": "How it is measured.", "example": "Spring reading assessment, grade 3"}, {"name": "population", "required": false, "type": "text", "help": "Who it is for, as a group. Never a student''s name.", "example": "All grade 3 students"}, {"name": "unit", "required": false, "type": "text", "help": "%, days, students and so on.", "example": "%"}, {"name": "baseline", "required": false, "type": "number", "help": "Where it starts. Check it against this year''s data before the plan is submitted.", "example": "58"}, {"name": "target", "required": false, "type": "number", "help": "", "example": "66"}, {"name": "objective_starts", "required": false, "type": "date", "help": "", "example": "2027-08-16"}, {"name": "objective_due", "required": false, "type": "date", "help": "", "example": "2028-05-26"}, {"name": "objective_owner_email", "required": false, "type": "email", "help": "Who is responsible. Left blank on the plan if nobody current has it.", "example": "dana.reyes@district.example"}, {"name": "strategy", "required": false, "type": "text", "help": "In a sentence.", "example": "Daily small-group reading for students below grade level."}, {"name": "strategy_department", "required": false, "type": "text", "help": "", "example": ""}, {"name": "strategy_starts", "required": false, "type": "date", "help": "", "example": ""}, {"name": "strategy_ends", "required": false, "type": "date", "help": "", "example": ""}, {"name": "strategy_owner_email", "required": false, "type": "email", "help": "", "example": ""}, {"name": "monitoring", "required": false, "type": "text", "help": "How and when the work is checked.", "example": "Monthly walk-through"}, {"name": "formative", "required": false, "type": "text", "help": "How you will know during the year that it is working.", "example": "Winter reading check"}, {"name": "action_step", "required": false, "type": "text", "help": "", "example": "Set the small-group schedule"}, {"name": "action_due", "required": false, "type": "date", "help": "", "example": "2027-09-10"}, {"name": "action_owner_email", "required": false, "type": "email", "help": "", "example": ""}]'::jsonb, 64)
on conflict (kind) do update set title = excluded.title, description = excluded.description, who = excluded.who, columns = excluded.columns, sort = excluded.sort;
insert into app_stack_imports (stack, kind) values ('planning_funding', 'planning_plans') on conflict do nothing;

-- ================================================================== federal requirements: a word before they are due
insert into notification_topics (topic, module, label, required, default_channels, subject, body, link) values
  ('federal_programs.due', 'federal_programs', 'Documentation you answer for is due soon or late', false, '{inapp,email}', '{what}', '{list}{more} Open your list to file the documentation or see what each one asks.', '#/planning_funding/evidence')
on conflict (topic) do nothing;

insert into settings (org_id, key, value, basis, category, label, description, value_type, owner, min_value, max_value)
select o.id, x.k, x.v::jsonb, x.b, 'Planning and Funding', x.l, x.d, x.t, 'department:federal_programs', x.lo, x.hi from organizations o, (values
  ('federal_reminders_on', 'true', 'A district choice. No law asks for the reminder.', 'Remind people before a federal requirement is due', 'One message in the morning, on weekdays, to whoever answers for a requirement that is due soon or late.', 'boolean', null::numeric, null::numeric),
  ('federal_late_reminder_days', '7', 'A district choice. No law sets the number.', 'Days between reminders for a late requirement', 'After the first reminder that a requirement is late, how many days until the next. 0 sends only the first.', 'number', 0, 60)) x(k, v, b, l, d, t, lo, hi)
on conflict do nothing;

create table fp_reminders (
  id uuid primary key default gen_random_uuid(), requirement uuid not null references fp_requirements(id), person uuid not null references people(id),
  flag text not null check (flag in ('Due soon', 'Overdue')), due_on date not null, sent_on date not null
);
select _org_table('fp_reminders');
select _legal_hold_guard_on('fp_reminders');
create index fp_reminders_requirement on fp_reminders (requirement, sent_on);

-- Who hears about a requirement: the person it is assigned to, or else the campus's leader, or else whoever answers for the grant
create function _fp_answers(r fp_requirements) returns uuid
language sql stable security definer set search_path = public as $$
  select p.id from (values (1, r.responsible), (2, (select head_person from org_units where id = r.unit)), (3, (select director from fp_grants where id = r.grant_id))) v(n, id)
    join people p on p.id = v.id and p.active and _access_state(p.id) is distinct from 'ended' order by v.n limit 1
$$;

create function _fp_remind() returns int
language plpgsql security definer set search_path = public as $$
declare x record; n int := 0; today date := _pf_today(); again int := coalesce(setting_num('federal_late_reminder_days'), 7)::int;
begin
  if not coalesce((_setting('federal_reminders_on') #>> '{}')::boolean, true) then return 0; end if;
  for x in
    with due as (select r.id, r.name, r.unit, r.due_on, _fp_flag(r) as flag, _fp_answers(r) as who from fp_requirements r join fp_grants g on g.id = r.grant_id and g.status = 'Active' where r.due_on is not null and _fp_flag(r) in ('Due soon', 'Overdue')),
         send as (select d.* from due d where d.who is not null and not exists (select 1 from fp_reminders m where m.requirement = d.id and m.flag = d.flag and m.due_on = d.due_on and (d.flag = 'Due soon' or again = 0 or m.sent_on > today - again)))
    select who, jsonb_agg(jsonb_build_object('id', id, 'flag', flag, 'due_on', due_on) order by due_on, name) as items, count(*) as n, count(*) filter (where flag = 'Overdue') as late,
           (array_agg(format('%s%s, %s %s.', name, coalesce(' (' || _pf_unit_name(unit) || ')', ''), case when flag = 'Overdue' then 'was due' else 'due' end, to_char(due_on, 'FMMonth FMDD')) order by due_on, name))[1:8] as lines
      from send group by who loop
    insert into fp_reminders (requirement, person, flag, due_on, sent_on) select (i ->> 'id')::uuid, x.who, i ->> 'flag', (i ->> 'due_on')::date, today from jsonb_array_elements(x.items) i;
    perform notify(x.who, 'federal_programs.due', jsonb_build_object(
      'what', concat_ws(', ', case when x.late > 0 then _pp_plural(x.late, 'federal requirement is late', 'federal requirements are late') end, case when x.n > x.late then _pp_plural(x.n - x.late, case when x.late > 0 then 'due soon' else 'federal requirement is due soon' end, case when x.late > 0 then 'due soon' else 'federal requirements are due soon' end) end),
      'list', array_to_string(x.lines, ' '), 'more', case when x.n > 8 then format(' And %s more.', x.n - 8) else '' end));
    n := n + 1;
  end loop;
  return n;
end $$;
create function federal_reminder_sweep() returns int
language plpgsql security definer set search_path = public as $$
declare o record; n int := 0;
begin
  -- a visitor's copy of the demo sends nothing
  for o in select s.org_id from org_stacks s join organizations g on g.id = s.org_id where s.stack_id = 'federal_programs' and g.kind <> 'sandbox' loop
    perform set_config('k12.org', o.org_id::text, true);
    n := n + _fp_remind();
  end loop;
  return n;
end $$;
do $$ begin
  if exists (select 1 from pg_extension where extname = 'pg_cron') then
    perform cron.schedule('federal-reminders', '10 13 * * 1-5', 'select federal_reminder_sweep()');   -- 7:10 am Central (8:10 in summer), Monday to Friday
  end if;
end $$;

-- ================================================================== one download: the requirement list and its files
create function _zip_name(p text, p_max int default 70) returns text language sql immutable set search_path = public as $$
  select coalesce(nullif(trim(both ' .' from left(trim(regexp_replace(regexp_replace(coalesce(p, ''), '[^A-Za-z0-9 ,.()_-]+', ' ', 'g'), '\s+', ' ', 'g')), p_max)), ''), 'file')
$$;

create function fp_package(p_grant uuid, p_unit text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('federal.view', 'federal_programs'); g fp_grants; r record; e record; n int := 0; k int; dir text; b jsonb; files jsonb := '[]'; nm text; ext text; put text[]; w text; out_ int;
begin
  if not (a ->> 'allowed')::boolean then return a || jsonb_build_object('reason', 'The audit package is for Federal Programs staff.'); end if;
  select * into g from fp_grants where id = p_grant;
  if g.id is null then return refuse('federal.view', 'No such grant.'); end if;
  if p_unit is not null and not exists (select 1 from org_units where id = p_unit and kind = 'campus') then return refuse('federal.view', 'No such campus.'); end if;
  select count(*) into out_ from fp_requirements where grant_id = g.id and (p_unit is null or unit = p_unit or unit is null) and status not in ('Accepted', 'Archived', 'Not applicable');
  b := _paper('h1', g.name || ', ' || g.school_year || coalesce(', ' || _pf_unit_name(p_unit), ''))
    || case when g.sample then _paper('note', 'Sample data. The grant, its numbers and its files are made up.') else '[]' end
    || _paper_facts('District', _district_display(), 'Program', g.program, 'Awarding agency', g.agency, 'Award or application number', g.identifier, 'Period', concat_ws(' to ', to_char(g.period_start, 'FMMonth FMDD, YYYY'), to_char(g.period_end, 'FMMonth FMDD, YYYY')),
         'Award', money_text(g.award + coalesce((select sum(change) from fp_amendments m where m.grant_id = g.id), 0)), 'Responsible', _pf_person(g.director), 'Still open', out_::text,
         'Made', to_char(now() at time zone _tz(), 'FMMonth FMDD, YYYY') || ' by ' || coalesce(_pf_person(current_person_id()), ''))
    || _paper('note', 'This lists what is on file and who decided what. It is not a finding that the district met the law. Each file''s fingerprint (SHA-256) is beside its name, so a copy can be checked.');
  for r in select q.*, (select min(l.sort) from fp_library l where l.id = q.library) as srt from fp_requirements q
            where q.grant_id = g.id and (p_unit is null or q.unit = p_unit or q.unit is null) order by srt nulls last, q.topic, q.name, _pf_unit_name(q.unit) loop
    n := n + 1; k := 0; put := '{}';
    dir := lpad(n::text, 2, '0') || ' ' || _zip_name(r.name || coalesce(', ' || _pf_unit_name(r.unit), ''));
    b := b || _paper('h3', format('%s. %s%s', n, r.name, coalesce(', ' || _pf_unit_name(r.unit), '')))
      || _paper_facts('Area', r.topic, 'Citation, as the source prints it', r.citation, 'Status', r.status, 'Not applicable because', r.not_applicable_reason, 'Responsible', _pf_person(r.responsible), 'Due', to_char(r.due_on, 'FMMonth FMDD, YYYY'),
           'Submitted', case when r.submitted_by is not null then _pf_person(r.submitted_by) || ', ' || to_char(r.submitted_at at time zone _tz(), 'FMMonth FMDD, YYYY') end,
           'Reviewed', case when r.reviewed_by is not null then _pf_person(r.reviewed_by) || ', ' || to_char(r.reviewed_at at time zone _tz(), 'FMMonth FMDD, YYYY') end);
    for e in select v.title, v.dated_on, d.id, d.sha256, d.storage_path from fp_evidence v join documents d on d.id = v.document where v.requirement = r.id order by v.added_at, v.id loop
      k := k + 1;
      ext := lower(coalesce((regexp_match(e.storage_path, '\.([A-Za-z0-9]{1,5})$'))[1], (regexp_match(e.title, '\.([A-Za-z0-9]{1,5})$'))[1]));
      nm := lpad(k::text, 2, '0') || ' ' || _zip_name(regexp_replace(e.title, '\.[A-Za-z0-9]{1,5}$', '')) || coalesce('.' || ext, '');
      put := put || (nm || coalesce(', dated ' || to_char(e.dated_on, 'FMMonth FMDD, YYYY'), '') || case when e.storage_path is null then ' (no file is stored for it)' else '' end || '. SHA-256 ' || e.sha256);
      files := files || jsonb_build_array(jsonb_build_object('name', dir || '/' || nm, 'title', e.title, 'document', e.id, 'path', e.storage_path, 'sha256', e.sha256));
    end loop;
    b := b || case when k = 0 then _paper('p', 'No file.') else jsonb_build_array(jsonb_build_object('k', 'list', 'x', to_jsonb(put))) end;
  end loop;
  w := _zip_name(g.name || ' ' || g.school_year || coalesce(' ' || _pf_unit_name(p_unit), ''));
  perform write_audit('federal.package', 'Allowed', format('%s: %s requirements and %s files', w, n, jsonb_array_length(files)));
  return a || jsonb_build_object('title', 'Requirement list', 'name', w, 'blocks', b, 'files', files, 'requirements', n);
end $$;

-- ================================================================== the phone: the same steps
-- A step that makes a paper names the function that writes it. The phone draws the blocks into a PDF to print or share, and
-- puts any files the answer names beside it in one zip.
create function _pp_paper(p_id text, p_label text, p_call text, p_args jsonb) returns jsonb language sql immutable set search_path = public as $$
  select jsonb_build_object('id', p_id, 'label', p_label, 'paper', jsonb_build_object('call', p_call, 'args', p_args))
$$;
do $$ begin
  perform pg_temp.swap('_pp_pf_plan(jsonb)', $x$  if e or p ->> 'status' = 'Submitted' then
    if jsonb_array_length$x$, $x$  if jsonb_typeof(more -> 'public') = 'object' then
    rows := rows || jsonb_build_array(_pp_r('public', 'On the public page', format('Put there by %s on %s. Anyone can read it.', coalesce(more #>> '{public,by}', ''), coalesce(_pp_d(more #> '{public,at}'), '')), null, 'Public', 'ok')
                                      || jsonb_build_object('text', more #>> '{public,url}'));
  elsif coalesce((more ->> 'was_public')::boolean, false) then
    rows := rows || jsonb_build_array(_pp_r('public', 'Not on the public page', 'The version before this one was public, and came off when this one was approved. Put this one there if families should see it.', null, null, 'warn'));
  end if;
  if e or p ->> 'status' = 'Submitted' then
    if jsonb_array_length$x$);
  perform pg_temp.swap('_pp_pf_plan(jsonb)', $x$  if coalesce((more ->> 'can_revise')::boolean, false) then$x$, $x$  if coalesce((more ->> 'can_print')::boolean, false) then
    acts := acts || jsonb_build_array(_pp_paper('print', 'Print or save as a PDF', 'pf_plan_paper', jsonb_build_object('p_id', id_)));
  end if;
  if coalesce((more ->> 'can_publish')::boolean, false) then
    acts := acts || jsonb_build_array(case when jsonb_typeof(more -> 'public') = 'object' then
        _pp_a('unpublish', 'Take it off the public page', 'pf_unpublish_plan', jsonb_build_object('p_id', id_), jsonb_build_array(_pp_f('p_why', 'Why', 'text', true)), 'The plan itself does not change.', 'It is off the page.', null, 'destructive')
      else _pp_a('publish', 'Put it on the public page', 'pf_publish_plan', jsonb_build_object('p_id', id_),
        jsonb_build_array(_pp_f('p_read', 'I read it. No student can be told from it.', 'toggle', true, 'false', null, 'No name, and no number about a group so small that people would know who it is.')),
        'Families see it on the district''s page with no sign-in: needs, goals, objectives, strategies and planned money. Staff are shown by job title. Action steps and measurements stay inside. No law found asks for this; it is the district''s choice.', 'It is on the public page.') end);
  end if;
  if coalesce((more ->> 'can_revise')::boolean, false) then$x$);
  perform pg_temp.swap('_pp_fp_package(jsonb)', $x$    'note', 'This index lists what is on file and who decided what. It is not a finding of compliance. Each file opens from its requirement.',$x$,
    $x$    'actions', jsonb_build_array(_pp_paper('files', 'Share the list and its files', 'fp_package', jsonb_build_object('p_grant', a ->> 'grant', 'p_unit', nullif(a ->> 'unit', '')))),
    'note', 'This index lists what is on file and who decided what. It is not a finding of compliance. The download holds the list and every file on it.',$x$);
end $$;

revoke all on function _paper_facts(text[]), _paper(text, text), _pf_paper(uuid, boolean), _family_names_in(text), _pf_private_words(text), _pf_replaced(), _pf_import_line(jsonb), _fp_answers(fp_requirements), _fp_remind(),
  federal_reminder_sweep(), _zip_name(text, int), _pp_paper(text, text, text, jsonb) from public, anon, authenticated;
revoke all on function pf_plan_paper(uuid), pf_publish_plan(uuid, boolean), pf_unpublish_plan(uuid, text), fp_package(uuid, text) from public, anon;
grant execute on function pf_plan_paper(uuid), pf_publish_plan(uuid, boolean), pf_unpublish_plan(uuid, text), fp_package(uuid, text) to authenticated;
revoke all on function public_plans(text, uuid) from public;
grant execute on function public_plans(text, uuid) to anon, authenticated;

select _hand_functions_to_app();
