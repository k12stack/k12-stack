-- 0277: the district's own work procedures, with the safety reminders that go first, for Maintenance and IT staff.
-- Thomas asked (2026-12-20) for help that talks a technician through troubleshooting and standard operating
-- procedures with safety reminders: "Working on a roof? Make sure you walk slowly roofs can be slick. Also remember
-- to lock the roof hatch as you leave." This is the library behind that, and one answer, "How do I do this job
-- safely", that Siri, the ask bar and (later) CarPlay read out. The words are the district's own; no AI writes them,
-- so nothing leaves the server. Adding and changing procedures comes with the native Maintenance and Technology
-- screens (batch 3 of the rebuild plan), on the website and the phone together; until then a district loads them.
-- A Maintenance procedure is read by Maintenance staff, a Technology one by Technology staff, as app_staff decides.

create table work_procedures (
  id         uuid primary key default gen_random_uuid(),
  app        text not null check (app in ('work_orders', 'technology')),
  title      text not null check (length(title) between 3 and 80),
  keywords   text[] not null default '{}',          -- lower case; a question naming one of these is about this job
  safety     text[] not null default '{}',          -- said first, every time, one sentence each
  steps      text[] not null default '{}',          -- one sentence each, in order
  active     boolean not null default true,
  sample     boolean not null default false,        -- demo data
  updated_at timestamptz not null default now()
);
select _org_table('work_procedures');
create index on work_procedures (app) where active;

-- The procedures this person may read: their own department's, by the same rule as the work they are given.
create or replace function _procedures_mine() returns setof work_procedures
language sql stable security definer set search_path = public as $$
  select p.* from work_procedures p
   where p.active and _answer_staff()
     and ((p.app = 'work_orders' and app_staff('work_orders')) or (p.app = 'technology' and app_staff('technology')))
$$;
revoke all on function _procedures_mine() from public, anon, authenticated;

-- The procedure a few words are about: the most keywords named, then the shortest title. Null when none fits.
create or replace function _procedure_for(p_words text) returns uuid
language sql stable security definer set search_path = public as $$
  select p.id from _procedures_mine() p
   cross join lateral (select count(*) as hits from unnest(p.keywords || array[lower(p.title)]) k
                        where length(k) >= 3 and position(k in lower(coalesce(p_words, ''))) > 0) m
   where m.hits > 0
   order by m.hits desc, length(p.title), p.title
   limit 1
$$;
revoke all on function _procedure_for(text) from public, anon, authenticated;

-- ---------------------------------------------------------------- Answer: how do I do this job safely
create or replace function work_procedure_answer(p_args jsonb) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare op text := p_args ->> 'op'; f jsonb := coalesce(p_args -> 'facts', '{}');
  can boolean := _answer_staff() and (app_staff('work_orders') or app_staff('technology'));
  asked text := trim(coalesce(f ->> 'procedure', '')); pid uuid; p work_procedures; rows jsonb := '[]'; titles text[]; i int;
begin
  if op = 'describe' then
    return jsonb_build_object('title', 'How to do a job safely', 'app', 'work_orders', 'can', can, 'private', false,
      'say', jsonb_build_array('safety steps', 'safety reminders', 'how do i', 'how to', 'procedure', 'standard operating procedure', 'sop',
                               'troubleshoot', 'working on a roof', 'roof', 'steps for'),
      'facts', jsonb_build_array(
        jsonb_build_object('key', 'procedure', 'label', 'Job', 'ask', 'Which job?', 'kind', 'choice')));
  end if;
  if not can then return null; end if;
  if op = 'choices' then
    return case p_args ->> 'fact'
      when 'procedure' then (select coalesce(jsonb_agg(jsonb_build_object('value', x.id::text, 'label', x.title) order by x.title), '[]') from _procedures_mine() x)
      else '[]'::jsonb end;
  elsif op <> 'answer' then
    return null;
  end if;
  if asked ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then
    select x.id into pid from _procedures_mine() x where x.id = asked::uuid;
  end if;
  if pid is null and asked <> '' then pid := _procedure_for(asked); end if;
  if pid is null and asked = '' then
    return jsonb_build_object('facts', '{}'::jsonb, 'missing', jsonb_build_array('procedure'), 'private', false, 'say', '');
  end if;
  if pid is null then
    select array_agg(x.title order by x.title) into titles from (select title from _procedures_mine() order by title limit 5) x;
    return jsonb_build_object('facts', '{}'::jsonb, 'missing', '[]'::jsonb, 'private', false, 'count', 0, 'rows', '[]'::jsonb,
      'say', 'Your district has no procedure for that yet. Check with your supervisor before you start.'
             || case when titles is null then '' else ' I have: ' || _and_list(titles) || '.' end);
  end if;
  select * into p from work_procedures where id = pid;
  for i in 1 .. coalesce(array_length(p.safety, 1), 0) loop
    rows := rows || jsonb_build_object('label', 'Safety', 'value', p.safety[i], 'detail', '', 'tone', 'warn');
  end loop;
  for i in 1 .. coalesce(array_length(p.steps, 1), 0) loop
    rows := rows || jsonb_build_object('label', 'Step ' || i, 'value', p.steps[i], 'detail', '', 'tone', '');
  end loop;
  return jsonb_build_object('facts', jsonb_build_object('procedure', p.id::text), 'missing', '[]'::jsonb, 'private', false,
    'count', coalesce(array_length(p.steps, 1), 0),
    'rows', (select coalesce(jsonb_agg(r order by n), '[]') from jsonb_array_elements(rows) with ordinality e(r, n) where n <= 8),
    'link', case when p.app = 'technology' then '#/technology/tickets' else '#/work_orders/work-orders' end,
    'say', p.title || '. '
           || case when coalesce(array_length(p.safety, 1), 0) = 0 then ''
                   else 'Safety first: ' || array_to_string(p.safety, ' ') || ' ' end
           || case when coalesce(array_length(p.steps, 1), 0) = 0 then ''
                   else 'Then: ' || array_to_string(p.steps, ' ') end);
end $$;
revoke all on function work_procedure_answer(jsonb) from public, anon, authenticated;
select _register_provider('answer', 'facilities.procedure', 'facilities', 'work_procedure_answer(jsonb)', 'How to do a job safely');

select _hand_functions_to_app();
