-- 0827 Who a new tech ticket goes to, when the district says so ahead of time.
--
-- Until now a person gave out every ticket. That stays the way it works: there are no rules until a manager writes one. A rule
-- names a kind of problem, a campus, or both, and says who such a ticket goes to: one person, everyone with a role, or anyone
-- who works tickets. For more than one person it goes to whoever has the fewest open tickets, and between equals to the one
-- already working at that campus.
--   * The closest rule wins: kind and campus, then kind alone, then campus alone, then a rule for everything.
--   * A rule never picks somebody who has left or can't work tickets. If nobody is left to pick, the ticket waits for a person.
--   * A ticket somebody assigns by hand is left alone, and a rule never moves a ticket that is already open.
--   * The ticket says that a rule sent it. Whoever gets it is told the way they always are (0810).
create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> 1 then raise exception '0827: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

create table if not exists it_ticket_rules (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null default current_org() references organizations(id) on delete cascade,
  category text,                                                 -- blank: any kind
  location uuid references records(id) on delete cascade,        -- blank: any campus
  person uuid references people(id) on delete cascade,
  role text,                                                     -- blank with no person: anyone who works tickets
  made_by uuid references people(id) on delete set null,
  made_at timestamptz not null default now(),
  check (person is null or role is null),
  unique nulls not distinct (org_id, category, location)
);
select _org_table('it_ticket_rules');
revoke select on it_ticket_rules from authenticated;
alter table it_tickets add column if not exists sent_by_rule text;   -- the rule in words, as it was that day

create or replace function _ticket_rule_when(r it_ticket_rules) returns text
language sql stable security definer set search_path = public as $$
  select case when r.category is null and r.location is null then 'Every other ticket'
    else coalesce(r.category, 'Any problem') || coalesce(' at ' || (select replace(l.name, ' (demo)', '') from records l where l.id = r.location), ', any campus') end
$$;
create or replace function _ticket_rule_to(r it_ticket_rules) returns text
language sql stable security definer set search_path = public as $$
  select case when r.person is not null then (select full_name from people where id = r.person) when r.role is not null then 'Any ' || r.role else 'Anyone who works tickets' end
$$;

-- Who a rule picks today, or null when nobody it names can work tickets.
create or replace function _ticket_rule_pick(r it_ticket_rules, p_location uuid) returns uuid
language sql stable security definer set search_path = public as $$
  select p.id from people p
   where p.active and p.level between 1 and 5 and has_capability(p.id, 'technology.ticket.work') and (r.person is null or p.id = r.person)
     and exists (select 1 from role_assignments a where a.person_id = p.id and assignment_active(a) and a.department_id = any (app_departments('technology')) and (r.role is null or a.role = r.role))
   order by (select count(*) from it_tickets t where t.assigned_to = p.id and t.status not in ('Resolved', 'Closed')),
            (select count(*) from it_tickets t where t.assigned_to = p.id and t.status not in ('Resolved', 'Closed') and t.location = p_location) desc, p.full_name, p.id limit 1
$$;

-- Gives a new ticket to whoever the closest rule names. Nothing happens when no rule fits.
create or replace function _it_send_by_rule(p_id text) returns uuid
language plpgsql security definer set search_path = public as $$
declare t it_tickets; r it_ticket_rules; who uuid;
begin
  select * into t from it_tickets where id = p_id for update;
  if t.id is null or t.assigned_to is not null or t.status <> 'New' then return null; end if;
  for r in select * from it_ticket_rules x where x.org_id = t.org_id and (x.category is null or x.category = t.category) and (x.location is null or x.location = t.location)
           order by (x.category is not null and x.location is not null) desc, (x.category is not null) desc, (x.location is not null) desc loop
    who := _ticket_rule_pick(r, t.location);
    exit when who is not null;
  end loop;
  if who is null then return null; end if;
  update it_tickets set assigned_to = who, status = 'Assigned', sent_by_rule = _ticket_rule_when(r) where id = t.id;
  return who;
end $$;

