-- 0462: A sign-in for contractors, and what they pay their subcontractors (the gap plan of 2026-12-22, merge 3a).
--
-- Off until the district turns it on (contractor_portal) and enters its own terms (contractor_terms). Construction invites
-- one person, by email, to one contract, with a last day. That person signs in at the district's own address with a code sent
-- to that email, reads the terms and accepts them, and then sees that contract and nothing else: its pay applications, its
-- questions, its submittals, its firm's daily reports, its site items, shared drawings and shared meeting notes. Access ends on
-- the last day, when Construction ends it, or when the work is accepted.
--
-- Nothing a contractor sends skips a check. A pay application goes through submit_pay_app's own rules and waits for a
-- construction manager; an item a contractor marks fixed waits for the district to close it. The screens are described once
-- (0450) and drawn by the district's portal page. A contractor has no phone app: their work is on the website.

insert into settings (org_id, key, value, basis, category, label, value_type, owner)
select o.id, k, v::jsonb, b, 'Capital Projects', l, t, 'department:capital' from organizations o cross join (values
  ('contractor_portal', 'false', 'Off until you turn it on. Contractors you invite can then sign in, to their own contract only. Have your attorney read the terms first.', 'Let contractors sign in', 'boolean'),
  ('contractor_terms', '""', 'What each invited person reads and accepts before they see anything. Have your attorney write it: who may use the sign-in, what they may send, and how long you keep it.', 'Terms for contractors who sign in', 'text')) z(k, v, b, l, t) on conflict do nothing;
insert into authority_rules (org_id, action, role_min, note) select o.id, x.a, 'Manager', x.n from organizations o cross join (values ('capital.contractor.access', 'Invite a contractor to their contract, or end their access')) x(a, n)
 where not exists (select 1 from authority_rules r where r.org_id = o.id and r.action = x.a);

create table contractor_people (
  id uuid primary key default gen_random_uuid(), cc text not null references construction_contracts(id) deferrable, email text not null check (email = lower(email)), name text not null, ends_on date not null,
  auth_user_id uuid, first_in timestamptz, terms_hash text, terms_at timestamptz, invited_by uuid references people(id) deferrable, invited_at timestamptz not null default now(), ended_by uuid references people(id) deferrable, ended_at timestamptz
);
select _org_table('contractor_people');
create unique index contractor_people_once on contractor_people (org_id, cc, email) where ended_at is null;
create index on contractor_people (auth_user_id);
create table contractor_uploads (path text not null, person uuid not null references contractor_people(id) on delete cascade, at timestamptz not null default now(), filed boolean not null default false);
select _org_table('contractor_uploads');
alter table contractor_uploads add primary key (org_id, path, person);
create table sub_payments (
  id uuid primary key default gen_random_uuid(), cc text not null references construction_contracts(id) deferrable, month date not null check (extract(day from month) = 1), firm text not null, small_business boolean not null default false, certificate text, work text, amount numeric(16,2) not null check (amount >= 0),
  reported_by uuid references people(id) deferrable, reported_by_contact uuid, reported_at timestamptz not null default now()
);
select _org_table('sub_payments');
alter table sub_payments add constraint sub_payments_once unique (org_id, cc, month, firm);
select _legal_hold_guard_on(t) from unnest(array['contractor_people', 'contractor_uploads', 'sub_payments']::regclass[]) t;
do $$ declare t text; begin
  foreach t in array array['contractor_people', 'sub_payments'] loop
    execute format('create policy site_read on %I for select to authenticated using ((select current_level()) between 1 and 5 and (select app_staff(''projects'', ''business_office'')))', t);
    execute format('create policy superintendent_reads on %I for select to authenticated using ((select reads_all()))', t);
    execute format('grant select on %I to authenticated', t);
  end loop;
end $$;
alter table pay_apps add column submitted_by_contact uuid;

-- submit_pay_app and pay_app_form keep every rule they have; what checks who is asking moves in front of them, so a contractor's
-- pay application is held to the same rules as one Construction enters.
do $do$
declare def text := pg_get_functiondef('submit_pay_app(text,date,jsonb)'::regprocedure); gate text := $s$  if not capital_staff() then return refuse('capital.pay_app.submit', 'Only Construction staff enter pay applications.', p_cc); end if;
$s$; ins text := $s$retainage_to_date, previous_due, amount_due, submitted_by)$s$; vals text := $s$prev, due, current_person_id())$s$;
begin
  if position(gate in def) = 0 or position(ins in def) = 0 or position(vals in def) = 0 then raise exception '0462: submit_pay_app is not the function this migration expects'; end if;
  def := replace(replace(replace(def, gate, ''), ins, $s$retainage_to_date, previous_due, amount_due, submitted_by, submitted_by_contact)$s$), vals, $s$prev, due, p_person, p_contact)$s$);
  execute replace(def, 'public.submit_pay_app(p_cc text, p_period_to date, p_lines jsonb)', 'public._submit_pay_app(p_cc text, p_period_to date, p_lines jsonb, p_person uuid, p_contact uuid)');
  def := pg_get_functiondef('pay_app_form(text)'::regprocedure); gate := $s$  if not capital_staff() then
    return jsonb_build_object('allowed', false, 'reason', 'Only Construction staff enter pay applications.');
  end if;
$s$;
  if position(gate in def) = 0 then raise exception '0462: pay_app_form is not the function this migration expects'; end if;
  execute replace(replace(def, gate, ''), 'public.pay_app_form(p_cc text)', 'public._pay_app_form(p_cc text)');
