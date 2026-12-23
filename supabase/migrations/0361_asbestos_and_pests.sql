-- 0361: registers for asbestos and pest control (docs/work-orders/2026-12-23-work-orders-district.md).
--
-- What was wrong: nothing in the product held where asbestos is, when it was last checked, who is trained to work near it,
-- which pest treatment was used where, or how long people stay out. A work order at a building with asbestos said nothing.
--
-- What is built: the places and materials, the checks, the people and their training or license, the treatments, and the
-- notices given. A work order and a vendor's job sheet say what is on record for that building before anyone drills.
--
-- The rule kept: a due date is counted only from a rule read on its official page. building_rules holds each one with its
-- page and the day it was read. A rule that could not be read there says "UNVERIFIED — LEGAL REVIEW REQUIRED", has no
-- number in it, and nothing is counted from it. No screen says a building complies.

create table building_rules (
  key text primary key, program text not null check (program in ('Asbestos', 'Pests')),
  words text not null, cite text not null, url text, read_on date, confirmed boolean not null,
  every_months int, sort int not null,
  check (confirmed or (every_months is null and cite like 'UNVERIFIED%')), check (not confirmed or (url is not null and read_on is not null))
);
comment on table building_rules is 'Universal data: what federal law and the Texas agency ask of a district for asbestos and pests, each with its official page and the day it was read (0361). Written only by migrations.';
alter table building_rules enable row level security;
create policy building_rules_read on building_rules for select to authenticated, k12_app using (true);
grant select on building_rules to authenticated, k12_app;
revoke insert, update, delete on building_rules from anon, authenticated;

insert into building_rules (key, program, words, cite, url, read_on, confirmed, every_months, sort) values
  ('asb.surveillance', 'Asbestos', 'At least once every 6 months after a management plan is in effect, look over every area with asbestos-containing building material, or material assumed to be. Record the date, the name of the person, and any change in condition.', '40 CFR 763.92(b)', 'https://www.ecfr.gov/current/title-40/chapter-I/subchapter-R/part-763/subpart-E/section-763.92', '2026-12-23', true, 6, 10),
  ('asb.reinspection', 'Asbestos', 'At least once every 3 years after a management plan is in effect, an accredited inspector reinspects all of it. The record goes to the district''s designated person within 30 days.', '40 CFR 763.85(b)', 'https://www.ecfr.gov/current/title-40/chapter-I/subchapter-R/part-763/subpart-E/section-763.85', '2026-12-23', true, 36, 20),
  ('asb.yearly_notice', 'Asbestos', 'At least once each school year, tell parent, teacher and employee organizations in writing that the management plan can be seen. Where there is none, tell the people themselves. A dated copy goes in the plan.', '40 CFR 763.93(g)', 'https://www.ecfr.gov/current/title-40/chapter-I/subchapter-R/part-763/subpart-E/section-763.93', '2026-12-23', true, null, 30),
  ('asb.plan_copies', 'Asbestos', 'Keep a current copy of the plan at the district office and at the school. The school shows it within 5 working days of a request, and to workers before work begins in any area.', '40 CFR 763.93(g)', 'https://www.ecfr.gov/current/title-40/chapter-I/subchapter-R/part-763/subpart-E/section-763.93', '2026-12-23', true, null, 40),
  ('asb.short_term', 'Asbestos', 'Tell short-term workers who may come near it, such as utility workers and exterminators, where it is.', '40 CFR 763.84(d)', 'https://www.ecfr.gov/current/title-40/chapter-I/subchapter-R/part-763/subpart-E', '2026-12-23', true, null, 50),
  ('asb.awareness', 'Asbestos', 'Maintenance and custodial staff who may work in a building with it have at least 2 hours of awareness training. New staff have it within 60 days of starting.', '40 CFR 763.92(a)(1)', 'https://www.ecfr.gov/current/title-40/chapter-I/subchapter-R/part-763/subpart-E/section-763.92', '2026-12-23', true, null, 60),
  ('asb.disturb', 'Asbestos', 'Staff whose work will disturb it have 14 more hours of training.', '40 CFR 763.92(a)(2)', 'https://www.ecfr.gov/current/title-40/chapter-I/subchapter-R/part-763/subpart-E/section-763.92', '2026-12-23', true, null, 70),
  ('asb.labels', 'Asbestos', 'A warning label stays beside it in routine maintenance areas, such as boiler rooms, until it is removed.', '40 CFR 763.95', 'https://www.ecfr.gov/current/title-40/chapter-I/subchapter-R/part-763/subpart-E', '2026-12-23', true, null, 80),
  ('asb.texas', 'Asbestos', 'Whether Texas law asks more than the federal rule, such as a state license for the inspector or a notice to the State before work.', 'UNVERIFIED — LEGAL REVIEW REQUIRED', null, null, false, null, 90),
  ('pest.coordinator', 'Pests', 'The superintendent names an integrated pest management (IPM) coordinator, who finishes an approved course within six months of being named and earns six continuing education units every three years.', '4 TAC 7.201 and 7.202, as the Texas Department of Agriculture states them', 'https://texasagriculture.gov/Regulatory-Programs/Pesticides/Structural-Pest-Control-Service/School-Integrated-Pest-Management', '2026-12-23', true, 6, 110),
  ('pest.records', 'Pests', 'The IPM coordinator keeps pest control records for two years and shows them to a state inspector who asks.', '4 TAC 7.202, as the Texas Department of Agriculture states it', 'https://texasagriculture.gov/Regulatory-Programs/Pesticides/Structural-Pest-Control-Service/School-Integrated-Pest-Management', '2026-12-23', true, null, 120),
  ('pest.sign', 'Pests', 'The licensed applicator gives the school a pest control sign at least 48 hours before a planned indoor treatment, unless the space is vacant, unused and unoccupied or an emergency needs treatment sooner.', '4 TAC 7.146, in the Texas Department of Agriculture''s copy', 'https://texasagriculture.gov/Portals/0/Files/ACP/SPCS/Pest_Control_Sign_Rule.pdf', '2026-12-23', true, null, 130),
  ('pest.classes', 'Pests', 'Every pesticide a district uses is classed Green, Yellow or Red. The certified applicator writes why a Yellow product is needed and approves it, and the IPM coordinator keeps that for two years.', '4 TAC 7.204, as the Texas Department of Agriculture states it', 'https://texasagriculture.gov/Regulatory-Programs/Pesticides/Structural-Pest-Control-Service/School-Integrated-Pest-Management/School-IPM-FAQs', '2026-12-23', true, null, 140),
  ('pest.stay_out', 'Pests', 'How long students and staff stay out after each class of product, and how far away they stay from an outdoor treatment. Until counsel confirms it, the applicator types the time from the product''s label.', 'UNVERIFIED — LEGAL REVIEW REQUIRED', null, null, false, null, 150),
  ('pest.posting', 'Pests', 'Where a notice is posted, for how long, and how early for an outdoor treatment.', 'UNVERIFIED — LEGAL REVIEW REQUIRED', null, null, false, null, 160),
  ('pest.red', 'Pests', 'Who approves a Red product, and in what emergency.', 'UNVERIFIED — LEGAL REVIEW REQUIRED', null, null, false, null, 170);