create or replace function save_ticket_rule(p_to text, p_category text default null, p_location text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); r it_ticket_rules; loc uuid; cat text := nullif(trim(coalesce(p_category, '')), '');
begin
  if not coalesce(has_capability(me, 'technology.team.manage'), false) then return refuse('technology.ticket.rule', 'A manager in Technology writes the rules for who gets a ticket.', p_category); end if;
  if cat is not null and not exists (select 1 from jsonb_array_elements_text(it_setting('it_categories', '["Device", "Network", "Account and access", "Software", "Classroom AV", "Printing"]')) c where c = cat) then
    return jsonb_build_object('allowed', false, 'reason', 'Choose a kind of problem from the list.'); end if;
  if nullif(trim(coalesce(p_location, '')), '') is not null then
    select id into loc from records where kind = 'location' and org_id = current_org() and key = trim(p_location);
    if loc is null then return jsonb_build_object('allowed', false, 'reason', 'Choose a campus from the list.'); end if;
  end if;
  r.category := cat; r.location := loc;
  if p_to like 'person:%' then
    if not pg_input_is_valid(substr(p_to, 8), 'uuid') then return jsonb_build_object('allowed', false, 'reason', 'Choose who it goes to.'); end if;
    r.person := substr(p_to, 8)::uuid;
  elsif p_to like 'role:%' then r.role := substr(p_to, 6);
  elsif p_to is distinct from 'anyone' then return jsonb_build_object('allowed', false, 'reason', 'Choose who it goes to.'); end if;
  if _ticket_rule_pick(r, loc) is null then return jsonb_build_object('allowed', false, 'reason', 'Nobody there can work tickets. Choose somebody who can.'); end if;
  insert into it_ticket_rules as x (category, location, person, role, made_by) values (r.category, r.location, r.person, r.role, me)
    on conflict (org_id, category, location) do update set person = excluded.person, role = excluded.role, made_by = excluded.made_by, made_at = now() returning * into r;
  perform write_audit('technology.ticket.rule', 'Allowed', _ticket_rule_when(r) || ': ' || _ticket_rule_to(r));
  return jsonb_build_object('allowed', true, 'id', r.id);
end $$;

