-- 0148 Wave 1, CM-06: the Communications Stack goes live (docs/work-orders/2026-12-03-money-and-people-loop.md).
-- Its demo data is supabase/seed/demo_comms.sql. Saved audiences and alert templates are bulk-loadable.

update stack_catalog set status = 'live' where app_id = 'communications';

-- A saved audience: a name for one of the audience kinds, so a campus or a department is picked once.
create or replace function save_comm_audience(p_name text, p_kind text, p_ref text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; id_ uuid;
begin
  a := authorize('communications.message.draft');
  if not (a ->> 'allowed')::boolean then return a; end if;
  if coalesce(trim(p_name), '') = '' or p_kind not in ('staff_all', 'staff_department', 'staff_campus', 'guardians_campus', 'guardians_class', 'guardians_student') then
    return refuse('communications.audience.save', 'An audience needs a name and a kind: staff_all, staff_department, staff_campus, guardians_campus, guardians_class or guardians_student.');
  end if;
  if p_kind <> 'staff_all' and coalesce(trim(p_ref), '') = '' then
    return refuse('communications.audience.save', 'Say which department, campus, class or student it is for.');
  end if;
  select id into id_ from comm_audiences where lower(name) = lower(trim(p_name));
  if id_ is null then
    insert into comm_audiences (name, kind, ref, saved_by) values (trim(p_name), p_kind, nullif(trim(p_ref), ''), current_person_id()) returning id into id_;
  else
    update comm_audiences set kind = p_kind, ref = nullif(trim(p_ref), ''), saved_by = current_person_id(), saved_at = now() where id = id_;
  end if;
  return a || jsonb_build_object('id', id_);
end $$;

-- What the stack's Overview reads on open: counts that click through, and what waits on you.
create or replace function comm_overview() returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'awaiting', (select count(*) from comm_messages where status = 'Awaiting approval'),
    'scheduled', (select count(*) from comm_messages where status = 'Scheduled'),
    'sent_30', (select count(*) from comm_messages where status = 'Sent' and sent_at > now() - interval '30 days' and not practice),
    'failed_30', (select count(*) from comm_deliveries where status = 'Failed' and at > now() - interval '30 days'),
    'alerts_ready', (select count(*) from alert_templates where approved_at is not null),
    'can_alert', exists (select 1 from people p, jsonb_array_elements_text(coalesce(_setting('comm_alert_senders'), '[]')) x
                          where p.id = current_person_id() and lower(p.email) = lower(x)),
    'approval_over', coalesce((_setting('comm_approval_over') #>> '{}')::int, 25),
    'texts', 'Pause and confirm: the texting rules (C-01) are not supplied, so messages go by email and in the app.')
  where (select current_level()) between 1 and 5
$$;
grant execute on function save_comm_audience(text, text, text), comm_overview() to authenticated;

-- import kinds
do $$ declare d text; begin
  d := pg_get_functiondef('_import_row'::regproc);
  if position('when ''comm_audiences''' in d) = 0 then
    d := replace(d, $x$  when 'org_units' then$x$, $x$  when 'comm_audiences' then
    perform _ok(save_comm_audience(_cell(r,'name'), _cell(r,'kind'), _cell(r,'ref')));
    return 'Audience ' || _cell(r,'name');
  when 'alert_templates' then
    perform _ok(save_alert_template(_cell(r,'id'), _cell(r,'title'), _cell(r,'body')));
    return 'Alert ' || _cell(r,'id') || ', waiting for a second person to approve it';
  when 'org_units' then$x$);
    if position('when ''comm_audiences''' in d) = 0 then raise exception '_import_row did not take the communications kinds'; end if;
    execute d;
  end if;
end $$;

insert into import_kinds (kind, title, description, who, columns, sort) values
('comm_audiences', 'Message audiences', 'Saved audiences for district messages, so a campus or a department is picked by name. The people in each come from the stack that owns them, with parent rights applied.', 'Communications (Specialist and above)', '[{"name": "name", "required": true, "type": "text", "help": "What people pick, e.g. Riverbend families.", "example": "Riverbend families"}, {"name": "kind", "required": true, "type": "staff_all | staff_department | staff_campus | guardians_campus | guardians_class | guardians_student", "help": "Who it reaches.", "example": "guardians_campus"}, {"name": "ref", "required": false, "type": "department id, campus key, class id or student id", "help": "Blank only for staff_all.", "example": "RBE"}]'::jsonb, 49),
('alert_templates', 'Emergency alert templates', 'Pre-written emergency alerts. Each waits for a second person in Communications to approve it; once approved, the people named in Communications settings can send it with no further approval.', 'Communications (Specialist and above)', '[{"name": "id", "required": true, "type": "text", "help": "Short id, e.g. LOCKOUT.", "example": "LOCKOUT"}, {"name": "title", "required": true, "type": "text", "help": "", "example": "Lockout in effect"}, {"name": "body", "required": true, "type": "text", "help": "What people read.", "example": "A lockout is in effect at your campus. Stay inside. More soon."}]'::jsonb, 50)
on conflict (kind) do update set title = excluded.title, description = excluded.description,
  who = excluded.who, columns = excluded.columns, sort = excluded.sort;


select _hand_functions_to_app();