create table asbestos_places (
  id uuid primary key default gen_random_uuid(),
  campus uuid not null references records(id) deferrable,
  area text not null check (length(trim(area)) between 2 and 120), material text not null check (length(trim(material)) between 2 and 120), amount text,
  crumbles boolean, assumed boolean not null default false, condition text not null check (condition in ('Good', 'Damaged', 'Badly damaged', 'Not known')),
  status text not null default 'In place' check (status in ('In place', 'Sealed or enclosed', 'Removed')), changed_on date,
  labeled boolean not null default false, note text, saved_by uuid references people(id) deferrable, saved_at timestamptz not null default now()
);
create table asbestos_plans (
  id uuid primary key default gen_random_uuid(), campus uuid not null references records(id) deferrable,
  in_effect_on date, kept_at text, contact text, saved_by uuid references people(id) deferrable, saved_at timestamptz not null default now(), unique (campus)
);
create table asbestos_checks (
  id uuid primary key default gen_random_uuid(), campus uuid not null references records(id) deferrable,
  kind text not null check (kind in ('Six-month check', 'Three-year reinspection')),
  done_on date not null, done_by text not null, accreditation text, changed boolean not null, changes text,
  work_order text references work_orders(id) deferrable, recorded_by uuid references people(id) deferrable, recorded_at timestamptz not null default now()
);
create table building_people (
  id uuid primary key default gen_random_uuid(), program text not null check (program in ('Asbestos', 'Pests')),
  person uuid references people(id) deferrable, name text not null, company text,
  role text not null check (role in ('Awareness training', 'Training to disturb asbestos', 'Accredited inspector', 'IPM coordinator', 'Licensed applicator')),
  since date, done_on date, hours numeric(5,1) check (hours >= 0), number text, good_until date, active boolean not null default true,
  saved_by uuid references people(id) deferrable, saved_at timestamptz not null default now()
);
create table pest_treatments (
  id uuid primary key default gen_random_uuid(), campus uuid not null references records(id) deferrable,
  area text not null check (length(trim(area)) between 2 and 120), indoors boolean not null, pest text not null, why text,
  method text not null check (method in ('No pesticide', 'Pesticide')), product text, epa_number text, class text check (class in ('Green', 'Yellow', 'Red')),
  approved_by text, approval_reason text, applicator uuid references building_people(id) deferrable,
  planned_for timestamptz not null, emergency text, vacant boolean not null default false, sign_given_at timestamptz, keep_out_until timestamptz,
  status text not null default 'Planned' check (status in ('Planned', 'Done', 'Cancelled')), done_at timestamptz, amount_used text, note text,
  work_order text references work_orders(id) deferrable,
  planned_by uuid references people(id) deferrable, planned_at timestamptz not null default now(), closed_by uuid references people(id) deferrable,
  check (method = 'No pesticide' or (product is not null and class is not null and applicator is not null))
);
create table building_notices (
  id uuid primary key default gen_random_uuid(), program text not null check (program in ('Asbestos', 'Pests')), campus uuid references records(id) deferrable,
  kind text not null check (kind in ('Yearly notice', 'Told a short-term worker', 'Notice of a treatment')),
  told text not null check (length(trim(told)) between 2 and 200), how text not null, given_on date not null, treatment uuid references pest_treatments(id) deferrable,
  recorded_by uuid references people(id) deferrable, recorded_at timestamptz not null default now()
);
select _org_table(t) from unnest(array['asbestos_places', 'asbestos_plans', 'asbestos_checks', 'building_people', 'pest_treatments', 'building_notices']::regclass[]) t;
select _legal_hold_guard_on(t) from unnest(array['asbestos_places', 'asbestos_plans', 'asbestos_checks', 'building_people', 'pest_treatments', 'building_notices']::regclass[]) t;
revoke all on asbestos_places, asbestos_plans, asbestos_checks, building_people, pest_treatments, building_notices from anon, authenticated;   -- read through building_registers()
create index asbestos_places_campus on asbestos_places (campus);
create index asbestos_checks_campus on asbestos_checks (campus, kind, done_on desc);
create index pest_treatments_campus on pest_treatments (campus, planned_for desc);

