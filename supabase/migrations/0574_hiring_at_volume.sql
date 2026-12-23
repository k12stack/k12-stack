-- 0574: Hiring at volume (gap review rank 32). New positions asked for and funded before they exist; a posting the business
-- office checks first; an offer outside the posted pay seen by a second person; hundreds of applicants screened, moved or
-- closed in one step by filter; how long jobs stay open; open jobs and past applicants loaded from the old system; and staff
-- whose registry check is due again. Applying, interviews, references and hiring stay where they were (0046 to 0049).
insert into settings (org_id, key, value, basis, category, label, description, value_type, owner, min_value, max_value)
select o.id, k, v::jsonb, 'A district choice.', 'Human Resources', l, d, t, 'department:human_resources', lo, hi from organizations o cross join (values
  ('hr_budget_check', 'false', 'The business office checks new positions and job postings', 'When this is on, a new position or a job posting waits for the business office to say it is in the budget, before Human Resources approves it.', 'boolean', null::numeric, null::numeric),
  ('hr_registry_recheck_days', '0', 'Check every employee against the registry again after this many days (0 = no)', 'Employees whose last registry check is older than this show on the Hiring desk.', 'number', 0, 1095)) z(k, v, l, d, t, lo, hi) on conflict do nothing;
insert into authority_rules (org_id, action, role_min, department, note) select o.id, 'people.position.fund', 'Manager', null, 'The business office says a position or a posting is in the budget' from organizations o where not exists (select 1 from authority_rules y where y.org_id = o.id and y.action = 'people.position.fund');

create table position_requests (
  id uuid primary key default gen_random_uuid(), title text not null check (length(trim(title)) between 1 and 200), why text not null, campus uuid references records(id) deferrable, department_id text, fte numeric(4,2) not null default 1 check (fte > 0 and fte <= 1), how_many int not null default 1 check (how_many between 1 and 200),
  pay_grade text, calendar_code text, needed_by date, cost numeric(12,2), account uuid references records(id) deferrable, requested_by uuid not null references people(id) deferrable, requested_at timestamptz not null default now(),
  status text not null default 'Waiting on Human Resources' check (status in ('Waiting on the business office', 'Waiting on Human Resources', 'Approved', 'Not approved', 'Taken back')),
  funded_by uuid references people(id) deferrable, funded_at timestamptz, fund_note text, decided_by uuid references people(id) deferrable, decided_at timestamptz, decided_why text, codes text[]
);
select _org_table('position_requests');
create index position_requests_open on position_requests (org_id, status, requested_at);
alter table job_postings add column budget_ok_by uuid references people(id) deferrable, add column budget_ok_at timestamptz, add column budget_note text, add column old_number text, add column file uuid;
create unique index job_postings_old_number on job_postings (org_id, old_number) where old_number is not null;
alter table applications add column offer_waiting jsonb;   -- an offer outside the posted pay, not shown to the candidate until a second person agrees
create index applications_offer_waiting on applications (org_id) where offer_waiting is not null;
create index applications_recent on applications (org_id, submitted_at);

create function _budget_check_on() returns boolean language sql stable security definer set search_path = public as $$ select hr_setting_bool('hr_budget_check', false) $$;
-- What a new position would cost for a year: the middle of its pay grade on the newest approved plan. Nothing when there is no plan.
create function _position_cost(p_grade text, p_fte numeric, p_calendar text) returns numeric language sql stable security definer set search_path = public as $$
  select round(_yearly(pl.basis, coalesce(l.middle, (select percentile_disc(0.5) within group (order by amount) from pay_plan_lines m where m.plan = pl.id and m.grade = p_grade)), p_fte, coalesce((select count(*)::int from calendar_workdays d where d.calendar = _hr_calendar(p_calendar)), pl.days), 8 * p_fte), 0)
    from pay_plans pl join pay_plan_lines l on l.plan = pl.id and l.grade = p_grade where pl.org_id = current_org() and pl.status = 'Approved' order by pl.school_year desc, l.step nulls first limit 1 $$;
create function _leads_people(p_person uuid) returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from position_assignments x join positions q on q.reports_to = x.position where x.person = p_person and x.starts <= _gov_today() and (x.ends is null or x.ends >= _gov_today())) $$;
create function request_position(p jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); acct uuid; camp uuid; id_ uuid; many int; f numeric;
begin
  camp := nullif(p ->> 'campus', '')::uuid; many := coalesce(nullif(p ->> 'how_many', '')::int, 1); f := coalesce(nullif(p ->> 'fte', '')::numeric, 1);
  if me is null or not (_hr_at_least(2) or _leads_people(me)) then return refuse('people.position.request', 'Someone who supervises people, or Human Resources, asks for a position.'); end if;
  if nullif(trim(p ->> 'title'), '') is null or nullif(trim(p ->> 'why'), '') is null then return refuse('people.position.request', 'Name the position and say why it is needed.'); end if;
  if f <= 0 or f > 1 or many not between 1 and 200 then return refuse('people.position.request', 'A position is up to one full job, and one request is for up to 200.'); end if;
  if camp is not null and not exists (select 1 from records where id = camp and kind = 'location') then return refuse('people.position.request', 'Choose the campus from the list.'); end if;
  if nullif(trim(p ->> 'account'), '') is not null then acct := _hr_record('account_code', trim(p ->> 'account')); if acct is null then return refuse('people.position.request', 'No account code ' || (p ->> 'account') || '.'); end if; end if;
  insert into position_requests (title, why, campus, department_id, fte, how_many, pay_grade, calendar_code, needed_by, cost, account, requested_by, status)
    values (trim(p ->> 'title'), trim(p ->> 'why'), camp, (select department_id from position_assignments x join positions q on q.id = x.position where x.person = me and x.ends is null and camp is null order by x.starts desc limit 1), f, many, nullif(trim(p ->> 'pay_grade'), ''), nullif(trim(p ->> 'calendar_code'), ''), nullif(p ->> 'needed_by', '')::date,
      _position_cost(nullif(trim(p ->> 'pay_grade'), ''), f, nullif(trim(p ->> 'calendar_code'), '')) * many, acct, me, case when _budget_check_on() then 'Waiting on the business office' else 'Waiting on Human Resources' end) returning id into id_;
  perform write_audit('people.position.request', 'Allowed', trim(p ->> 'title'));
  return jsonb_build_object('allowed', true, 'id', id_);