create or replace function remove_ticket_rule(p_id uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare r it_ticket_rules;
begin
  if not coalesce(has_capability(current_person_id(), 'technology.team.manage'), false) then return refuse('technology.ticket.rule', 'A manager in Technology writes the rules for who gets a ticket.', p_id::text); end if;
  delete from it_ticket_rules where id = p_id and org_id = current_org() returning * into r;
  if r.id is null then return jsonb_build_object('allowed', false, 'reason', 'That rule is already gone.'); end if;
  perform write_audit('technology.ticket.rule', 'Allowed', 'Removed: ' || _ticket_rule_when(r));
  return jsonb_build_object('allowed', true);
end $$;

create or replace function technology_ticket_rules_screen(p_args jsonb) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare may boolean := coalesce(has_capability(current_person_id(), 'technology.team.manage'), false); f jsonb;
begin
  if not coalesce(app_staff('technology') or reads_all(), false) then return null; end if;
  if may then f := jsonb_build_array(
    _gc_f('p_category', 'Kind of problem', 'choice', false, '', jsonb_build_object('blank', 'omit', 'options', '[{"value": "", "label": "Any kind"}]'::jsonb || (select coalesce(jsonb_agg(jsonb_build_object('value', c, 'label', c)), '[]') from jsonb_array_elements_text(it_setting('it_categories', '["Device", "Network", "Account and access", "Software", "Classroom AV", "Printing"]')) c))),
    _gc_f('p_location', 'Campus', 'choice', false, '', jsonb_build_object('blank', 'omit', 'options', '[{"value": "", "label": "Any campus"}]'::jsonb || (select coalesce(jsonb_agg(jsonb_build_object('value', l.key, 'label', replace(l.name, ' (demo)', '')) order by l.name), '[]') from records l where l.kind = 'location' and l.org_id = current_org()))),
    _gc_f('p_to', 'Goes to', 'choice', true, 'anyone', jsonb_build_object('options', '[{"value": "anyone", "label": "Anyone who works tickets"}]'::jsonb
      || (select coalesce(jsonb_agg(jsonb_build_object('value', 'role:' || role, 'label', 'Any ' || role) order by role), '[]') from (select distinct a.role from role_assignments a join people p on p.id = a.person_id where p.active and assignment_active(a) and a.department_id = any (app_departments('technology')) and has_capability(p.id, 'technology.ticket.work')) x)
      || (select coalesce(jsonb_agg(jsonb_build_object('value', 'person:' || (p ->> 'id'), 'label', p ->> 'name') order by p ->> 'name'), '[]') from jsonb_array_elements(_it_team()) p), 'help', 'For more than one person, it goes to whoever has the fewest open tickets.')));
  end if;
  return jsonb_build_object('title', 'Ticket rules', 'intro', 'Who a new ticket goes to on its own. With no rule for it, a ticket waits until a person gives it to someone.',
    'note', 'The closest rule wins: kind and campus, then kind, then campus, then a rule for every other ticket. A rule never moves a ticket that is already open.',
    'actions', case when may then jsonb_build_array(_gc_a('add', 'Add a rule', 'save_ticket_rule', '{}', f, '{"style": "primary", "submit": "Save", "done": "Saved. New tickets follow it."}')) else '[]'::jsonb end,
    'sections', jsonb_build_array(_gc_sec('Rules', (select jsonb_agg(_gc_row(jsonb_build_object('id', r.id, 'title', _ticket_rule_when(r), 'value', _ticket_rule_to(r),
          'detail', case when _ticket_rule_pick(r, r.location) is null then 'Nobody here can work tickets now, so these wait for a person.' when r.person is null then 'Next: ' || (select full_name from people where id = _ticket_rule_pick(r, r.location)) end,
          'tone', case when _ticket_rule_pick(r, r.location) is null then 'bad' end,
          'actions', case when may then jsonb_build_array(_gc_a('remove', 'Remove', 'remove_ticket_rule', jsonb_build_object('p_id', r.id), '[]', '{"style": "destructive", "confirm": "Remove this rule? Tickets it already sent stay where they are.", "done": "Removed."}')) end))
        order by (r.category is not null and r.location is not null) desc, (r.category is not null) desc, (r.location is not null) desc, r.category, _ticket_rule_when(r)) from it_ticket_rules r where r.org_id = current_org()),
      'No rules, so a person gives out every ticket.')));
end $$;

do $do$ begin
  perform pg_temp.swap('create_it_ticket(text,text,text,text,text,text,text,text,text,uuid)', $x$    returning id into tid;
$x$, $x$    returning id into tid;
  if p_assign_to is null then p_assign_to := _it_send_by_rule(tid); end if;
$x$);
  perform pg_temp.swap('_it_people_ticket(uuid,text,text,text,timestamptz,text,bigint)', $x$p_what, p_event) returning id into tid;
$x$, $x$p_what, p_event) returning id into tid;
  if _it_send_by_rule(tid) is not null then perform _it_tell_assigned(tid); end if;
$x$);
  perform pg_temp.swap('it_ticket_card(text)', $x$    'loaner', _it_ticket_loaner(t, me),$x$, $x$    'loaner', _it_ticket_loaner(t, me),
    'rule', case when t.sent_by_rule is not null and _it_side(me) then 'A rule sent it to them: ' || t.sent_by_rule || '.' end,$x$);
  -- Given to somebody else by hand, it is no longer the rule's doing
  perform pg_temp.swap('update_it_ticket(text,text,text,uuid,text)', $x$    assigned_to = coalesce(p_assign_to, assigned_to),$x$, $x$    assigned_to = coalesce(p_assign_to, assigned_to), sent_by_rule = case when p_assign_to is distinct from assigned_to and p_assign_to is not null then null else sent_by_rule end,$x$);
end $do$;

select _register_provider('screen', 'technology.ticket_rules', 'technology', 'technology_ticket_rules_screen(jsonb)', 'technology/Ticket rules');
insert into app_menu_screens (stack, screen, needs) values
  ('technology', 'Ticket rules', array[]::text[]);
select _register_app_screen('technology', 'Ticket rules', 'Technology', 'Ticket rules', 'arrow.triangle.branch', '_app_menu_may(text,text)', 106);
revoke all on function _ticket_rule_when(it_ticket_rules), _ticket_rule_to(it_ticket_rules), _ticket_rule_pick(it_ticket_rules, uuid), _it_send_by_rule(text), technology_ticket_rules_screen(jsonb),
  save_ticket_rule(text, text, text), remove_ticket_rule(uuid) from public, anon, authenticated;
grant execute on function save_ticket_rule(text, text, text), remove_ticket_rule(uuid) to authenticated;
select _hand_functions_to_app();