insert into settings (org_id, key, value, basis, category, label, description, value_type, owner, min_value, max_value)
select o.id, 'register_remind_days', '30', 'District practice.', 'Facilities', 'Remind before an asbestos check is due (days)', 'How many days ahead a check or reinspection shows as due and joins the managers'' to-dos.', 'number', 'department:facilities', 0, 180
  from organizations o on conflict do nothing;
insert into notification_topics (topic, module, label, required, default_channels, subject, body, link) values
  ('facilities.treatment_planned', 'facilities', 'A pest treatment is planned at your campus', false, '{inapp,email}',
   'A pest treatment is planned at {campus}', 'It is planned for {when}. Maintenance can tell you which area it is and how long to keep people out.', '#/campus/my-day')
on conflict (topic) do nothing;

create function _registers_works() returns boolean language sql stable security definer set search_path = public as $$
  select current_person_id() is not null and (person_rank(current_person_id(), dept_for('facilities')) >= 1 or chief_over(current_person_id(), dept_for('facilities'))) $$;
create function _campus_loc(p_key text) returns uuid language sql stable security definer set search_path = public as $$ select id from records where kind = 'location' and key = p_key $$;

create function save_asbestos_place(p_id uuid, p_campus_key text, p jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); c uuid := _campus_loc(p_campus_key); st text := coalesce(p ->> 'status', 'In place'); new_id uuid;
begin
  if not _facilities_manager(me) then return refuse('facilities.asbestos.save', 'Only a Maintenance manager changes the asbestos register.', p_campus_key); end if;
  if c is null then return jsonb_build_object('allowed', false, 'reason', 'Choose the building.'); end if;
  if length(trim(coalesce(p ->> 'area', ''))) not between 2 and 120 or length(trim(coalesce(p ->> 'material', ''))) not between 2 and 120 then return jsonb_build_object('allowed', false, 'reason', 'Say where it is and what it is.'); end if;
  if st not in ('In place', 'Sealed or enclosed', 'Removed') or coalesce(p ->> 'condition', 'Not known') not in ('Good', 'Damaged', 'Badly damaged', 'Not known') then return jsonb_build_object('allowed', false, 'reason', 'Choose its condition and whether it is still there.'); end if;
  if st = 'Removed' and nullif(p ->> 'changed_on', '') is null then return jsonb_build_object('allowed', false, 'reason', 'Enter the day it was removed.'); end if;
  if p_id is null then insert into asbestos_places (campus, area, material, condition) values (c, trim(p ->> 'area'), trim(p ->> 'material'), 'Not known') returning id into new_id;
  else select id into new_id from asbestos_places where id = p_id and campus = c for update; if new_id is null then return jsonb_build_object('allowed', false, 'reason', 'That place is not on this building''s register.'); end if; end if;
  update asbestos_places set area = trim(p ->> 'area'), material = trim(p ->> 'material'), amount = nullif(left(trim(p ->> 'amount'), 80), ''), crumbles = nullif(p ->> 'crumbles', '')::boolean, assumed = coalesce((p ->> 'assumed')::boolean, false),
    condition = coalesce(p ->> 'condition', 'Not known'), status = st, changed_on = nullif(p ->> 'changed_on', '')::date, labeled = coalesce((p ->> 'labeled')::boolean, false), note = nullif(left(trim(p ->> 'note'), 500), ''), saved_by = me, saved_at = now() where id = new_id;
  perform write_audit('facilities.asbestos.save', 'Allowed', format('%s %s', p_campus_key, new_id));
  return jsonb_build_object('allowed', true, 'id', new_id);