exception when invalid_text_representation or invalid_datetime_format or datetime_field_overflow then return refuse('people.position.request', 'One of the numbers or dates isn''t readable.');
end $$;
create function take_back_position_request(p_id uuid) returns jsonb language plpgsql security definer set search_path = public as $$
begin
  update position_requests set status = 'Taken back', decided_at = now() where id = p_id and requested_by = current_person_id() and status like 'Waiting%';
  if not found then return jsonb_build_object('allowed', false, 'reason', 'Only your own request, while it waits, can be taken back.'); end if;
  return jsonb_build_object('allowed', true);
end $$;
-- The business office: is there money for it? For a new position, or for a posting.
create function fund_position(p_id uuid, p_ok boolean, p_account text default null, p_note text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare r position_requests; j job_postings; a jsonb; acct uuid;
begin
  select * into r from position_requests where id = p_id for update; if r.id is null then select * into j from job_postings where id = p_id for update; end if;
  a := authorize('people.position.fund', dept_for('accounts_payable'), null, array[r.requested_by, j.requested_by]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if coalesce(r.status <> 'Waiting on the business office', true) and coalesce(j.status <> 'Pending approval' or j.budget_ok_by is not null, true) then return refuse('people.position.fund', 'That one isn''t waiting on the business office.', p_id::text); end if;
  if not p_ok and nullif(trim(p_note), '') is null then return refuse('people.position.fund', 'Say why there isn''t money for it.', p_id::text); end if;
  if nullif(trim(p_account), '') is not null then acct := _hr_record('account_code', trim(p_account)); if acct is null then return refuse('people.position.fund', 'No account code ' || p_account || '.', p_id::text); end if; end if;
  if r.id is not null then
    if p_ok and coalesce(acct, r.account) is null then return refuse('people.position.fund', 'Enter the account that pays for it.', p_id::text); end if;
    update position_requests set status = case when p_ok then 'Waiting on Human Resources' else 'Not approved' end, account = coalesce(acct, account), funded_by = current_person_id(), funded_at = now(), fund_note = nullif(trim(p_note), ''), decided_why = case when not p_ok then trim(p_note) end, decided_at = case when not p_ok then now() end, decided_by = case when not p_ok then current_person_id() end where id = p_id;
  elsif p_ok then update job_postings set budget_ok_by = current_person_id(), budget_ok_at = now(), budget_note = nullif(trim(p_note), '') where id = p_id;
  else update job_postings set status = 'Draft', budget_note = trim(p_note), updated_at = now() where id = p_id; end if;
  return a;
end $$;
create function decide_position(p_id uuid, p_ok boolean, p_code text default null, p_why text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare r position_requests; a jsonb; s jsonb; i int; made text[] := '{}'; c text := upper(trim(coalesce(p_code, '')));
begin
  select * into r from position_requests where id = p_id for update;
  a := authorize('people.position.save', 'human_resources', null, array[r.requested_by]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if r.id is null or r.status <> 'Waiting on Human Resources' then return refuse('people.position.save', case r.status when 'Waiting on the business office' then 'The business office answers first.' else 'That request has been answered.' end, p_id::text); end if;
  if not p_ok then
    if nullif(trim(p_why), '') is null then return refuse('people.position.save', 'Say why. The person who asked reads it.', p_id::text); end if;
    update position_requests set status = 'Not approved', decided_by = current_person_id(), decided_at = now(), decided_why = trim(p_why) where id = p_id; return a;
  end if;
  if c = '' then return refuse('people.position.save', 'Give the position its number.', p_id::text); end if;
  for i in 1 .. r.how_many loop
    s := null;
    if exists (select 1 from positions where org_id = current_org() and code = c || case when r.how_many > 1 then '-' || lpad(i::text, 2, '0') else '' end) then raise exception 'Position number % is already used.', c || case when r.how_many > 1 then '-' || lpad(i::text, 2, '0') else '' end; end if;
    s := _ok(save_position(c || case when r.how_many > 1 then '-' || lpad(i::text, 2, '0') else '' end, r.title, (select key from records where id = r.campus), r.department_id, r.calendar_code, r.fte, (select key from records where id = r.account), null, r.pay_grade, 'Vacant', null));
    made := made || (c || case when r.how_many > 1 then '-' || lpad(i::text, 2, '0') else '' end);
  end loop;
  update position_requests set status = 'Approved', decided_by = current_person_id(), decided_at = now(), decided_why = nullif(trim(p_why), ''), codes = made where id = p_id;
  return a || jsonb_build_object('say', _n_words(r.how_many, 'position', 'positions') || ' added, ready to post.');
end $$;

-- ---------------------------------------------------------------- a posting's budget check, and an offer outside the range
create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception 'hiring at volume: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;
select pg_temp.swap('approve_posting(uuid)', $x$  if j.position is not null and (select status from positions$x$, $x$  if _budget_check_on() and j.budget_ok_by is null then return refuse('people.posting.approve', 'The business office checks the money first.', j.job_no); end if;
  if j.position is not null and (select status from positions$x$);
select pg_temp.swap('submit_posting(uuid)', $x$set status = 'Pending approval', updated_at$x$, $x$set status = 'Pending approval', budget_ok_by = null, budget_ok_at = null, budget_note = null, updated_at$x$);
-- A posting loaded from a file never went through submit_posting, so its checks are made here too
select pg_temp.swap('approve_posting(uuid)', $x$  if _budget_check_on() and j.budget_ok_by is null$x$, $x$  if j.hiring_manager is null then return refuse('people.posting.approve', 'It has no hiring manager. Change the job to name one; applications go to them.', j.job_no); end if;
  if coalesce(trim(j.summary), '') = '' or coalesce(trim(j.qualifications), '') = '' then return refuse('people.posting.approve', 'Describe the job and its qualifications first; candidates read these.', j.job_no); end if;
  if _budget_check_on() and j.budget_ok_by is null$x$);
create function _send_offer(p_id uuid, p_offer jsonb) returns void language plpgsql security definer set search_path = public as $$
begin
  update applications set status = 'Offer', offer = p_offer, offer_waiting = null, updated_at = now() where id = p_id;
  perform _hire_event(p_id, 'Offer', format('Offer made: %s a year starting %s. Please answer by %s.', _hire_money((p_offer ->> 'salary')::numeric), to_char((p_offer ->> 'start')::date, 'FMMonth FMDD, YYYY'), to_char((p_offer ->> 'respond_by')::date, 'FMMonth FMDD')), true);
end $$;
select pg_temp.swap('make_offer(uuid,numeric,date,date,text)', $x$  if j.salary_max is not null and p_salary > j.salary_max then return refuse('people.offer.make', 'The offer is above the posted range. Change the posting or the offer.', ap.app_no); end if;$x$,
  $x$  if p_salary > j.salary_max or p_salary < j.salary_min then   -- a second person agrees first (0574); the candidate sees nothing yet
    if nullif(trim(p_note), '') is null then return refuse('people.offer.make', 'This is outside the posted pay. Say why in the note, for the second person who approves it.', ap.app_no); end if;
    update applications set offer_waiting = jsonb_build_object('salary', p_salary, 'start', p_start, 'respond_by', p_respond_by, 'why', trim(p_note), 'made_by', current_person_id(), 'made_at', now()), updated_at = now() where id = p_id;
    perform _hire_event(p_id, 'Note', format('Offer of %s waits for a second person: it is outside the posted pay.', _hire_money(p_salary)), false);
    return a || jsonb_build_object('waiting', true, 'note', 'This is outside the posted pay, so a second person approves it before the candidate sees it.');
  end if;$x$);
-- An offer that waits belongs to a recommended applicant. Moved, closed or withdrawn, it goes away
create function _offer_waiting_ends() returns trigger language plpgsql set search_path = public as $$ begin if new.status <> 'Recommended' then new.offer_waiting := null; end if; return new; end $$;
create trigger applications_offer_waiting_ends before update of status on applications for each row when (old.offer_waiting is not null) execute function _offer_waiting_ends();
-- The money was checked for one position, one share of a job and one pay range. When those change, it is checked again
create function _budget_ok_ends() returns trigger language plpgsql set search_path = public as $$
begin
  if new.status in ('Draft', 'Pending approval') and (new.position, new.fte, new.openings, new.pay_grade, new.salary_min, new.salary_max) is distinct from (old.position, old.fte, old.openings, old.pay_grade, old.salary_min, old.salary_max) then new.budget_ok_by := null; new.budget_ok_at := null; new.budget_note := null; end if;
  return new;
end $$;
create trigger job_postings_budget_ok_ends before update on job_postings for each row when (old.budget_ok_by is not null) execute function _budget_ok_ends();
create function answer_offer_request(p_id uuid, p_ok boolean, p_why text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare ap applications; a jsonb;
begin
  select * into ap from applications where id = p_id for update;
  if ap.id is null or ap.offer_waiting is null or ap.status <> 'Recommended' then return jsonb_build_object('allowed', false, 'reason', 'No offer is waiting there.'); end if;
  a := authorize('people.offer.make', 'human_resources', null, array[(ap.offer_waiting ->> 'made_by')::uuid, ap.person, ap.hired_person]);   -- nor the person it is for
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_ok then perform _send_offer(p_id, ap.offer_waiting - 'why' || jsonb_build_object('note', null, 'approved_by', current_person_id()));
  else
    if nullif(trim(p_why), '') is null then return refuse('people.offer.make', 'Say why, for the person who made it.', ap.app_no); end if;
    update applications set offer_waiting = null, updated_at = now() where id = p_id; perform _hire_event(p_id, 'Note', 'Offer not approved: ' || trim(p_why), false);
  end if;
  return a;
end $$;

-- ---------------------------------------------------------------- many applicants at once
create function _applicants(p_posting uuid, p_stage text, p_filter text default null, p_q text default null) returns setof applications language sql stable security definer set search_path = public as $$
  select * from applications a where a.org_id = current_org() and a.posting = p_posting and (p_stage is null or a.status = p_stage)
    and case coalesce(p_filter, '') when '' then true when 'meets' then a.meets_minimum when 'short' then a.meets_minimum = false when 'unread' then a.meets_minimum is null when 'no' then a.knockout when 'ours' then a.internal when 'yes' then not a.knockout and a.meets_minimum is distinct from false else false end
    and (p_q is null or lower(a.snapshot ->> 'full_name') like '%' || replace(replace(replace(lower(p_q), '\', '\\'), '%', '\%'), '_', '\_') || '%' or lower(a.app_no) = lower(p_q)) $$;
-- Moves, closes or screens everyone a filter shows. The count they saw has to be the count that is there, and each
-- application still passes the same checks as when it is moved by itself; the ones that can't move stay, and the answer says why.
create function change_applicants(p_posting uuid, p_stage text, p_filter text, p_seen int, p_do text, p_why text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('people.application.screen', 'human_resources'); n int; ap record; r jsonb; done int := 0; there int := 0; seen int := 0; why jsonb := '{}'; k text; say text;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_do is null or p_do not in ('Meets the minimum', 'Doesn''t meet the minimum', 'HR screening', 'Manager review', 'Interview', 'References', 'Not selected') then return refuse('people.application.screen', 'Choose what to do with them.'); end if;
  if p_do = 'Not selected' and nullif(trim(p_why), '') is null then return refuse('people.application.screen', 'Say why, for the record. The candidates don''t see it.'); end if;
  if p_stage in ('Offer', 'Hired', 'Withdrawn', 'Not selected') then return refuse('people.application.screen', 'Those are finished, or have an offer. Open them one at a time.'); end if;
  select count(*) into n from _applicants(p_posting, p_stage, nullif(p_filter, ''));
  if n = 0 or p_seen is distinct from n then return refuse('people.application.screen', format('The list changed while you had it open: it has %s now. Look again, then choose.', n)); end if;
  for ap in select id, status, meets_minimum from _applicants(p_posting, p_stage, nullif(p_filter, '')) order by submitted_at, id loop
    exit when done >= 500; seen := seen + 1;   -- 500 changes at a time; the next time starts where this one stopped
    if (case p_do when 'Meets the minimum' then ap.meets_minimum and ap.status <> 'Submitted' when 'Doesn''t meet the minimum' then not ap.meets_minimum and ap.status <> 'Submitted' else ap.status = p_do end) then there := there + 1; continue; end if;
    r := case when p_do = 'Meets the minimum' then screen_application(ap.id, true, null, p_why) when p_do = 'Doesn''t meet the minimum' then screen_application(ap.id, false, null, p_why) else move_application(ap.id, p_do, p_why) end;
    if (r ->> 'allowed')::boolean then done := done + 1; else k := r ->> 'reason'; why := why || jsonb_build_object(k, coalesce((why ->> k)::int, 0) + 1); end if;
  end loop;
  select string_agg(format('%s stayed: %s', v, key), ' ' order by v::int desc) into say from jsonb_each_text(why) z(key, v);
  perform write_audit('people.applicants.change', 'Allowed', format('%s, %s: %s of %s', p_posting, p_do, done, n));
  return a || jsonb_build_object('done', done, 'left', n - done, 'say', concat_ws(' ', _n_words(done, 'applicant', 'applicants') || ' changed.', case when there > 0 then format('%s that way already.', _n_words(there, 'was', 'were')) end, say, case when seen < n then 'That was the first 500. Do it again for the rest.' end));
end $$;
create function approve_loaded_postings(p_load uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; j record; r jsonb; done int := 0; left_ int := 0; why text; by_ uuid;
begin
  select requested_by into by_ from job_postings where org_id = current_org() and file = p_load and status = 'Pending approval' limit 1;
  if by_ is null then return jsonb_build_object('allowed', false, 'reason', 'Nothing in that file is waiting.'); end if;
  a := authorize('people.posting.approve', 'human_resources', null, array[by_]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  for j in select id from job_postings where org_id = current_org() and file = p_load and status = 'Pending approval' order by job_no limit 500 loop
    r := approve_posting(j.id); if (r ->> 'allowed')::boolean then done := done + 1; else left_ := left_ + 1; why := r ->> 'reason'; end if;
  end loop;
  return a || jsonb_build_object('done', done, 'say', _n_words(done, 'job', 'jobs') || ' posted.' || case when left_ > 0 then format(' %s left: %s', left_, why) else '' end);
end $$;

-- ---------------------------------------------------------------- the Hiring desk
create function _gc_days(n numeric) returns text language sql immutable set search_path = public as $$ select _n_words(round(n)::bigint, 'day', 'days') $$;
create function _request_facts(r position_requests) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_array(jsonb_build_array('Why', r.why), jsonb_build_array('Share of a full job', trim_scale(r.fte)::text), jsonb_build_array('Pay grade', r.pay_grade), jsonb_build_array('Needed by', _gc_day(r.needed_by)), jsonb_build_array('Asked for by', concat_ws(', ', _time_name(r.requested_by), _gc_day((r.requested_at at time zone _tz())::date))),
    jsonb_build_array('A year', case when r.cost is not null then _sc_money(r.cost) || ' at the middle of the pay grade, before benefits' end), jsonb_build_array('Account', (select concat_ws(' ', key, name) from records where id = r.account)), jsonb_build_array('Business office', concat_ws(', ', _time_name(r.funded_by), _gc_day((r.funded_at at time zone _tz())::date), r.fund_note)), jsonb_build_array('Answer', r.decided_why), jsonb_build_array('Position numbers', array_to_string(r.codes, ', '))) $$;
create function people_hiring_desk_screen(p_args jsonb) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare j job_postings; may boolean := _hr_at_least(2); mgr boolean := _hr_at_least(3); me uuid := current_person_id(); q text := nullif(lower(trim(coalesce(p_args ->> 'q', ''))), ''); ref text := p_args ->> 'ref'; st text; fl text; cnt jsonb; n int; today date := _gov_today(); t record; again int := hr_setting_int('hr_registry_recheck_days', 0); due_ jsonb;
begin
  if not _hr_sees() then return null; end if;
  if ref is not null then
    select * into j from job_postings where id::text = split_part(ref, '|', 1) and org_id = current_org(); if j.id is null then return null; end if;
    select coalesce(jsonb_object_agg(status, c), '{}') into cnt from (select status, count(*) c from applications where posting = j.id group by status) z;
    st := nullif(split_part(ref, '|', 2), ''); fl := nullif(split_part(ref, '|', 3), '');
    st := coalesce(st, (select x from unnest(array['Submitted', 'HR screening', 'Manager review', 'Interview', 'References', 'Recommended', 'Offer', 'Hired', 'Not selected', 'Withdrawn']) with ordinality z(x, o) where cnt ? x order by o limit 1), 'Submitted');
    select count(*) into n from _applicants(j.id, st, fl);
    return jsonb_build_object('title', j.title, 'intro', concat_ws(' · ', j.job_no, (select name from records where id = j.campus), lower(j.status), 'posted ' || _gc_day((j.approved_at at time zone _tz())::date)), 'private', true, 'back', jsonb_build_object('screen', 'Hiring desk', 'label', 'All jobs'),
      'tiles', (select jsonb_agg(_gc_tile(x, _sc_int((cnt ->> x)::int), null, null, jsonb_build_object('screen', 'Hiring desk', 'ref', j.id || '|' || x)) order by o) from unnest(array['Submitted', 'HR screening', 'Manager review', 'Interview', 'References', 'Recommended', 'Offer', 'Hired', 'Not selected', 'Withdrawn']) with ordinality z(x, o) where cnt ? x),
      'pick', case when cnt <> '{}' then jsonb_build_object('label', 'Show', 'ref', concat_ws('|', j.id, st, coalesce(fl, '')), 'options', (select jsonb_agg(jsonb_build_object('value', concat_ws('|', j.id, st, k), 'label', format('%s (%s)', l, (select count(*) from _applicants(j.id, st, nullif(k, ''))))) order by o) from (values (1, '', 'Everyone in ' || st), (2, 'unread', 'Not screened yet'), (3, 'meets', 'Meets the minimum'), (4, 'short', 'Doesn''t meet the minimum'), (5, 'no', 'Said no to a must-have'), (6, 'yes', 'No must-have missed'), (7, 'ours', 'Works here now')) z(o, k, l))) end,
      'search', case when cnt <> '{}' then jsonb_build_object('prompt', 'Find an applicant by name or number', 'q', p_args ->> 'q') end,
      'actions', case when may and n > 0 and q is null and st not in ('Offer', 'Hired', 'Withdrawn', 'Not selected') then jsonb_build_array(_gc_a('all', case when n = 1 then 'Change this one' else 'Change all ' || n end, 'change_applicants', jsonb_build_object('p_posting', j.id, 'p_stage', st, 'p_filter', coalesce(fl, ''), 'p_seen', n),
          jsonb_build_array(_gc_f('p_do', 'What to do', 'choice', true, null, jsonb_build_object('options', (select jsonb_agg(jsonb_build_object('value', v, 'label', l) order by o) from (values (1, 'Meets the minimum', 'Mark: meets the minimum'), (2, 'Doesn''t meet the minimum', 'Mark: doesn''t meet the minimum'), (3, 'HR screening', 'Move to HR screening'), (4, 'Manager review', 'Send to the hiring manager'), (5, 'Interview', 'Move to interviews'), (6, 'References', 'Move to references'), (7, 'Not selected', 'Close: not selected')) z(o, v, l) where v <> st))), _gc_f('p_why', 'Why, or a note', 'text', false, null, '{"help":"Needed to close them. Candidates don''t see it."}')),
          jsonb_build_object('title', format('%s in %s', _n_words(n, 'applicant', 'applicants'), st), 'confirm', format('Do this for %s? {=p_do}. Anyone whose status changes on their own page gets an email.', _n_words(n, 'applicant', 'applicants')), 'done', '{say}', 'style', 'primary'))) else '[]'::jsonb end,
      'empty', 'Nobody has applied yet.', 'sections', jsonb_build_array(_gc_sec(case when q is not null then 'Applicants who match' else st end, (select jsonb_agg(_gc_row(jsonb_build_object('id', x.id, 'title', x.snapshot ->> 'full_name', 'detail', concat_ws(' · ', x.app_no, case when q is not null then x.status end, _n_words(nullif(x.snapshot ->> 'years_experience', '')::numeric::bigint, 'year', 'years') || ' of experience', x.snapshot ->> 'certifications', 'Applied ' || _gc_day((x.submitted_at at time zone _tz())::date)),
            'status', case when x.offer_waiting is not null then 'Offer waiting' when x.knockout then 'Said no to a must-have' when x.meets_minimum then 'Meets the minimum' when x.meets_minimum = false then 'Below the minimum' end, 'tone', case when x.meets_minimum and not x.knockout then 'ok' when x.knockout or x.meets_minimum = false or x.offer_waiting is not null then 'warn' end, 'value', case when x.rating is not null then x.rating || ' of 5' end,
            'facts', jsonb_build_array(jsonb_build_array('Now', x.snapshot ->> 'headline'), jsonb_build_array('Email', x.snapshot ->> 'email'), jsonb_build_array('Phone', x.snapshot ->> 'phone'), jsonb_build_array('Lives in', concat_ws(', ', x.snapshot ->> 'city', x.snapshot ->> 'state')), jsonb_build_array('Works here now', case when x.internal then 'Yes' end), jsonb_build_array('Why closed', x.decision_note)),
            'lines', (select jsonb_agg(jsonb_build_object('title', coalesce(k ->> 'q', 'Question'), 'detail', x.answers ->> (k ->> 'id'))) from jsonb_array_elements(j.questions) k where x.answers ? (k ->> 'id')),
            'actions', case when may and x.status not in ('Offer', 'Hired', 'Withdrawn') then jsonb_build_array(_gc_a('min', 'Screen', 'screen_application', jsonb_build_object('p_id', x.id), jsonb_build_array(_gc_f('p_meets', 'Meets the minimum?', 'yesno', false, case x.meets_minimum when true then 'Yes' when false then 'No' end, '{"as":"bool"}'), _gc_f('p_rating', 'Rating, 1 to 5', 'number', false, x.rating::text, '{"as":"int"}'), _gc_f('p_note', 'Note', 'text')), '{"done":"Saved."}'),
              _gc_a('move', 'Move', 'move_application', jsonb_build_object('p_id', x.id), jsonb_build_array(_gc_f('p_status', 'To', 'choice', true, null, jsonb_build_object('options', _gc_words(array['HR screening', 'Manager review', 'Interview', 'References', 'Recommended', 'Not selected']))), _gc_f('p_note', 'Why, or a note', 'text')), '{"done":"Moved."}')) end)) order by x.submitted_at, x.id)
          from (select * from _applicants(j.id, case when q is null then st end, fl, q) order by submitted_at, id limit 100) x), case when q is not null then 'Nobody matches that.' else 'Nobody here.' end, jsonb_build_object('footer', case when q is null and n > 100 then format('The first 100 of %s. A change to all of them reaches every one.', _sc_int(n)) end))));
  end if;
  if again > 0 then
    select jsonb_agg(_gc_row(jsonb_build_object('id', z.person, 'title', z.full_name, 'detail', concat_ws(' · ', z.title, case when z.last_ is null then 'Never checked here' else 'Last checked ' || _gc_day(z.last_) end), 'actions', case when may and z.person <> me then jsonb_build_array(_gc_a('chk', 'Record a check', 'record_registry_check', jsonb_build_object('p_person', z.person), jsonb_build_array(_gc_f('p_checked_on', 'Day', 'date', true, today::text), _gc_f('p_result', 'The registry says', 'choice', true, null, jsonb_build_object('options', _gc_words(array['Not listed', 'Listed'])))), '{"done":"Saved."}')) end)) order by z.last_ nulls first, z.full_name) into due_
      from (select h.person, p.full_name, p.title, max(r.checked_on) last_ from hr_employees h join people p on p.id = h.person left join registry_checks r on r.person = h.person where h.org_id = current_org() and h.status <> 'Terminated' group by h.person, p.full_name, p.title having max(r.checked_on) is null or max(r.checked_on) < today - again order by max(r.checked_on) nulls first, p.full_name limit 100) z;
  end if;
  select (select count(*) from job_postings where org_id = current_org() and status = 'Open') jobs, (select count(*) from positions where org_id = current_org() and status = 'Vacant') vacant, (select count(*) from applications a join job_postings x on x.id = a.posting and x.status in ('Open', 'Closed') where a.org_id = current_org() and a.status in ('Submitted', 'HR screening')) unread,
    (select avg(x.closed_at::date - x.approved_at::date) from job_postings x where x.org_id = current_org() and x.status = 'Filled' and x.approved_at is not null and x.closed_at >= today - 365) fill into t;
  return jsonb_build_object('intro', 'Every open job, how long it has been open, and what is waiting on Human Resources.', 'private', true, 'search', jsonb_build_object('prompt', 'Find a job by title, number or campus', 'q', p_args ->> 'q'),
    'tiles', jsonb_build_array(_gc_tile('Open jobs', _sc_int(t.jobs)), _gc_tile('Vacant positions', _sc_int(t.vacant)), _gc_tile('Applicants to screen', _sc_int(t.unread), case when t.unread > 0 then 'warn' end), _gc_tile('Days to fill a job', coalesce(_sc_int(t.fill), 'Not known'), null, 'Posted to filled, last 12 months')),
    'actions', case when mgr then coalesce((select jsonb_agg(_gc_a('file-' || z.file, format('Post the %s from your file', _n_words(z.n, 'job', 'jobs')), 'approve_loaded_postings', jsonb_build_object('p_load', z.file), '[]', '{"confirm":"Post every job from this file that is ready? They go on your job page.","done":"{say}"}')) from (select file, count(*) n, (array_agg(requested_by))[1] by_ from job_postings where org_id = current_org() and file is not null and status = 'Pending approval' group by file limit 3) z where z.by_ is distinct from me), '[]') else '[]'::jsonb end,
    'sections', case when q is null then coalesce((select jsonb_build_array(_gc_sec('Offers a second person approves', jsonb_agg(_gc_row(jsonb_build_object('id', a.id, 'title', a.snapshot ->> 'full_name', 'value', to_char((a.offer_waiting ->> 'salary')::numeric, 'FM$999,999,990.00'), 'detail', concat_ws(' · ', x.title, 'Posted at ' || concat_ws(' to ', to_char(x.salary_min, 'FM$999,999,990.00'), to_char(x.salary_max, 'FM$999,999,990.00')), 'Offered by ' || _time_name((a.offer_waiting ->> 'made_by')::uuid)), 'facts', jsonb_build_array(jsonb_build_array('Why', a.offer_waiting ->> 'why'), jsonb_build_array('Starts', _gc_day((a.offer_waiting ->> 'start')::date))),
            'actions', case when mgr and (a.offer_waiting ->> 'made_by')::uuid is distinct from me and a.person is distinct from me then jsonb_build_array(_gc_a('ok', 'Approve and send', 'answer_offer_request', jsonb_build_object('p_id', a.id, 'p_ok', true), '[]', '{"confirm":"Send this offer to the candidate?","done":"Sent."}'), _gc_a('no', 'Don''t approve', 'answer_offer_request', jsonb_build_object('p_id', a.id, 'p_ok', false), jsonb_build_array(_gc_f('p_why', 'Why', 'text', true)), '{"done":"Saved.","style":"destructive"}')) end)) order by a.updated_at))) from applications a join job_postings x on x.id = a.posting where a.org_id = current_org() and a.offer_waiting is not null having count(*) > 0), '[]')
       || coalesce((select jsonb_build_array(_gc_sec('New positions asked for', jsonb_agg(_gc_row(jsonb_build_object('id', r.id, 'title', case when r.how_many > 1 then r.how_many || ' of ' else '' end || r.title, 'value', _sc_money(r.cost), 'detail', concat_ws(' · ', (select name from records where id = r.campus), 'Asked ' || _gc_day((r.requested_at at time zone _tz())::date)), 'status', r.status, 'tone', 'warn', 'facts', _request_facts(r),
            'actions', case when mgr and r.status = 'Waiting on Human Resources' and r.requested_by <> me then jsonb_build_array(_gc_a('ok', 'Approve it', 'decide_position', jsonb_build_object('p_id', r.id, 'p_ok', true), jsonb_build_array(_gc_f('p_code', 'Position number', 'text', true, null, jsonb_strip_nulls(jsonb_build_object('help', case when r.how_many > 1 then 'Each one gets this number and -01, -02 and so on.' end)))), '{"done":"{say}"}'), _gc_a('no', 'Don''t approve it', 'decide_position', jsonb_build_object('p_id', r.id, 'p_ok', false), jsonb_build_array(_gc_f('p_why', 'Why', 'text', true)), '{"done":"Saved.","style":"destructive"}')) end)) order by r.requested_at))) from (select * from position_requests where org_id = current_org() and status like 'Waiting%' order by requested_at limit 100) r having count(*) > 0), '[]') else '[]'::jsonb end
      || jsonb_build_array(_gc_sec(case when q is null then 'Open jobs, longest first' else 'Jobs that match' end, (select jsonb_agg(_gc_row(jsonb_build_object('id', x.id, 'title', x.title, 'detail', concat_ws(' · ', x.job_no, x.place, case when x.status = 'Open' then 'Open ' || _gc_days(today - x.opens_on) end, 'Closes ' || _gc_day(x.closes_on)), 'value', _n_words(x.n, 'applicant', 'applicants'), 'status', case when x.status <> 'Open' then x.status when x.w > 0 then x.w || ' to screen' when x.n = 0 then 'Nobody yet' end, 'tone', case when x.status = 'Open' then 'warn' end, 'open', jsonb_build_object('screen', 'Hiring desk', 'ref', x.id))) order by x.opens_on, x.job_no)
          from (select z.*, r.name place, (select count(*) from applications a where a.posting = z.id) n, (select count(*) from applications a where a.posting = z.id and a.status in ('Submitted', 'HR screening')) w from job_postings z left join records r on r.id = z.campus where z.org_id = current_org() and case when q is null then z.status = 'Open' else lower(z.title) like '%' || replace(replace(replace(q, '\', '\\'), '%', '\%'), '_', '\_') || '%' or lower(z.job_no) = q or lower(z.old_number) = q or lower(r.name) like '%' || replace(replace(replace(q, '\', '\\'), '%', '\%'), '_', '\_') || '%' end order by z.opens_on, z.job_no limit 100) x), case when q is null then 'No job is open.' else 'No job matches that.' end))
      || case when q is null then jsonb_build_array(_gc_sec('Vacant and not posted', (select jsonb_agg(_gc_row(jsonb_build_object('id', x.id, 'title', x.title, 'detail', concat_ws(' · ', x.code, x.place), 'value', _gc_days(today - x.since))) order by x.since, x.code) from (select p.id, p.title, p.code, r.name place, coalesce((select max(z.ends) from position_assignments z where z.position = p.id), (p.created_at at time zone _tz())::date) since from positions p left join records r on r.id = p.campus where p.org_id = current_org() and p.status = 'Vacant' and not exists (select 1 from job_postings k where k.position = p.id and k.status in ('Draft', 'Pending approval', 'Open')) order by 5, 3 limit 50) x), 'Every vacant position is posted.'),
          _gc_sec('How long jobs take to fill', (select jsonb_agg(_gc_row(jsonb_build_object('id', x.category, 'title', x.category, 'value', _gc_days(x.d), 'detail', concat_ws(' · ', _n_words(x.n, 'job filled', 'jobs filled'), trim_scale(round(x.a, 1)) || ' applicants each'))) order by x.d desc) from (select z.category, count(*) n, avg(z.closed_at::date - z.approved_at::date) d, avg((select count(*) from applications a where a.posting = z.id)) a from job_postings z where z.org_id = current_org() and z.status = 'Filled' and z.approved_at is not null and z.closed_at >= today - 365 group by z.category) x), 'No job was filled here in the last 12 months.', '{"footer":"From the day it was posted to the day it was filled, over the last 12 months."}'))
          || case when again > 0 then jsonb_build_array(_gc_sec('Registry checks due again', due_, 'Everyone has been checked.', jsonb_build_object('footer', format('Your district checks each employee again every %s days.', again)))) else '[]'::jsonb end else '[]'::jsonb end);
end $$;

-- ---------------------------------------------------------------- for the business office: what needs money
create function people_positions_to_fund_screen(p_args jsonb) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); may boolean := check_authority(me, 'people.position.fund', dept_for('accounts_payable')) is null; f jsonb;
begin
  if not (may or reads_all() or _hr_sees()) then return null; end if;
  f := jsonb_build_array(_gc_f('p_account', 'Account that pays', 'text', false, null, '{"help":"The full account code. Leave it empty to keep the one on file."}'), _gc_f('p_note', 'Note'));
  return jsonb_build_object('intro', 'New positions and job postings that wait for you to say the money is there.', 'note', case when not _budget_check_on() then 'Your district doesn''t use this step. Human Resources can turn it on in Settings.' end,
    'tiles', jsonb_build_array(_gc_tile('New positions', (select count(*) from position_requests where org_id = current_org() and status = 'Waiting on the business office')::text), _gc_tile('Job postings', (select count(*) from job_postings where org_id = current_org() and status = 'Pending approval' and budget_ok_by is null and _budget_check_on())::text)), 'actions', '[]'::jsonb,
    'sections', jsonb_build_array(_gc_sec('New positions', (select jsonb_agg(_gc_row(jsonb_build_object('id', r.id, 'title', case when r.how_many > 1 then r.how_many || ' of ' else '' end || r.title, 'value', _sc_money(r.cost), 'detail', concat_ws(' · ', (select name from records where id = r.campus), case when r.account is not null then 'Left in the account: ' || _sc_money(budget_available(r.account)) end), 'facts', _request_facts(r),
          'actions', case when may and r.requested_by <> me then jsonb_build_array(_gc_a('ok', 'The money is there', 'fund_position', jsonb_build_object('p_id', r.id, 'p_ok', true), f, '{"done":"Sent to Human Resources."}'), _gc_a('no', 'No money for it', 'fund_position', jsonb_build_object('p_id', r.id, 'p_ok', false), jsonb_build_array(_gc_f('p_note', 'Why', 'text', true)), '{"done":"Saved.","style":"destructive"}')) end)) order by r.requested_at) from (select * from position_requests where org_id = current_org() and status = 'Waiting on the business office' order by requested_at limit 100) r), 'None waiting.'),
      _gc_sec('Job postings', (select jsonb_agg(_gc_row(jsonb_build_object('id', x.id, 'title', x.title, 'detail', concat_ws(' · ', x.job_no, (select name from records where id = x.campus), coalesce(p.code, 'Not tied to a position'), case when p.account is not null then 'Left in the account: ' || _sc_money(budget_available(p.account)) end), 'value', concat_ws(' to ', _sc_money(x.salary_min), _sc_money(x.salary_max)),
          'actions', case when may and x.requested_by is distinct from me then jsonb_build_array(_gc_a('ok', 'The money is there', 'fund_position', jsonb_build_object('p_id', x.id, 'p_ok', true), jsonb_build_array(_gc_f('p_note', 'Note')), '{"done":"Sent to Human Resources."}'), _gc_a('no', 'No money for it', 'fund_position', jsonb_build_object('p_id', x.id, 'p_ok', false), jsonb_build_array(_gc_f('p_note', 'Why', 'text', true)), '{"done":"Sent back as a draft.","style":"destructive"}')) end)) order by x.job_no) from (select * from job_postings where org_id = current_org() and status = 'Pending approval' and budget_ok_by is null and _budget_check_on() order by job_no limit 100) x left join positions p on p.id = x.position), 'None waiting.')));
end $$;

-- ---------------------------------------------------------------- from the old system
create function people_open_posting_row(p_args jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare r jsonb; boss uuid; pos text := _cell(p_args, 'position_code'); id_ uuid; c text;
begin
  select id into id_ from job_postings where org_id = current_org() and old_number = _cell(p_args, 'old_number');
  if id_ is not null and (select status from job_postings where id = id_) not in ('Draft', 'Pending approval') then return jsonb_build_object('allowed', true, 'said', _cell(p_args, 'old_number') || ' is already posted; nothing changed'); end if;
  if _cell(p_args, 'hiring_manager_id') is not null then select id into boss from people where employee_id = _cell(p_args, 'hiring_manager_id') and active; if boss is null then return jsonb_build_object('allowed', false, 'reason', format('No active employee has the ID %s.', _cell(p_args, 'hiring_manager_id'))); end if; end if;
  if _cell(p_args, 'campus') is not null then select id::text into c from records where org_id = current_org() and kind = 'location' and (key = _cell(p_args, 'campus') or lower(name) = lower(_cell(p_args, 'campus'))) limit 1; if c is null then return jsonb_build_object('allowed', false, 'reason', format('No campus or location %s.', _cell(p_args, 'campus'))); end if; end if;
  r := save_posting(id_, jsonb_strip_nulls(jsonb_build_object('title', _cell(p_args, 'title'), 'category', _cell(p_args, 'category'), 'position_code', pos, 'pool', pos is null, 'campus', c, 'openings', _cell(p_args, 'openings'), 'salary_min', _cell(p_args, 'salary_min'), 'salary_max', _cell(p_args, 'salary_max'), 'opens_on', _cell(p_args, 'opens_on'), 'closes_on', _cell(p_args, 'closes_on'), 'hiring_manager', boss, 'summary', _cell(p_args, 'summary'), 'qualifications', _cell(p_args, 'qualifications'), 'visibility', _cell(p_args, 'who_can_apply'))));
  if not (r ->> 'allowed')::boolean then return r; end if;
  update job_postings set old_number = _cell(p_args, 'old_number'), file = nullif(current_setting('k12.load', true), '')::uuid, status = 'Pending approval', requested_by = current_person_id() where id = (r ->> 'id')::uuid;   -- a second person posts the whole file at once
  return r || jsonb_build_object('said', _cell(p_args, 'title') || ', waiting for a second person to post it');
end $$;
-- Applicants keep the stage they had. Nobody is emailed, and nobody gets a sign-in from this.
create function people_past_applicant_row(p_args jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('people.application.screen', 'human_resources'); j uuid; st text := coalesce(_cell(p_args, 'status'), 'Not selected'); em text := lower(_cell(p_args, 'email')); who uuid;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select id into j from job_postings where org_id = current_org() and (old_number = _cell(p_args, 'job') or job_no = _cell(p_args, 'job')) limit 1;
  if j is null then return jsonb_build_object('allowed', false, 'reason', format('No job has the number %s. Load open jobs first.', _cell(p_args, 'job'))); end if;
  if st not in ('Submitted', 'HR screening', 'Manager review', 'Interview', 'References', 'Not selected', 'Withdrawn') then return jsonb_build_object('allowed', false, 'reason', 'Status is Submitted, HR screening, Manager review, Interview, References, Not selected or Withdrawn.'); end if;
  if em is not null and em !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$' then return jsonb_build_object('allowed', false, 'reason', 'That email isn''t complete.'); end if;
  select id into who from people where org_id = current_org() and lower(email) = em and active and level between 1 and 5 limit 1;
  insert into applications (app_no, posting, internal, person, snapshot, status, submitted_at, decision_note)
    values ('P-' || left(md5(j::text || coalesce(em, lower(_cell(p_args, 'name')))), 10), j, who is not null, who, jsonb_strip_nulls(jsonb_build_object('full_name', _cell(p_args, 'name'), 'email', em, 'phone', _cell(p_args, 'phone'), 'certifications', _cell(p_args, 'certifications'), 'years_experience', _cell(p_args, 'years')::numeric)), st, coalesce(_cell(p_args, 'applied_on')::date, _gov_today()) + time '12:00', case when st = 'Not selected' then coalesce(_cell(p_args, 'note'), 'Closed in the old system') end)
    on conflict (org_id, app_no) do update set snapshot = applications.snapshot || excluded.snapshot, status = excluded.status, submitted_at = excluded.submitted_at, updated_at = now() where applications.candidate is null and not exists (select 1 from application_events v where v.application = applications.id);
  return jsonb_build_object('allowed', true, 'said', _cell(p_args, 'name'));
end $$;
select _register_provider('screen', 'people.hiring_desk', 'people', 'people_hiring_desk_screen(jsonb)', 'hr/Hiring desk');
select _register_provider('screen', 'people.positions_to_fund', 'people', 'people_positions_to_fund_screen(jsonb)', 'business_office/Positions to fund');
select _register_provider('import_row', 'people.open_postings', 'people', 'people_open_posting_row(jsonb)', 'open_postings');
select _register_provider('import_row', 'people.past_applicants', 'people', 'people_past_applicant_row(jsonb)', 'past_applicants');
revoke all on function _offer_waiting_ends(), _budget_ok_ends(), _budget_check_on(), _position_cost(text, numeric, text), _leads_people(uuid), _send_offer(uuid, jsonb), _applicants(uuid, text, text, text), _gc_days(numeric), _request_facts(position_requests), people_hiring_desk_screen(jsonb), people_positions_to_fund_screen(jsonb), people_open_posting_row(jsonb), people_past_applicant_row(jsonb) from public, anon, authenticated;
select _hand_functions_to_app();