end $do$;
create or replace function submit_pay_app(p_cc text, p_period_to date, p_lines jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
begin
  if not capital_staff() then return refuse('capital.pay_app.submit', 'Only Construction staff enter pay applications.', p_cc); end if;
  return _submit_pay_app(p_cc, p_period_to, p_lines, current_person_id(), null);
end $$;
create or replace function pay_app_form(p_cc text) returns jsonb language plpgsql stable security definer set search_path = public as $$
begin
  if not capital_staff() then return jsonb_build_object('allowed', false, 'reason', 'Only Construction staff enter pay applications.'); end if;
  return _pay_app_form(p_cc);
end $$;

-- ---------------------------------------------------------------- what Construction does
create function _contractor_open() returns boolean language sql stable security definer set search_path = public as $$
  select coalesce((_setting('contractor_portal') #>> '{}')::boolean, false) and length(coalesce(_setting('contractor_terms') #>> '{}', '')) >= 40 and exists (select 1 from org_stacks where org_id = current_org() and stack_id = 'capital') $$;
create function _contractor_hash() returns text language sql stable security definer set search_path = public, extensions as $$ select encode(digest(coalesce(_setting('contractor_terms') #>> '{}', ''), 'sha256'), 'hex') $$;
create function _contractor_live(c contractor_people) returns boolean language sql stable security definer set search_path = public as $$
  select c.ended_at is null and c.ends_on >= _gov_today() and exists (select 1 from construction_contracts x where x.id = c.cc and x.org_id = c.org_id and x.status not in ('Final accepted', 'Closed')) $$;
create function _contractor_invite_mail(c contractor_people) returns void language plpgsql security definer set search_path = public as $$
declare d text := _district_display(); pj text;
begin
  select p.name into pj from construction_contracts x join capital_projects p on p.id = x.project where x.id = c.cc;
  perform _queue_email('contractor_invite', null, c.email, c.name, format('Your sign-in for %s', pj), format(E'Hello %s,\n\n%s has opened a sign-in for you, for your firm''s contract on %s. You can send pay applications, questions, submittals and daily reports there, and see where each one stands.\n\nSign in with this email address. A code comes to it each time. Your access lasts through %s.', split_part(c.name, ' ', 1), d, pj, _gc_day(c.ends_on)), _portal_link('contractor'), 'Open the contractor sign-in');
end $$;
create function invite_contractor(p_cc text, p_name text, p_email text, p_ends_on date) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('capital.contractor.access', dept_for('capital')); em text := lower(trim(coalesce(p_email, ''))); c construction_contracts; k contractor_people;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if not _contractor_open() then return refuse('capital.contractor.access', 'Contractor sign-in is off. Turn it on in Settings, with your district''s own terms.', p_cc); end if;
  select * into c from construction_contracts where org_id = current_org() and id = p_cc;
  if c.id is null or c.status in ('Final accepted', 'Closed') then return refuse('capital.contractor.access', 'That contract is not open.', p_cc); end if;
  if length(trim(coalesce(p_name, ''))) < 3 or em !~ '^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$' then return refuse('capital.contractor.access', 'Enter the person''s name and their own email address.', p_cc); end if;
  if exists (select 1 from people where org_id = current_org() and lower(email) = em and active) then return refuse('capital.contractor.access', 'That is a district employee''s address. An employee uses their own sign-in.', p_cc); end if;
  if p_ends_on is null or p_ends_on < _gov_today() or p_ends_on > _gov_today() + 1100 then return refuse('capital.contractor.access', 'Give a last day, within three years.', p_cc); end if;
  if exists (select 1 from contractor_people where org_id = current_org() and cc = p_cc and email = em and ended_at is null) then return refuse('capital.contractor.access', 'That person already has access to this contract. Change their last day instead.', p_cc); end if;
  insert into contractor_people (cc, email, name, ends_on, invited_by) values (p_cc, em, trim(p_name), p_ends_on, current_person_id()) returning * into k;
  perform _contractor_invite_mail(k);
  perform write_audit('capital.contractor.access', 'Allowed', format('%s invited to %s through %s', k.name, p_cc, p_ends_on));
  return a || jsonb_build_object('id', k.id);
end $$;
create function change_contractor_access(p_id uuid, p_ends_on date default null, p_end boolean default false) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('capital.contractor.access', dept_for('capital')); k contractor_people;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into k from contractor_people where org_id = current_org() and id = p_id;
  if k.id is null or k.ended_at is not null then return refuse('capital.contractor.access', 'That access has already ended.', p_id::text); end if;
  if p_end then update contractor_people set ended_at = now(), ended_by = current_person_id() where id = p_id;
  else
    if p_ends_on is null or p_ends_on < _gov_today() or p_ends_on > _gov_today() + 1100 then return refuse('capital.contractor.access', 'Give a last day, within three years.', p_id::text); end if;
    update contractor_people set ends_on = p_ends_on where id = p_id;
  end if;
  perform write_audit('capital.contractor.access', 'Allowed', format('%s on %s: %s', k.name, k.cc, case when p_end then 'ended' else 'last day ' || p_ends_on end));
  return a;
end $$;
create function resend_contractor_invite(p_id uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('capital.contractor.access', dept_for('capital')); k contractor_people;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into k from contractor_people where org_id = current_org() and id = p_id;
  if k.id is null or not _contractor_live(k) then return refuse('capital.contractor.access', 'That access has already ended.', p_id::text); end if;
  if exists (select 1 from email_outbox where org_id = current_org() and kind = 'contractor_invite' and to_email = k.email and created_at > now() - interval '10 minutes') then return jsonb_build_object('allowed', false, 'reason', 'One just went out. Wait ten minutes.'); end if;
  perform _contractor_invite_mail(k);
  return a;
end $$;
create function _save_sub_payment(p_cc text, p_month date, p_firm text, p_amount numeric, p_small boolean, p_certificate text, p_work text, p_person uuid, p_contact uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare m date := date_trunc('month', p_month)::date;
begin
  if m is null or m > _gov_today() then return jsonb_build_object('allowed', false, 'reason', 'Choose the month the payment was made.'); end if;
  if length(trim(coalesce(p_firm, ''))) < 2 or p_amount is null or p_amount < 0 or p_amount > 9999999999 then return jsonb_build_object('allowed', false, 'reason', 'Name the subcontractor and enter what they were paid.'); end if;
  if coalesce(p_small, false) and length(trim(coalesce(p_certificate, ''))) < 2 then return jsonb_build_object('allowed', false, 'reason', 'A small business counts toward the goal only with who certified it and the number.'); end if;
  insert into sub_payments (cc, month, firm, small_business, certificate, work, amount, reported_by, reported_by_contact) values (p_cc, m, trim(p_firm), coalesce(p_small, false), nullif(trim(p_certificate), ''), nullif(trim(p_work), ''), p_amount, p_person, p_contact)
    on conflict (org_id, cc, month, firm) do update set small_business = excluded.small_business, certificate = excluded.certificate, work = coalesce(excluded.work, sub_payments.work), amount = excluded.amount, reported_by = excluded.reported_by, reported_by_contact = excluded.reported_by_contact, reported_at = now();
  return jsonb_build_object('allowed', true);
end $$;
create function save_sub_payment(p_cc text, p_month date, p_firm text, p_amount numeric, p_small boolean default false, p_certificate text default null, p_work text default null) returns jsonb language plpgsql security definer set search_path = public as $$
begin
  if not capital_staff() then return refuse('capital.sub_payment.save', 'Only Construction staff enter subcontractor payments here.', p_cc); end if;
  if not exists (select 1 from construction_contracts where org_id = current_org() and id = p_cc) then return jsonb_build_object('allowed', false, 'reason', 'That contract is not in this district.'); end if;
  return _save_sub_payment(p_cc, p_month, p_firm, p_amount, p_small, p_certificate, p_work, current_person_id(), null);
end $$;
-- What a contract has paid its subcontractors so far, and how much of it went to certified small businesses
create function _sub_totals(p_cc text) returns table (paid numeric, small numeric, billed numeric, share numeric, goal numeric, last_month date) language sql stable security definer set search_path = public as $$
  select coalesce(sum(s.amount), 0), coalesce(sum(s.amount) filter (where s.small_business), 0), b.billed, round(100 * coalesce(sum(s.amount) filter (where s.small_business), 0) / nullif(b.billed, 0), 1), c.sbe_goal_pct, max(s.month)
    from construction_contracts c cross join lateral (select coalesce(sum(amount_due), 0) billed from pay_apps a where a.cc = c.id and a.status in ('Approved', 'Paid')) b left join sub_payments s on s.cc = c.id where c.org_id = current_org() and c.id = p_cc group by b.billed, c.sbe_goal_pct $$;

create function capital_contractors_screen(p_args jsonb) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare pj text := _site_project(p_args ->> 'ref'); may boolean := capital_staff(); inv boolean := check_authority(current_person_id(), 'capital.contractor.access', dept_for('capital')) is null; opn boolean := _contractor_open(); secs jsonb := '[]'; c record; t record; last_mo date := (date_trunc('month', _gov_today()) - interval '1 month')::date;
begin
  if not _site_reads() then return null; end if;
  if pj is null then return case when p_args ->> 'ref' is null then jsonb_build_object('empty', 'Add a project first.', 'sections', '[]'::jsonb) end; end if;
  for c in select x.*, r.name as firm from construction_contracts x join records r on r.id = x.vendor where x.org_id = current_org() and x.project = pj order by x.kind, x.original_amount desc loop
    select * into t from _sub_totals(c.id);
    secs := secs || jsonb_build_array(
      _gc_sec(c.firm, (select jsonb_agg(_gc_row(jsonb_build_object('id', k.id, 'title', k.name, 'detail', k.email, 'status', case when k.ended_at is not null then 'Ended' when not _contractor_live(k) then 'Ended, last day was ' || _gc_day(k.ends_on) when k.first_in is null then 'Invited, not signed in yet' when k.terms_at is null then 'Has not accepted the terms' else 'Through ' || _gc_day(k.ends_on) end,
            'tone', case when k.ended_at is not null or not _contractor_live(k) then '' when k.terms_at is null then 'warn' else 'ok' end, 'facts', jsonb_build_array(jsonb_build_array('Invited', concat_ws(', ', _site_name(k.invited_by, null), _gc_day((k.invited_at at time zone _tz())::date))), jsonb_build_array('First signed in', _gc_when(k.first_in)), jsonb_build_array('Accepted the terms', _gc_when(k.terms_at))),
            'actions', case when inv and _contractor_live(k) then jsonb_build_array(_gc_a('until', 'Change the last day', 'change_contractor_access', jsonb_build_object('p_id', k.id), jsonb_build_array(_gc_f('p_ends_on', 'Last day', 'date', true, k.ends_on::text)), '{"done":"Saved."}'),
              _gc_a('again', 'Send the invitation again', 'resend_contractor_invite', jsonb_build_object('p_id', k.id), '[]', jsonb_build_object('confirm', format('Email %s another invitation?', k.email), 'done', 'Sent.')),
              _gc_a('end', 'End their access', 'change_contractor_access', jsonb_build_object('p_id', k.id, 'p_end', true), '[]', '{"confirm":"End this person''s access now? What they sent stays on file.","done":"Ended.","style":"destructive"}')) end)) order by k.ended_at is not null, k.name) from contractor_people k where k.org_id = current_org() and k.cc = c.id),
        case when opn then 'Nobody from this firm has a sign-in.' else 'Contractor sign-in is off for your district.' end,
        jsonb_build_object('footer', concat_ws(' · ', c.id, c.kind, money_text(c.original_amount), c.status), 'actions', case when inv and opn and c.status not in ('Final accepted', 'Closed') then jsonb_build_array(_gc_a('invite-' || c.id, 'Invite someone', 'invite_contractor', jsonb_build_object('p_cc', c.id), jsonb_build_array(_gc_f('p_name', 'Name', 'text', true), _gc_f('p_email', 'Their own work email', 'email', true),
          _gc_f('p_ends_on', 'Last day', 'date', true, coalesce(c.substantial_completion_on, (select substantial_completion from capital_projects where id = pj), _gov_today() + 180)::text)), jsonb_build_object('title', 'Invite someone from ' || c.firm, 'confirm', 'Email {=p_email} an invitation? They will see only this contract.', 'done', 'Invited.'))) end)));
    if c.kind = 'Construction' then
      secs := secs || jsonb_build_array(_gc_sec('Paid to subcontractors', (select jsonb_agg(_gc_row(jsonb_build_object('id', c.id || z.firm, 'title', z.firm, 'value', money_text(z.total), 'detail', concat_ws(' · ', z.work, 'Last in ' || to_char(z.last_mo, 'FMMonth YYYY')), 'status', case when z.small then 'Certified small business' end, 'tone', case when z.small then 'ok' end, 'facts', jsonb_build_array(jsonb_build_array('Certificate', z.cert)),
              'lines', z.months)) order by z.total desc) from (select s.firm, sum(s.amount) total, bool_or(s.small_business) small, max(s.certificate) cert, max(s.work) work, max(s.month) last_mo, jsonb_agg(jsonb_build_object('title', to_char(s.month, 'FMMonth YYYY'), 'value', money_text(s.amount)) order by s.month desc) months from sub_payments s where s.org_id = current_org() and s.cc = c.id group by s.firm) z), 'Nothing reported yet.',
        jsonb_build_object('footer', case when t.goal is not null and t.billed > 0 then format('%s of the %s billed so far went to certified small businesses. The goal is %s.', _sc_pct(t.share), _sc_money(t.billed), _sc_pct(t.goal)) end,
          'actions', case when may then jsonb_build_array(_gc_a('sub-' || c.id, 'Enter a payment', 'save_sub_payment', jsonb_build_object('p_cc', c.id), jsonb_build_array(_gc_f('p_month', 'Month', 'date', true, last_mo::text, '{"help":"Any day in the month."}'), _gc_f('p_firm', 'Subcontractor', 'text', true), _gc_f('p_amount', 'Paid that month', 'number', true, null, '{"as":"number"}'), _gc_f('p_work', 'Work', 'text'),
            _gc_f('p_small', 'Certified small business?', 'yesno', false, 'No', '{"as":"bool"}'), _gc_f('p_certificate', 'Who certified it, and the number', 'text', false, null, '{"when":{"field":"p_small","is":"Yes"}}')), jsonb_build_object('title', 'Paid by ' || c.firm, 'done', 'Saved.'))) end)));
    end if;
  end loop;
  return jsonb_build_object('intro', 'Who from each firm can sign in, to their own contract only, and what each firm has paid its subcontractors.', 'note', case when not opn then 'Contractor sign-in is off. A manager can turn it on in Settings, with terms your attorney has read.' end,
    'pick', jsonb_build_object('label', 'Project', 'ref', pj, 'options', _site_projects()), 'actions', '[]'::jsonb, 'empty', 'No contracts on this project yet.', 'sections', secs,
    'tiles', (select jsonb_build_array(_gc_tile('People with a sign-in', (select count(*) from contractor_people k join construction_contracts x on x.id = k.cc where k.org_id = current_org() and x.project = pj and _contractor_live(k))::text), _gc_tile('Paid to subcontractors', _sc_money(sum(z.paid))), _gc_tile('To certified small businesses', _sc_money(sum(z.small)), null, case when sum(z.billed) > 0 then _sc_pct(100 * sum(z.small) / sum(z.billed)) || ' of what was billed' end),
        _gc_tile('Goal', coalesce(_sc_pct(max(z.goal)), 'None set'), case when max(z.goal) is not null and sum(z.billed) > 0 then case when 100 * sum(z.small) / sum(z.billed) >= max(z.goal) then 'ok' else 'warn' end end)) from construction_contracts x cross join lateral _sub_totals(x.id) z where x.org_id = current_org() and x.project = pj and x.kind = 'Construction'));
end $$;
select _register_provider('screen', 'capital.contractors', 'capital', 'capital_contractors_screen(jsonb)', 'projects/Contractors');

-- ---------------------------------------------------------------- the contractor's side
-- Who is asking, for one contract or for any. Every contractor function starts here. In a visitor's own private copy of the demo
-- there is no email to sign in with, so the visitor stands in for the first invited person.
create function _contractor_for(p_district text, p_cc text default null) returns setof contractor_people language plpgsql security definer set search_path = public as $$
declare o record; anon boolean := coalesce((auth.jwt() ->> 'is_anonymous')::boolean, false);
begin
  if auth.uid() is null then return; end if;
  select * into o from _hire_orgs(p_district) limit 1;
  if o.id is null or (anon and o.kind <> 'sandbox') then return; end if;
  perform set_config('k12.org', o.id::text, true);
  if not _contractor_open() then return; end if;
  if anon then return query select k.* from contractor_people k where k.org_id = o.id and _contractor_live(k) and (p_cc is null or k.cc = p_cc) order by k.invited_at, k.name limit 1;
  else return query select k.* from contractor_people k where k.org_id = o.id and k.auth_user_id = auth.uid() and _contractor_live(k) and (p_cc is null or k.cc = p_cc) order by k.invited_at; end if;
end $$;
create function _contractor_ready(p_district text, p_cc text) returns contractor_people language plpgsql security definer set search_path = public as $$
declare k contractor_people;
begin
  select * into k from _contractor_for(p_district, p_cc) limit 1;
  if k.id is null or p_cc is null or k.terms_hash is distinct from _contractor_hash() then return null; end if;
  return k;
end $$;
create function link_contractor_account(p_district text) returns jsonb language plpgsql security definer set search_path = public as $$
declare o record; em text := lower(coalesce(auth.jwt() ->> 'email', '')); n int;
begin
  if auth.uid() is null or em = '' or coalesce((auth.jwt() ->> 'is_anonymous')::boolean, false) then return jsonb_build_object('allowed', false, 'reason', 'Sign in with your email.'); end if;
  select * into o from _hire_orgs(p_district) limit 1;
  if o.id is null then return jsonb_build_object('allowed', false, 'reason', 'No such district.'); end if;
  perform set_config('k12.org', o.id::text, true);
  -- Never says whether an address is on file
  if auth_user_for_email(em) is distinct from auth.uid() then return jsonb_build_object('allowed', true, 'linked', false); end if;
  update contractor_people k set auth_user_id = auth.uid(), first_in = coalesce(first_in, now()) where k.org_id = o.id and k.email = em and (k.auth_user_id is null or k.auth_user_id = auth.uid()) and _contractor_live(k);
  get diagnostics n = row_count;
  if n > 0 then perform write_audit('capital.contractor.sign_in', 'Allowed', format('%s signed in for the first time or to a new contract', em)); end if;
  return jsonb_build_object('allowed', true, 'linked', n > 0);
end $$;
create function contractor_home(p_district text) returns jsonb language plpgsql security definer set search_path = public as $$
declare k contractor_people; h text;
begin
  select * into k from _contractor_for(p_district) limit 1;
  if k.id is null then return jsonb_build_object('found', true, 'contractor', false); end if;
  h := _contractor_hash();
  return jsonb_build_object('found', true, 'contractor', true, 'name', k.name, 'terms_due', k.terms_hash is distinct from h, 'terms', case when k.terms_hash is distinct from h then _setting('contractor_terms') #>> '{}' end,
    'contracts', (select jsonb_agg(jsonb_build_object('cc', z.cc, 'project', p.name, 'firm', _site_firm(z.cc), 'ends_on', z.ends_on) order by p.name) from _contractor_for(p_district) z join construction_contracts c on c.id = z.cc join capital_projects p on p.id = c.project));
end $$;
create function accept_contractor_terms(p_district text) returns jsonb language plpgsql security definer set search_path = public as $$
declare n int; k contractor_people;
begin
  for k in select * from _contractor_for(p_district) loop update contractor_people set terms_hash = _contractor_hash(), terms_at = now() where id = k.id; n := coalesce(n, 0) + 1; end loop;
  if n is null then return jsonb_build_object('allowed', false, 'reason', 'This sign-in is not open to you.'); end if;
  perform write_audit('capital.contractor.terms', 'Allowed', format('%s accepted the terms', k.name));
  return jsonb_build_object('allowed', true);
end $$;
create function _contractor_no() returns jsonb language sql immutable set search_path = public as $$ select jsonb_build_object('allowed', false, 'reason', 'This sign-in is not open to you, or your access has ended. Ask the district''s project manager.') $$;
create function contractor_send_pay_app(p_district text, p_cc text, p_period_to date, p_lines jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare k contractor_people := _contractor_ready(p_district, p_cc); ls jsonb; r jsonb; over_ text;
begin
  if k.id is null then return _contractor_no(); end if;
  if p_period_to is null or p_period_to > (date_trunc('month', _gov_today()) + interval '1 month - 1 day')::date then return jsonb_build_object('allowed', false, 'reason', 'Choose the last day this pay application covers.'); end if;
  -- the form sends this period and stored materials apart; each line is put back together, and only this contract's lines count
  select jsonb_agg(jsonb_build_object('sov_line', z.id, 'this_period', z.tp, 'stored', z.st)) into ls from (select (x ->> 'sov_line')::bigint id, sum(coalesce(nullif(regexp_replace(x ->> 'this_period', '[^0-9.\-]', '', 'g'), '')::numeric, 0)) tp, sum(coalesce(nullif(regexp_replace(x ->> 'stored', '[^0-9.\-]', '', 'g'), '')::numeric, 0)) st
      from jsonb_array_elements(coalesce(p_lines, '[]')) x where (x ->> 'sov_line')::bigint in (select id from sov_lines where org_id = current_org() and cc = p_cc) group by 1) z;
  if exists (select 1 from jsonb_array_elements(coalesce(ls, '[]')) x where (x ->> 'this_period')::numeric < 0 or (x ->> 'stored')::numeric < 0) then return jsonb_build_object('allowed', false, 'reason', 'An amount cannot be less than zero.'); end if;
  if exists (select 1 from jsonb_array_elements(coalesce(ls, '[]')) x join sov_lines s on s.id = (x ->> 'sov_line')::bigint where s.org_id = current_org() and s.cc = p_cc and s.scheduled_value < 0 and ((x ->> 'this_period')::numeric > 0 or (x ->> 'stored')::numeric > 0)) then
    return jsonb_build_object('allowed', false, 'reason', 'One of those lines takes money off the contract, so nothing is billed on it.'); end if;
  -- Work and stored materials together never pass a line's own value
  select format('Line %s (%s) would come to %s of %s, with what is stored on site.', s.line_no, s.description, money_text(z.t), money_text(s.scheduled_value)) into over_ from sov_lines s
    cross join lateral (select (x ->> 'this_period')::numeric + (x ->> 'stored')::numeric + coalesce((select sum(l.this_period) from pay_app_lines l join pay_apps a on a.id = l.pay_app where l.sov_line = s.id and a.status <> 'Returned'), 0) t from jsonb_array_elements(coalesce(ls, '[]')) x where (x ->> 'sov_line')::bigint = s.id) z
    where s.org_id = current_org() and s.cc = p_cc and s.scheduled_value >= 0 and z.t > s.scheduled_value order by s.line_no limit 1;
  if over_ is not null then return jsonb_build_object('allowed', false, 'reason', over_); end if;
  r := _submit_pay_app(p_cc, p_period_to, coalesce(ls, '[]'), null, k.id);
  return case when (r ->> 'allowed')::boolean then r || jsonb_build_object('say', format('Pay application %s is in, for %s. A construction manager reads it next.', r ->> 'id', money_text((r ->> 'amount_due')::numeric))) else r end;
end $$;
create function contractor_ask(p_district text, p_cc text, p_subject text, p_question text, p_cost boolean default false, p_schedule boolean default false) returns jsonb language plpgsql security definer set search_path = public as $$
declare k contractor_people := _contractor_ready(p_district, p_cc); v_id text;
begin
  if k.id is null then return _contractor_no(); end if;
  if length(trim(coalesce(p_subject, ''))) < 3 or length(trim(coalesce(p_question, ''))) < 3 then return jsonb_build_object('allowed', false, 'reason', 'Enter the subject and the question.'); end if;
  insert into rfis (project, cc, subject, question, due_on, ball_in_court, cost_impact, schedule_impact, asked_by_contact) select project, id, trim(p_subject), trim(p_question), current_date + 7, 'District', coalesce(p_cost, false), coalesce(p_schedule, false), k.id from construction_contracts where id = p_cc returning id into v_id;
  perform _publish('capital.question.asked', jsonb_build_object('question', v_id, 'cc', p_cc), null);
  return jsonb_build_object('allowed', true, 'id', v_id);
end $$;
create function contractor_send_submittal(p_district text, p_cc text, p_title text default null, p_spec text default null, p_id text default null, p_note text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare k contractor_people := _contractor_ready(p_district, p_cc); v_id text := p_id;
begin
  if k.id is null then return _contractor_no(); end if;
  if v_id is not null then
    update submittals set status = 'Submitted', revision = revision + 1, ball_in_court = 'Architect', note = p_note, due_on = current_date + 14, sent_by_contact = k.id where org_id = current_org() and id = v_id and cc = p_cc and status in ('Revise and resubmit', 'Rejected');
    if not found then return jsonb_build_object('allowed', false, 'reason', 'That submittal is not waiting on you.'); end if;
  else
    if length(trim(coalesce(p_title, ''))) < 3 or length(trim(coalesce(p_spec, ''))) < 2 then return jsonb_build_object('allowed', false, 'reason', 'Enter the title and the specification section.'); end if;
    insert into submittals (project, cc, spec_section, title, due_on, note, sent_by_contact) select project, id, trim(p_spec), trim(p_title), current_date + 14, nullif(trim(p_note), ''), k.id from construction_contracts where id = p_cc returning id into v_id;
  end if;
  return jsonb_build_object('allowed', true, 'id', v_id);
end $$;
create function contractor_save_report(p_district text, p_cc text, p_day date, p_fields jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare k contractor_people := _contractor_ready(p_district, p_cc);
begin
  if k.id is null then return _contractor_no(); end if;
  if exists (select 1 from field_reports where org_id = current_org() and cc = p_cc and day = p_day and written_by is not null) then return jsonb_build_object('allowed', false, 'reason', 'The district already wrote your firm''s report for that day.'); end if;
  return _save_field_report((select project from construction_contracts where id = p_cc), p_cc, p_day, coalesce(p_fields, '{}'), null, k.id, null);
end $$;
create function contractor_sign_report(p_district text, p_cc text, p_id text) returns jsonb language plpgsql security definer set search_path = public as $$
declare k contractor_people := _contractor_ready(p_district, p_cc);
begin
  if k.id is null then return _contractor_no(); end if;
  if not exists (select 1 from field_reports where org_id = current_org() and id = p_id and cc = p_cc and written_by is null) then return jsonb_build_object('allowed', false, 'reason', 'That report is not your firm''s to sign.'); end if;
  return _sign_field_report(p_id, null, k.id);
end $$;
create function contractor_fix_item(p_district text, p_cc text, p_id text, p_note text) returns jsonb language plpgsql security definer set search_path = public as $$
declare k contractor_people := _contractor_ready(p_district, p_cc);
begin
  if k.id is null then return _contractor_no(); end if;
  if length(trim(coalesce(p_note, ''))) < 3 then return jsonb_build_object('allowed', false, 'reason', 'Say what was done.'); end if;
  if not exists (select 1 from field_items where org_id = current_org() and id = p_id and cc = p_cc) then return jsonb_build_object('allowed', false, 'reason', 'That item is not yours.'); end if;
  return _fix_field_item(p_id, p_note, null, k.id);
end $$;
create function contractor_save_sub_payment(p_district text, p_cc text, p_month date, p_firm text, p_amount numeric, p_small boolean default false, p_certificate text default null, p_work text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare k contractor_people := _contractor_ready(p_district, p_cc);
begin
  if k.id is null then return _contractor_no(); end if;
  return _save_sub_payment(p_cc, p_month, p_firm, p_amount, p_small, p_certificate, p_work, null, k.id);
end $$;
create function contractor_add_mark(p_district text, p_cc text, p_sheet uuid, p_points jsonb, p_note text, p_page int default 1) returns jsonb language plpgsql security definer set search_path = public as $$
declare k contractor_people := _contractor_ready(p_district, p_cc);
begin
  if k.id is null then return _contractor_no(); end if;
  if not exists (select 1 from drawing_sheets s join construction_contracts c on c.project = s.project where s.org_id = current_org() and s.id = p_sheet and s.shared and s.current and c.id = p_cc) then return jsonb_build_object('allowed', false, 'reason', 'That sheet is not shared with you.'); end if;
  return _add_drawing_mark(p_sheet, p_page, 'pin', p_points, p_note, 'question', p_cc, null, k.id);
end $$;

-- Files. The server names the place and remembers it was asked for; storage takes only a file it was told about, in this district's
-- folder, within the hour. A contractor reads a file only when they just sent it, or it is on their own contract, on a shared sheet or a shared meeting.
create function contractor_upload_path(p_district text, p_cc text, p_sha256 text, p_ext text) returns text language plpgsql security definer set search_path = public as $$
declare k contractor_people := _contractor_ready(p_district, p_cc); v text; e text := lower(regexp_replace(coalesce(p_ext, ''), '[^A-Za-z0-9]', '', 'g'));
begin
  if k.id is null or lower(coalesce(p_sha256, '')) !~ '^[0-9a-f]{64}$' or e not in ('pdf', 'png', 'jpg', 'jpeg', 'heic', 'webp') then return null; end if;
  if (select count(*) from contractor_uploads where org_id = current_org() and person = k.id and at > now() - interval '1 day') >= 200 then return null; end if;
  -- In the person's own folder. The district's files are kept by what they hold (0125): a contractor who could name any of them could read it, or be there first
  v := current_org()::text || '/' || k.id || '/' || lower(p_sha256) || '.' || e;
  insert into contractor_uploads (path, person) values (v, k.id) on conflict (org_id, path, person) do update set at = now();
  return v;
end $$;
create function contractor_add_file(p_district text, p_cc text, p_about text, p_ref text, p_sha256 text, p_ext text, p_title text, p_caption text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare k contractor_people := _contractor_ready(p_district, p_cc); v text; d uuid; there boolean := true; ok boolean; mark text;
begin
  if k.id is null then return _contractor_no(); end if;
  ok := case p_about when 'report' then exists (select 1 from field_reports where org_id = current_org() and id = p_ref and cc = p_cc and written_by is null) when 'item' then exists (select 1 from field_items where org_id = current_org() and id = p_ref and cc = p_cc) when 'question' then exists (select 1 from rfis where org_id = current_org() and id = p_ref and cc = p_cc)
             when 'submittal' then exists (select 1 from submittals where org_id = current_org() and id = p_ref and cc = p_cc) when 'pay_app' then exists (select 1 from pay_apps where org_id = current_org() and id = p_ref and cc = p_cc) when 'closeout' then exists (select 1 from closeout_items where org_id = current_org() and id::text = p_ref and cc = p_cc and status in ('Waiting', 'Received')) else false end;
  if not ok then return jsonb_build_object('allowed', false, 'reason', 'That record is not on your contract.'); end if;
  v := current_org()::text || '/' || k.id || '/' || lower(coalesce(p_sha256, '')) || '.' || lower(regexp_replace(coalesce(p_ext, ''), '[^A-Za-z0-9]', '', 'g'));
  if not exists (select 1 from contractor_uploads where org_id = current_org() and path = v and person = k.id) then return jsonb_build_object('allowed', false, 'reason', 'The file did not arrive. Try again.'); end if;
  if to_regclass('storage.objects') is not null then execute 'select exists (select 1 from storage.objects where bucket_id = $1 and name = $2)' into there using 'district-documents', v; end if;
  if not there then return jsonb_build_object('allowed', false, 'reason', 'The file did not finish uploading. Try again.'); end if;
  -- The mark is the contractor's word for what the file holds, so it is kept apart from the district's own files
  mark := encode(sha256(convert_to(k.id || ':' || lower(p_sha256), 'UTF8')), 'hex');
  insert into documents (title, kind, sha256, storage_path) values (left(coalesce(nullif(trim(p_title), ''), 'A file'), 200), 'contractor_file', mark, v) on conflict (org_id, sha256) do nothing;
  select id into d from documents where org_id = current_org() and sha256 = mark;
  update contractor_uploads set filed = true where org_id = current_org() and path = v and person = k.id;
  return _add_project_file(p_about, p_ref, d, coalesce(nullif(trim(p_caption), ''), p_title), null, k.id);
end $$;
-- Storage asks this for every read and write in the bucket, for staff too, so it looks at one district and then puts the caller's own back
create function contractor_file_ok(p_name text, p_write boolean) returns boolean language plpgsql security definer set search_path = public as $$
declare was text := current_setting('k12.org', true); o text := split_part(coalesce(p_name, ''), '/', 1); ok boolean;
begin
  if auth.uid() is null or coalesce((auth.jwt() ->> 'is_anonymous')::boolean, false) or o !~ '^[0-9a-f]{8}-[0-9a-f-]{27}$' then return false; end if;
  perform set_config('k12.org', o, true);
  select exists (select 1 from contractor_people k where k.org_id = o::uuid and k.auth_user_id = auth.uid() and _contractor_live(k) and k.terms_hash = _contractor_hash() and _contractor_open()
    and case when p_write then exists (select 1 from contractor_uploads u where u.org_id = k.org_id and u.person = k.id and u.path = p_name and u.at > now() - interval '1 hour')
        else exists (select 1 from contractor_uploads u where u.org_id = k.org_id and u.person = k.id and u.path = p_name and u.at > now() - interval '1 hour') or exists (select 1 from documents d where d.org_id = k.org_id and d.storage_path = p_name and (
               exists (select 1 from project_files f where f.org_id = k.org_id and f.document = d.id and (f.cc = k.cc or (f.about = 'meeting' and exists (select 1 from site_meetings m join construction_contracts c on c.project = m.project where m.id = f.ref and m.shared and c.id = k.cc))))
            or exists (select 1 from drawing_sheets s join construction_contracts c on c.project = s.project where s.org_id = k.org_id and s.document = d.id and s.shared and c.id = k.cc))) end) into ok;
  perform set_config('k12.org', coalesce(was, ''), true);
  return coalesce(ok, false);
end $$;
do $$ begin
  if to_regclass('storage.objects') is not null then
    drop policy if exists contractor_documents_insert on storage.objects;
    drop policy if exists contractor_documents_read on storage.objects;
    create policy contractor_documents_insert on storage.objects for insert to authenticated with check (bucket_id = 'district-documents' and public.contractor_file_ok(name, true));
    create policy contractor_documents_read on storage.objects for select to authenticated using (bucket_id = 'district-documents' and public.contractor_file_ok(name, false));
  end if;
end $$;

-- One contractor screen, in the shape every shared screen has (0450)
create function contractor_screen(p_district text, p_cc text, p_tab text default null, p_ref text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare k contractor_people := _contractor_ready(p_district, p_cc); c construction_contracts; p capital_projects; me jsonb := jsonb_build_object('p_district', p_district, 'p_cc', p_cc); f jsonb; r jsonb; st jsonb; t record; ours field_reports; s drawing_sheets; last_mo date := (date_trunc('month', _gov_today()) - interval '1 month')::date;
begin
  if k.id is null then return _contractor_no(); end if;
  select * into c from construction_contracts where id = p_cc; select * into p from capital_projects where id = c.project;
  if p_tab = 'Pay applications' then
    f := _pay_app_form(p_cc);
    r := jsonb_build_object('intro', format('The district holds back %s of each payment as retainage until the work is done. The district checks each line against the schedule of values.', _sc_pct(c.retainage_pct)), 'note', coalesce(f ->> 'open', f ->> 'closed'),
      'actions', case when f ->> 'open' is null and f ->> 'closed' is null and jsonb_array_length(f -> 'lines') > 0 then jsonb_build_array(_gc_a('new', 'Send pay application ' || (f ->> 'number'), 'contractor_send_pay_app', me, jsonb_build_array(_gc_f('p_period_to', 'Work through', 'date', true, f ->> 'period_to'))
          || (select jsonb_agg(z.x order by z.n, z.w) from (select ord n, w, _gc_f(case w when 1 then 'w' else 's' end || (l ->> 'id'), concat_ws(' ', l ->> 'line', l ->> 'description', case w when 1 then ': this period' else ': stored on site' end), 'number', false, null, jsonb_build_object('arg', 'p_lines', 'as', 'push', 'item', jsonb_build_object('sov_line', (l ->> 'id')::bigint), 'key', case w when 1 then 'this_period' else 'stored' end, 'help', case w when 1 then format('%s of %s billed so far', money_text((l ->> 'billed')::numeric), money_text((l ->> 'scheduled')::numeric)) end)) x
               from jsonb_array_elements(f -> 'lines') with ordinality y(l, ord) cross join generate_series(1, 2) w where not (l ->> 'deduct')::boolean and (l ->> 'left')::numeric > 0) z), '{"done":"{say}","style":"primary","intro":"Enter what you did this period on each line. Leave a line blank if there was nothing."}')) else '[]'::jsonb end,
      'sections', jsonb_build_array(_gc_sec('Pay applications', (select jsonb_agg(_gc_row(jsonb_build_object('id', a.id, 'title', 'Pay application ' || a.number, 'detail', concat_ws(' · ', a.kind, 'Through ' || _gc_day(a.period_to)), 'value', money_text(a.amount_due), 'status', case a.status when 'Submitted' then 'Waiting for a construction manager' when 'Certified' then 'Waiting for the construction director' when 'Approved' then 'Approved, waiting to be paid' when 'Returned' then 'Sent back' else a.status end,
            'tone', case a.status when 'Paid' then 'ok' when 'Returned' then 'bad' end, 'facts', jsonb_build_array(jsonb_build_array('Work to date', money_text(a.work_to_date)), jsonb_build_array('Retainage held', money_text(a.retainage_to_date)), jsonb_build_array('Sent', _gc_when(a.submitted_at)), jsonb_build_array('What to fix', case when a.status = 'Returned' then a.note end)), 'files', _site_files('pay_app', a.id),
            'actions', case when a.status = 'Submitted' and a.submitted_by_contact is not null then jsonb_build_array(_gc_a('file', 'Add the backup', 'contractor_add_file', me || jsonb_build_object('p_about', 'pay_app', 'p_ref', a.id), jsonb_build_array(_gc_f('p_caption', 'What it is', 'text')), '{"kind":"attach","done":"Added."}')) end)) order by a.number desc) from pay_apps a where a.org_id = current_org() and a.cc = p_cc), 'None yet.')));
  elsif p_tab = 'Questions' then
    r := jsonb_build_object('actions', jsonb_build_array(_gc_a('new', 'Ask a question', 'contractor_ask', me, jsonb_build_array(_gc_f('p_subject', 'Subject', 'text', true), _gc_f('p_question', 'Question', 'long', true), _gc_f('p_cost', 'Could it change the cost?', 'yesno', false, 'No', '{"as":"bool"}'), _gc_f('p_schedule', 'Could it change the schedule?', 'yesno', false, 'No', '{"as":"bool"}')), '{"done":"Sent.","style":"primary"}')),
      'sections', jsonb_build_array(_gc_sec('Questions', (select jsonb_agg(_gc_row(jsonb_build_object('id', q.id, 'title', q.subject, 'detail', concat_ws(' · ', q.id, 'Asked ' || _gc_day((q.created_at at time zone _tz())::date)), 'status', case q.status when 'Open' then 'With the ' || lower(q.ball_in_court) when 'Answered' then 'Answered' else q.status end, 'tone', case q.status when 'Open' then 'warn' else 'ok' end, 'body', q.question, 'facts', jsonb_build_array(jsonb_build_array('Answer', q.answer), jsonb_build_array('Due', _gc_day(q.due_on))), 'files', _site_files('question', q.id),
            'actions', case when q.status = 'Open' then jsonb_build_array(_gc_a('file', 'Add a photo or file', 'contractor_add_file', me || jsonb_build_object('p_about', 'question', 'p_ref', q.id), jsonb_build_array(_gc_f('p_caption', 'What it shows', 'text')), '{"kind":"attach","done":"Added."}')) end)) order by q.status <> 'Open', q.created_at desc) from rfis q where q.org_id = current_org() and q.cc = p_cc), 'None yet.')));
  elsif p_tab = 'Submittals' then
    r := jsonb_build_object('actions', jsonb_build_array(_gc_a('new', 'Send a submittal', 'contractor_send_submittal', me, jsonb_build_array(_gc_f('p_title', 'Title', 'text', true), _gc_f('p_spec', 'Specification section', 'text', true), _gc_f('p_note', 'Note', 'long')), '{"done":"Sent. Open it to add the file.","style":"primary"}')),
      'sections', jsonb_build_array(_gc_sec('Submittals', (select jsonb_agg(_gc_row(jsonb_build_object('id', q.id, 'title', q.title, 'detail', concat_ws(' · ', q.id, q.spec_section, case when q.revision > 0 then 'Revision ' || q.revision end), 'status', case q.status when 'Submitted' then 'Being reviewed' else q.status end, 'tone', case when q.status in ('Revise and resubmit', 'Rejected') then 'bad' when q.status = 'Submitted' then 'warn' else 'ok' end, 'facts', jsonb_build_array(jsonb_build_array('Reviewer''s note', q.note)), 'files', _site_files('submittal', q.id),
            'actions', case when q.status in ('Revise and resubmit', 'Rejected') then jsonb_build_array(_gc_a('again', 'Send it again', 'contractor_send_submittal', me || jsonb_build_object('p_id', q.id), jsonb_build_array(_gc_f('p_note', 'What changed', 'long', true)), '{"done":"Sent.","style":"primary"}')) else '[]'::jsonb end
              || case when q.status = 'Submitted' or q.status in ('Revise and resubmit', 'Rejected') then jsonb_build_array(_gc_a('file', 'Add a file', 'contractor_add_file', me || jsonb_build_object('p_about', 'submittal', 'p_ref', q.id), jsonb_build_array(_gc_f('p_caption', 'What it is', 'text')), '{"kind":"attach","done":"Added."}')) else '[]'::jsonb end)) order by q.status not in ('Revise and resubmit', 'Rejected'), q.created_at desc) from submittals q where q.org_id = current_org() and q.cc = p_cc), 'None yet.')));
  elsif p_tab = 'Daily reports' then
    r := jsonb_build_object('intro', 'One report a day for your firm. Once you sign it, it never changes.', 'actions', jsonb_build_array(_gc_a('new', 'Write a report', 'contractor_save_report', me || '{"p_fields":{"is_new":"true"}}', jsonb_build_array(_gc_f('p_day', 'Day', 'date', true, _gov_today()::text)) || _report_fields(ours), '{"done":"Saved. Sign it when it is finished.","style":"primary"}')),
      'sections', jsonb_build_array(_gc_sec('Your firm''s reports', (select jsonb_agg(_report_row(q, case when q.status = 'Draft' and q.written_by is null then jsonb_build_array(_gc_a('edit', 'Change it', 'contractor_save_report', me || jsonb_build_object('p_day', q.day), _report_fields(q), '{"done":"Saved."}'), _gc_a('photo', 'Add a photo', 'contractor_add_file', me || jsonb_build_object('p_about', 'report', 'p_ref', q.id), jsonb_build_array(_gc_f('p_caption', 'What it shows', 'text')), '{"kind":"attach","done":"Added."}'),
            _gc_a('sign', 'Sign it', 'contractor_sign_report', me || jsonb_build_object('p_id', q.id), '[]', '{"confirm":"Sign this report? After that it never changes.","done":"Signed.","style":"primary"}')) else '[]'::jsonb end) order by q.day desc) from (select * from field_reports where org_id = current_org() and cc = p_cc order by day desc limit 40) q), 'None yet.')));
  elsif p_tab = 'Site items' then
    r := jsonb_build_object('intro', 'What the district found that is yours to fix. Say what was done, add a photo, and the district checks it.', 'sections', jsonb_build_array(_gc_sec('Open', (select jsonb_agg(_item_row(i, jsonb_build_array(_gc_a('fix', 'It is fixed', 'contractor_fix_item', me || jsonb_build_object('p_id', i.id), jsonb_build_array(_gc_f('p_note', 'What was done', 'long', true)), '{"done":"Marked. The district checks it.","style":"primary"}'),
            _gc_a('photo', 'Add a photo', 'contractor_add_file', me || jsonb_build_object('p_about', 'item', 'p_ref', i.id), jsonb_build_array(_gc_f('p_caption', 'What it shows', 'text')), '{"kind":"attach","done":"Added."}'))) order by i.safety desc, i.due_on) from field_items i where i.org_id = current_org() and i.cc = p_cc and i.status = 'Open'), 'Nothing is open.'),
        _gc_sec('Waiting for the district, and closed', (select jsonb_agg(_item_row(i) order by i.created_at desc) from (select * from field_items where org_id = current_org() and cc = p_cc and status in ('Fixed', 'Closed') order by created_at desc limit 60) i), 'Nothing here.')));
  elsif p_tab = 'Drawings' and p_ref is not null then
    select * into s from drawing_sheets where org_id = current_org() and id::text = regexp_replace(p_ref, '^sheet:', '') and project = c.project and shared;
    if s.id is null then return jsonb_build_object('allowed', false, 'reason', 'That sheet is not shared with you.'); end if;
    -- another firm's questions and items stay with that firm
    st := _drawing(s.id, case when s.current then _gc_a('pin', 'Ask about this place', 'contractor_add_mark', me || jsonb_build_object('p_sheet', s.id), jsonb_build_array(_gc_f('p_note', 'Your question', 'long', true)), '{"done":"Sent to the district."}') end, null);
    st := st || jsonb_build_object('marks', (select coalesce(jsonb_agg(m), '[]') from jsonb_array_elements(st -> 'marks') m where exists (select 1 from rfis q where q.id = m ->> 'about' and q.cc = p_cc) or exists (select 1 from field_items i where i.id = m ->> 'about' and i.cc = p_cc)));
    r := jsonb_build_object('title', s.number || ' ' || s.title, 'intro', concat_ws(' · ', s.discipline, s.issue || ', ' || _gc_day(s.issued_on), case when not s.current then 'An older issue' end), 'drawing', st, 'sections', '[]'::jsonb);
  elsif p_tab = 'Drawings' then
    r := jsonb_build_object('intro', 'The newest issue of every sheet the district shares. Open one to read it or to pin a question to a place on it.', 'sections', jsonb_build_array(_gc_sec('Sheets', (select jsonb_agg(_gc_row(jsonb_build_object('id', z.id, 'title', z.number || ' ' || z.title, 'detail', concat_ws(' · ', z.discipline, z.issue || ', ' || _gc_day(z.issued_on)), 'open', jsonb_build_object('ref', 'sheet:' || z.id))) order by array_position(_disciplines(), z.discipline), z.number) from drawing_sheets z where z.org_id = current_org() and z.project = c.project and z.current and z.shared), 'No sheets are shared yet.')));
  elsif p_tab = 'Closeout' then
    r := jsonb_build_object('intro', 'What your firm still owes the district before the last payment. Attach each paper and the district checks it.', 'sections', jsonb_build_array(_gc_sec('Closeout', (select jsonb_agg(_gc_row(jsonb_build_object('id', i.id, 'title', i.title, 'detail', concat_ws(' · ', i.kind, 'Due ' || _gc_day(i.due_on)), 'status', case i.status when 'Received' then 'With the district' else i.status end, 'tone', case i.status when 'Accepted' then 'ok' when 'Waiting' then 'warn' end, 'body', i.help, 'facts', jsonb_build_array(jsonb_build_array('The district said', i.note)), 'files', _site_files('closeout', i.id::text),
            'actions', case when i.status in ('Waiting', 'Received') then jsonb_build_array(_gc_a('file', 'Attach a file', 'contractor_add_file', me || jsonb_build_object('p_about', 'closeout', 'p_ref', i.id), jsonb_build_array(_gc_f('p_caption', 'What it is', 'text')), '{"kind":"attach","done":"Sent to the district."}')) end)) order by i.status <> 'Waiting', i.due_on, i.title) from closeout_items i where i.org_id = current_org() and i.cc = p_cc and i.status <> 'Not needed'), 'Closeout has not started on your contract.')));
  elsif p_tab = 'Subcontractors' then
    select * into t from _sub_totals(p_cc);
    r := jsonb_build_object('intro', 'What your firm paid each subcontractor, by month.', 'tiles', jsonb_build_array(_gc_tile('Paid to subcontractors', _sc_money(t.paid)), _gc_tile('To certified small businesses', _sc_money(t.small), null, case when t.share is not null then _sc_pct(t.share) || ' of what you billed' end), _gc_tile('Goal in your contract', coalesce(_sc_pct(t.goal), 'None'))),
      'actions', jsonb_build_array(_gc_a('new', 'Report a payment', 'contractor_save_sub_payment', me, jsonb_build_array(_gc_f('p_month', 'Month', 'date', true, last_mo::text, '{"help":"Any day in the month."}'), _gc_f('p_firm', 'Subcontractor', 'text', true), _gc_f('p_amount', 'Paid that month', 'number', true, null, '{"as":"number"}'), _gc_f('p_work', 'Work', 'text'), _gc_f('p_small', 'Certified small business?', 'yesno', false, 'No', '{"as":"bool"}'), _gc_f('p_certificate', 'Who certified it, and the number', 'text', false, null, '{"when":{"field":"p_small","is":"Yes"}}')), '{"done":"Saved.","style":"primary"}')),
      'sections', jsonb_build_array(_gc_sec('Payments', (select jsonb_agg(_gc_row(jsonb_build_object('id', z.id, 'title', z.firm, 'detail', concat_ws(' · ', to_char(z.month, 'FMMonth YYYY'), z.work), 'value', money_text(z.amount), 'status', case when z.small_business then 'Certified small business' end, 'tone', case when z.small_business then 'ok' end)) order by z.month desc, z.firm) from sub_payments z where z.org_id = current_org() and z.cc = p_cc), 'Nothing reported yet.')));
  else
    r := jsonb_build_object('intro', format('%s for %s. Your access lasts through %s.', p.name, _district_display(), _gc_day(k.ends_on)), 'tiles', jsonb_build_array(
        _gc_tile('Contract', money_text(c.original_amount)), _gc_tile('Paid so far', money_text((select coalesce(sum(amount_due), 0) from pay_apps where cc = p_cc and status = 'Paid'))),
        _gc_tile('Site items to fix', (select count(*) from field_items where org_id = current_org() and cc = p_cc and status = 'Open')::text, null, null, '{"screen":"Site items"}'), _gc_tile('Submittals to send again', (select count(*) from submittals where org_id = current_org() and cc = p_cc and status in ('Revise and resubmit', 'Rejected'))::text, null, null, '{"screen":"Submittals"}'),
        _gc_tile('Open questions', (select count(*) from rfis where org_id = current_org() and cc = p_cc and status = 'Open')::text, null, null, '{"screen":"Questions"}')),
      'sections', jsonb_build_array(_gc_sec('Site meetings shared with you', (select jsonb_agg(_gc_row(jsonb_build_object('id', m.id, 'title', m.title, 'detail', concat_ws(' · ', _gc_day(m.held_on), m.starts, m.place), 'body', m.notes, 'files', _site_files('meeting', m.id), 'lines', (select jsonb_agg(jsonb_build_object('title', a.what, 'detail', coalesce(_site_name(a.owner, null), a.owner_name), 'value', case when a.done_at is not null then 'Done' else 'Due ' || _gc_day(a.due_on) end)) from site_actions a where a.meeting = m.id))) order by m.held_on desc) from site_meetings m where m.org_id = current_org() and m.project = c.project and m.shared), 'None yet.')));
  end if;
  return jsonb_build_object('allowed', true, 'tab', coalesce(p_tab, 'Contract'), 'ref', p_ref) || jsonb_build_object('tiles', '[]'::jsonb, 'actions', '[]'::jsonb, 'sections', '[]'::jsonb) || r;
end $$;

-- The district's own list of portals gains this one while it is open
do $do$
declare def text := pg_get_functiondef('_district_portals()'::regprocedure); was text := $s$      jsonb_build_object('key', 'bond', 'name', 'Bond dashboard', 'open',$s$;
begin
  if position(was in def) = 0 then raise exception '0462: _district_portals is not the function this migration expects'; end if;
  execute replace(def, was, $s$      jsonb_build_object('key', 'contractor', 'name', 'Contractors', 'open', _contractor_open(),
        'blurb', 'Firms working on district projects: pay applications, questions, submittals and daily reports for your own contract. Sign in with the email the district invited.'),
$s$ || was);
end $do$;

do $$ declare f text; begin
  foreach f in array array['link_contractor_account(text)', 'contractor_home(text)', 'accept_contractor_terms(text)', 'contractor_screen(text,text,text,text)', 'contractor_send_pay_app(text,text,date,jsonb)', 'contractor_ask(text,text,text,text,boolean,boolean)', 'contractor_send_submittal(text,text,text,text,text,text)', 'contractor_save_report(text,text,date,jsonb)',
    'contractor_sign_report(text,text,text)', 'contractor_fix_item(text,text,text,text)', 'contractor_save_sub_payment(text,text,date,text,numeric,boolean,text,text)', 'contractor_add_mark(text,text,uuid,jsonb,text,int)', 'contractor_upload_path(text,text,text,text)', 'contractor_add_file(text,text,text,text,text,text,text,text)', 'contractor_file_ok(text,boolean)'] loop
    execute format('revoke execute on function %s from public, anon', f); execute format('grant execute on function %s to authenticated', f);
  end loop;
end $$;
select _hand_functions_to_app();