end $$;
create function save_asbestos_plan(p_campus_key text, p_in_effect_on date, p_kept_at text, p_contact text) returns jsonb language plpgsql security definer set search_path = public as $$
declare c uuid := _campus_loc(p_campus_key);
begin
  if not _facilities_manager(current_person_id()) then return refuse('facilities.asbestos.plan', 'Only a Maintenance manager changes the asbestos register.', p_campus_key); end if;
  if c is null or p_in_effect_on is null or p_in_effect_on > (now() at time zone _tz())::date then return jsonb_build_object('allowed', false, 'reason', 'Choose the building and the day its management plan took effect.'); end if;
  insert into asbestos_plans (campus, in_effect_on, kept_at, contact, saved_by) values (c, p_in_effect_on, nullif(left(trim(p_kept_at), 200), ''), nullif(left(trim(p_contact), 200), ''), current_person_id())
    on conflict (campus) do update set in_effect_on = excluded.in_effect_on, kept_at = excluded.kept_at, contact = excluded.contact, saved_by = excluded.saved_by, saved_at = now();
  perform write_audit('facilities.asbestos.plan', 'Allowed', p_campus_key);
  return jsonb_build_object('allowed', true);
end $$;
create function record_asbestos_check(p_campus_key text, p_kind text, p_done_on date, p_done_by text, p_accreditation text, p_changed boolean, p_changes text) returns jsonb language plpgsql security definer set search_path = public as $$
declare c uuid := _campus_loc(p_campus_key); new_id uuid; w jsonb;
begin
  if not _registers_works() then return refuse('facilities.asbestos.check', 'Only Maintenance staff record an asbestos check.', p_campus_key); end if;
  if c is null or not exists (select 1 from asbestos_places where campus = c and status <> 'Removed') then return jsonb_build_object('allowed', false, 'reason', 'No asbestos is on record at that building. Add where it is first.'); end if;
  if p_kind is null or p_kind not in ('Six-month check', 'Three-year reinspection') then return jsonb_build_object('allowed', false, 'reason', 'Choose the kind of check.'); end if;
  if p_done_on is null or p_done_on > (now() at time zone _tz())::date then return jsonb_build_object('allowed', false, 'reason', 'Enter the day it was done.'); end if;
  if length(trim(coalesce(p_done_by, ''))) < 3 then return jsonb_build_object('allowed', false, 'reason', 'Enter the name of the person who did it.'); end if;
  if p_kind = 'Three-year reinspection' and nullif(trim(p_accreditation), '') is null then return jsonb_build_object('allowed', false, 'reason', 'A reinspection is done by an accredited inspector (40 CFR 763.85(b)). Enter the state and accreditation number.'); end if;
  if p_changed is null or (p_changed and length(trim(coalesce(p_changes, ''))) < 3) then return jsonb_build_object('allowed', false, 'reason', 'Say whether anything changed, and what.'); end if;
  insert into asbestos_checks (campus, kind, done_on, done_by, accreditation, changed, changes, recorded_by)
    values (c, p_kind, p_done_on, trim(p_done_by), nullif(trim(p_accreditation), ''), p_changed, nullif(left(trim(p_changes), 1000), ''), current_person_id()) returning id into new_id;
  if p_changed then   -- somebody has to look at it: one work order, for a manager to assign
    w := _open_work_order('Asbestos: a change was found', 'Found on the ' || lower(p_kind) || ' of ' || to_char(p_done_on, 'FMMonth FMDD') || ': ' || trim(p_changes) || '. Do not disturb it.', c, null, 'High', 'Asbestos register', 'Inspection', null,
      'Inspection follow-up', case when exists (select 1 from jsonb_array_elements_text(_setting('wo_categories')) x where x = 'Life safety') then 'Life safety' end, null, 'asbestos-check:' || new_id, null, null, null);
    update asbestos_checks set work_order = w ->> 'id' where id = new_id;
  end if;
  perform write_audit('facilities.asbestos.check', 'Allowed', format('%s %s', p_campus_key, p_kind));
  return jsonb_build_object('allowed', true, 'id', new_id, 'work_order', w ->> 'id');
end $$;
create function save_building_person(p_id uuid, p jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); who people; new_id uuid := p_id; prog text;
begin
  if not _facilities_manager(me) then return refuse('facilities.building_person.save', 'Only a Maintenance manager changes who is trained or licensed.'); end if;
  prog := case when p ->> 'role' in ('IPM coordinator', 'Licensed applicator') then 'Pests' when p ->> 'role' in ('Awareness training', 'Training to disturb asbestos', 'Accredited inspector') then 'Asbestos' end;
  if prog is null then return jsonb_build_object('allowed', false, 'reason', 'Choose what they are trained or licensed for.'); end if;
  if nullif(p ->> 'person', '') is not null then select * into who from people where id = (p ->> 'person')::uuid and active; if who.id is null then return jsonb_build_object('allowed', false, 'reason', 'Choose someone on staff.'); end if; end if;
  if who.id is null and length(trim(coalesce(p ->> 'name', ''))) < 3 then return jsonb_build_object('allowed', false, 'reason', 'Enter their name.'); end if;
  if p ->> 'role' = 'Licensed applicator' and nullif(trim(p ->> 'number'), '') is null then return jsonb_build_object('allowed', false, 'reason', 'Enter the license number.'); end if;
  if new_id is null then insert into building_people (program, name, role) values (prog, 'new', p ->> 'role') returning id into new_id; end if;
  update building_people set program = prog, person = who.id, name = coalesce(who.full_name, trim(p ->> 'name')), company = nullif(left(trim(p ->> 'company'), 120), ''), role = p ->> 'role', since = nullif(p ->> 'since', '')::date, done_on = nullif(p ->> 'done_on', '')::date,
    hours = nullif(p ->> 'hours', '')::numeric, number = nullif(left(trim(p ->> 'number'), 60), ''), good_until = nullif(p ->> 'good_until', '')::date, active = coalesce((p ->> 'active')::boolean, true), saved_by = me, saved_at = now() where id = new_id;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'That line is no longer there.'); end if;
  perform write_audit('facilities.building_person.save', 'Allowed', format('%s %s', p ->> 'role', new_id));
  return jsonb_build_object('allowed', true, 'id', new_id);
end $$;

create function plan_pest_treatment(p_campus_key text, p jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); c uuid := _campus_loc(p_campus_key); a building_people; at_ timestamptz := nullif(p ->> 'planned_for', '')::timestamptz; stay timestamptz := nullif(p ->> 'keep_out_until', '')::timestamptz; new_id uuid; chem boolean := p ->> 'method' = 'Pesticide'; head uuid;
begin
  if not _registers_works() then return refuse('facilities.pest.plan', 'Only Maintenance staff plan a pest treatment.', p_campus_key); end if;
  if c is null or length(trim(coalesce(p ->> 'area', ''))) not between 2 and 120 or length(trim(coalesce(p ->> 'pest', ''))) < 2 then return jsonb_build_object('allowed', false, 'reason', 'Choose the building, and say the area and the pest.'); end if;
  if coalesce(p ->> 'method', '') not in ('No pesticide', 'Pesticide') or p ->> 'indoors' is null then return jsonb_build_object('allowed', false, 'reason', 'Say whether a pesticide is used, and whether it is indoors.'); end if;
  if at_ is null or at_ < now() - interval '1 hour' then return jsonb_build_object('allowed', false, 'reason', 'Choose when it is planned.'); end if;
  if chem then
    if nullif(trim(p ->> 'product'), '') is null or coalesce(p ->> 'class', '') not in ('Green', 'Yellow', 'Red') then return jsonb_build_object('allowed', false, 'reason', 'Enter the product and its class: Green, Yellow or Red.'); end if;
    select * into a from building_people where id = nullif(p ->> 'applicator', '')::uuid and role = 'Licensed applicator' and active;
    if a.id is null then return jsonb_build_object('allowed', false, 'reason', 'Choose the licensed applicator. Add them under People first.'); end if;
    if a.good_until < (at_ at time zone _tz())::date then return refuse('facilities.pest.plan', format('%s''s license on file ends %s, before this treatment.', a.name, to_char(a.good_until, 'FMMonth FMDD, YYYY')), p_campus_key); end if;
    if stay is null or stay < at_ then return jsonb_build_object('allowed', false, 'reason', 'Enter how long people stay out, from the product''s label.'); end if;
    if p ->> 'class' <> 'Green' and (length(trim(coalesce(p ->> 'approved_by', ''))) < 3 or length(trim(coalesce(p ->> 'approval_reason', ''))) < 3) then return jsonb_build_object('allowed', false, 'reason', 'A Yellow or Red product needs the certified applicator''s written approval: who approved it, and why it is needed.'); end if;
  end if;
  insert into pest_treatments (campus, area, indoors, pest, why, method, product, epa_number, class, approved_by, approval_reason, applicator, planned_for, emergency, vacant, keep_out_until, planned_by)
    values (c, trim(p ->> 'area'), (p ->> 'indoors')::boolean, left(trim(p ->> 'pest'), 80), nullif(left(trim(p ->> 'why'), 500), ''), p ->> 'method', case when chem then left(trim(p ->> 'product'), 120) end, case when chem then nullif(left(trim(p ->> 'epa_number'), 40), '') end,
      case when chem then p ->> 'class' end, case when chem then nullif(left(trim(p ->> 'approved_by'), 120), '') end, case when chem then nullif(left(trim(p ->> 'approval_reason'), 500), '') end, a.id, at_, nullif(left(trim(p ->> 'emergency'), 300), ''), coalesce((p ->> 'vacant')::boolean, false), stay, me) returning id into new_id;
  select head_person into head from org_units where kind = 'campus' and location = c limit 1;
  if chem and head is not null and head is distinct from me then
    perform notify(head, 'facilities.treatment_planned', jsonb_build_object('campus', _wo3_place((select name from records where id = c)), 'when', _wo_time_words(at_)), null); end if;
  perform write_audit('facilities.pest.plan', 'Allowed', format('%s %s', p_campus_key, new_id));
  return jsonb_build_object('allowed', true, 'id', new_id);
end $$;
create function pest_sign_given(p_id uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare t pest_treatments;
begin
  if not _registers_works() then return refuse('facilities.pest.sign', 'Only Maintenance staff record the pest control sign.'); end if;
  update pest_treatments set sign_given_at = now() where id = p_id and status = 'Planned' and sign_given_at is null returning * into t;
  if t.id is null then return jsonb_build_object('allowed', false, 'reason', 'The sign is already on record, or this treatment is closed.'); end if;
  perform write_audit('facilities.pest.sign', 'Allowed', p_id::text);
  return jsonb_build_object('allowed', true, 'late', t.indoors and t.planned_for - t.sign_given_at < interval '48 hours');
end $$;
create function close_pest_treatment(p_id uuid, p_done boolean, p_amount_used text default null, p_keep_out_until timestamptz default null, p_note text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare t pest_treatments;
begin
  if not _registers_works() then return refuse('facilities.pest.close', 'Only Maintenance staff close a pest treatment.'); end if;
  select * into t from pest_treatments where id = p_id for update;
  if t.id is null or t.status <> 'Planned' then return jsonb_build_object('allowed', false, 'reason', 'This treatment is already closed.'); end if;
  if p_done then
    if t.method = 'Pesticide' and t.indoors and t.sign_given_at is null and t.emergency is null and not t.vacant then return refuse('facilities.pest.close', 'Record the pest control sign first. The applicator gives it to the school at least 48 hours before a planned indoor treatment (4 TAC 7.146).', p_id::text); end if;
    if t.method = 'Pesticide' and nullif(trim(p_amount_used), '') is null then return jsonb_build_object('allowed', false, 'reason', 'Enter how much was used.'); end if;
    if t.planned_for > now() + interval '12 hours' then return jsonb_build_object('allowed', false, 'reason', 'This treatment is still to come.'); end if;
  elsif nullif(trim(p_note), '') is null then return jsonb_build_object('allowed', false, 'reason', 'Say why it is cancelled.'); end if;
  update pest_treatments set status = case when p_done then 'Done' else 'Cancelled' end, done_at = case when p_done then now() end, amount_used = nullif(left(trim(p_amount_used), 80), ''), keep_out_until = coalesce(p_keep_out_until, keep_out_until),
    note = nullif(left(trim(p_note), 500), ''), closed_by = current_person_id() where id = p_id;
  perform write_audit('facilities.pest.close', 'Allowed', format('%s %s', p_id, case when p_done then 'done' else 'cancelled' end));
  return jsonb_build_object('allowed', true);
end $$;
create function record_building_notice(p_program text, p_kind text, p_campus_key text, p_told text, p_how text, p_given_on date, p_treatment uuid default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare c uuid := _campus_loc(p_campus_key);
begin
  if not _registers_works() then return refuse('facilities.notice.record', 'Only Maintenance staff record a notice.'); end if;
  if p_program is null or p_program not in ('Asbestos', 'Pests') or p_kind is null or p_kind not in ('Yearly notice', 'Told a short-term worker', 'Notice of a treatment') then return jsonb_build_object('allowed', false, 'reason', 'Choose the kind of notice.'); end if;
  if length(trim(coalesce(p_told, ''))) not between 2 and 200 or length(trim(coalesce(p_how, ''))) < 2 then return jsonb_build_object('allowed', false, 'reason', 'Say who was told, and how.'); end if;
  if p_given_on is null or p_given_on > (now() at time zone _tz())::date then return jsonb_build_object('allowed', false, 'reason', 'Enter the day it was given.'); end if;
  if c is null and p_kind <> 'Yearly notice' then return jsonb_build_object('allowed', false, 'reason', 'Choose the building.'); end if;
  insert into building_notices (program, campus, kind, told, how, given_on, treatment, recorded_by) values (p_program, c, p_kind, trim(p_told), left(trim(p_how), 200), p_given_on, (select id from pest_treatments where id = p_treatment), current_person_id());
  perform write_audit('facilities.notice.record', 'Allowed', concat_ws(' ', p_program, p_kind, p_campus_key));
  return jsonb_build_object('allowed', true);
end $$;

-- Where each building stands. A date is counted only from the two rules read on ecfr.gov, from the last check or from the
-- day the plan took effect. With neither on record there is no date, and the screen says so.
create function _asbestos_state() returns table (campus uuid, places int, damaged int, in_effect_on date, kept_at text, contact text, last_check date, next_check date, last_reinspection date, next_reinspection date)
language sql stable security definer set search_path = public as $$
  select x.campus, x.n, x.bad, p.in_effect_on, p.kept_at, p.contact, s.d, (coalesce(s.d, p.in_effect_on) + make_interval(months => (select every_months from building_rules where key = 'asb.surveillance')))::date,
         r.d, (coalesce(r.d, p.in_effect_on) + make_interval(months => (select every_months from building_rules where key = 'asb.reinspection')))::date
    from (select a.campus, count(*)::int n, count(*) filter (where a.condition in ('Damaged', 'Badly damaged'))::int bad from asbestos_places a where a.status <> 'Removed' group by 1) x
    left join asbestos_plans p on p.campus = x.campus
    left join lateral (select max(done_on) d from asbestos_checks c where c.campus = x.campus and c.kind = 'Six-month check') s on true
    left join lateral (select max(done_on) d from asbestos_checks c where c.campus = x.campus and c.kind = 'Three-year reinspection') r on true $$;
create function _due_state(p date) returns text language sql stable security definer set search_path = public as $$
  select case when p is null then 'No date on record' when p < (now() at time zone _tz())::date then 'Overdue' when p <= (now() at time zone _tz())::date + coalesce(setting_num('register_remind_days'), 30)::int then 'Due soon' else 'Current' end $$;

create or replace function _wo_building_notes(p_location uuid) returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('kind', k, 'words', t) order by k), '[]') from (
    select 'Asbestos' k, 'Asbestos is on record at this building: ' || string_agg(format('%s (%s%s)', area, material, case when assumed then ', assumed' else '' end), '; ' order by area) filter (where n <= 8)
             || case when count(*) > 8 then format('; and %s more places on the register', count(*) - 8) else '' end || '. Do not cut, drill, sand or move it. Ask Maintenance before any work near it.' t
      from (select a.*, row_number() over (order by area) n from asbestos_places a where a.campus = p_location and a.status <> 'Removed') a having count(*) > 0
    union all
    select 'Pest treatment', format('Keep out of %s until %s: a pest treatment is %s.', area, _wo_time_words(keep_out_until), case when status = 'Done' then 'done there' else 'planned there for ' || _wo_time_words(planned_for) end)
      from pest_treatments where campus = p_location and status <> 'Cancelled' and keep_out_until > now() and planned_for < now() + interval '14 days') z $$;

create function building_registers() returns jsonb language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); y jsonb; today date := (now() at time zone _tz())::date;
begin
  if not _wo3_staff() then return _wo3_refuse('The asbestos and pest registers are kept by Maintenance. To see a school''s asbestos management plan, ask its front office.'); end if;
  y := calendar_year_for(today, today);
  return jsonb_build_object('allowed', true, 'may_record', _registers_works(), 'may_manage', _facilities_manager(me),
    'campuses', (select coalesce(jsonb_agg(jsonb_build_object('key', key, 'name', _wo3_place(name)) order by name), '[]') from records where kind = 'location'),
    'buildings', (select coalesce(jsonb_agg(jsonb_build_object('campus', r.key, 'name', _wo3_place(r.name), 'places', s.places, 'damaged', s.damaged, 'plan_on', s.in_effect_on, 'kept_at', coalesce(s.kept_at, ''), 'contact', coalesce(s.contact, ''),
        'last_check', s.last_check, 'next_check', s.next_check, 'check_state', _due_state(s.next_check), 'last_reinspection', s.last_reinspection, 'next_reinspection', s.next_reinspection, 'reinspection_state', _due_state(s.next_reinspection)) order by r.name), '[]')
        from _asbestos_state() s join records r on r.id = s.campus),
    'places', (select coalesce(jsonb_agg(jsonb_build_object('id', a.id, 'campus', r.key, 'campus_name', _wo3_place(r.name), 'area', a.area, 'material', a.material, 'amount', coalesce(a.amount, ''), 'crumbles', a.crumbles, 'assumed', a.assumed, 'condition', a.condition, 'status', a.status, 'changed_on', a.changed_on, 'labeled', a.labeled, 'note', coalesce(a.note, '')) order by a.status = 'Removed', r.name, a.area), '[]')
        from asbestos_places a join records r on r.id = a.campus),
    'checks', (select coalesce(jsonb_agg(jsonb_build_object('id', c.id, 'campus_name', _wo3_place(r.name), 'kind', c.kind, 'done_on', c.done_on, 'done_by', c.done_by, 'accreditation', coalesce(c.accreditation, ''), 'changed', c.changed, 'changes', coalesce(c.changes, ''), 'work_order', c.work_order) order by c.done_on desc), '[]')
        from (select * from asbestos_checks order by done_on desc limit 100) c join records r on r.id = c.campus),
    'people', (select coalesce(jsonb_agg(jsonb_build_object('id', b.id, 'program', b.program, 'person', b.person, 'name', b.name, 'company', coalesce(b.company, ''), 'role', b.role, 'since', b.since, 'done_on', b.done_on, 'hours', b.hours, 'number', coalesce(b.number, ''), 'good_until', b.good_until, 'active', b.active,
          'state', case when b.role = 'IPM coordinator' and b.done_on is null then case when b.since is null then 'No date on record' else 'Course due ' || to_char(b.since + interval '6 months', 'FMMonth FMDD, YYYY') end
                        when b.role = 'Awareness training' and coalesce(b.hours, 0) < 2 then 'Under 2 hours on record' when b.role = 'Training to disturb asbestos' and coalesce(b.hours, 0) < 14 then 'Under 14 hours on record'
                        when b.good_until < today then 'Ended' else 'On record' end) order by b.active desc, b.role, b.name), '[]') from building_people b),
    'untrained', (select coalesce(jsonb_agg(t ->> 'name' order by t ->> 'name'), '[]') from jsonb_array_elements(_maintenance_team()) t where exists (select 1 from asbestos_places where status <> 'Removed')
        and not exists (select 1 from building_people b where b.person = (t ->> 'id')::uuid and b.role = 'Awareness training' and b.active and b.hours >= 2)),
    'treatments', (select coalesce(jsonb_agg(jsonb_build_object('id', t.id, 'campus', r.key, 'campus_name', _wo3_place(r.name), 'area', t.area, 'indoors', t.indoors, 'pest', t.pest, 'why', coalesce(t.why, ''), 'method', t.method, 'product', coalesce(t.product, ''), 'epa_number', coalesce(t.epa_number, ''), 'class', coalesce(t.class, ''),
          'approved_by', coalesce(t.approved_by, ''), 'approval_reason', coalesce(t.approval_reason, ''), 'applicator', coalesce(b.name, ''), 'license', coalesce(b.number, ''), 'planned_for', t.planned_for, 'status', t.status, 'done_at', t.done_at, 'keep_out_until', t.keep_out_until, 'keep_out', t.status <> 'Cancelled' and coalesce(t.keep_out_until > now() and t.planned_for <= now(), false),
          'amount_used', coalesce(t.amount_used, ''), 'emergency', coalesce(t.emergency, ''), 'note', coalesce(t.note, ''), 'sign_given_at', t.sign_given_at,
          'sign_by', case when t.method = 'Pesticide' and t.indoors and t.emergency is null and not t.vacant then t.planned_for - interval '48 hours' end,
          'sign_state', case when t.method <> 'Pesticide' or not t.indoors or t.emergency is not null or t.vacant then 'Not needed' when t.sign_given_at is null and t.status = 'Planned' then case when t.planned_for - interval '48 hours' < now() then 'Late' else 'To give' end
                             when t.sign_given_at is null then 'Not on record' when t.planned_for - t.sign_given_at < interval '48 hours' then 'Given late' else 'Given' end) order by t.status = 'Planned' desc, t.planned_for desc), '[]')
        from (select * from pest_treatments order by status = 'Planned' desc, planned_for desc limit 200) t join records r on r.id = t.campus left join building_people b on b.id = t.applicator),
    'notices', (select coalesce(jsonb_agg(jsonb_build_object('id', n.id, 'program', n.program, 'kind', n.kind, 'campus_name', coalesce(_wo3_place(r.name), 'Whole district'), 'told', n.told, 'how', n.how, 'given_on', n.given_on) order by n.given_on desc), '[]') from (select * from building_notices order by given_on desc limit 100) n left join records r on r.id = n.campus),
    'yearly_notice', case when not exists (select 1 from asbestos_places where status <> 'Removed') then 'Not needed: no asbestos is on record.' when y is null then 'No school year covers today on the district''s calendar, so it can''t be checked.'
        else coalesce((select format('Given %s, in the %s school year.', to_char(max(given_on), 'FMMonth FMDD, YYYY'), y ->> 'name') from building_notices where program = 'Asbestos' and kind = 'Yearly notice' and given_on between (y ->> 'starts_on')::date and (y ->> 'ends_on')::date having count(*) > 0),
                      format('No yearly notice is on record for the %s school year.', y ->> 'name')) end,
    'team', case when _facilities_manager(me) then _maintenance_team() else '[]'::jsonb end,
    'rules', (select jsonb_agg(jsonb_build_object('key', key, 'program', program, 'words', words, 'cite', cite, 'url', url, 'read_on', read_on, 'confirmed', confirmed) order by sort) from building_rules));
end $$;

create function facilities_registers_todo(p_args jsonb) returns table (key text, title text, detail text, due date, link text) language sql stable security definer set search_path = public as $$
  select z.k, z.t, z.d, z.due, '#/work_orders/asbestos-and-pests' from (
    select 'asb6:' || r.key k, 'Six-month asbestos check at ' || _wo3_place(r.name) t, _due_state(s.next_check) d, s.next_check due from _asbestos_state() s join records r on r.id = s.campus where _due_state(s.next_check) in ('Overdue', 'Due soon')
    union all select 'asb36:' || r.key, 'Three-year asbestos reinspection at ' || _wo3_place(r.name), _due_state(s.next_reinspection), s.next_reinspection from _asbestos_state() s join records r on r.id = s.campus where _due_state(s.next_reinspection) in ('Overdue', 'Due soon')
    union all select 'pest:' || t.id, 'Record the pest control sign for ' || _wo3_place(r.name), 'Treatment planned for ' || _wo_time_words(t.planned_for), ((t.planned_for - interval '48 hours') at time zone _tz())::date
      from pest_treatments t join records r on r.id = t.campus where t.status = 'Planned' and t.method = 'Pesticide' and t.indoors and t.sign_given_at is null and t.emergency is null and not t.vacant) z
   where _facilities_manager(current_person_id()) $$;
revoke all on function facilities_registers_todo(jsonb) from public, anon, authenticated;
select _register_provider('todo', 'facilities.registers', 'facilities', 'facilities_registers_todo(jsonb)', 'Asbestos checks and pest control signs due');

insert into app_menu_screens (stack, screen, needs) values
  ('work_orders', 'Asbestos and pests', array['part:staff']::text[])
on conflict do nothing;
select _register_app_screen('work_orders', 'Asbestos and pests', 'Maintenance', 'Asbestos and pests', 'exclamationmark.shield', '_app_menu_may(text,text)', 70);

select _hand_functions_to_app();
