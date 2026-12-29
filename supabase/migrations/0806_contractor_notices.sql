-- 0806: contractors and Construction hear from each other. A firm with a sign-in (0462) gets an email when its question is answered,
-- a submittal comes back, a pay application is approved or returned, or a change order on its contract is decided. The person who sent
-- it gets it; when their access has ended, or staff entered it, everyone at the firm who can sign in to that contract does. When a
-- contractor sends a question, a submittal or a pay application, the project's manager is told.
-- Nothing goes where contractor sign-in is off, because the link would open nothing. Contractor pages are on the website only.
-- Checks: stacks/capital/tests/contractor_notices.test.sql.
create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception '0806: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

insert into settings (org_id, key, value, basis, category, label, description, value_type, owner)
select o.id, 'capital_notices_on', 'true'::jsonb, 'District choice.', 'Capital Projects', 'Notices between Construction and contractors',
  'A contractor with a sign-in is emailed when a question is answered, a submittal comes back, or a pay application or change order is decided. The project manager is told when a contractor sends one. No sends none of them.', 'boolean', 'department:capital' from organizations o
on conflict do nothing;
insert into notification_topics (topic, module, label, required, default_channels, subject, body, link) values
  ('capital.contractor_sent', 'capital', 'A contractor sent something', false, '{inapp,email}', '{firm} sent {what}', '{detail}. It is on {project}, and waits for you.', '{link}')
on conflict (topic) do nothing;

create table contractor_notices (
  id bigserial primary key, about text not null check (about in ('question', 'submittal', 'pay_app', 'change_order')), ref text not null, mark text not null, person uuid not null references contractor_people(id) on delete cascade,
  email uuid references email_outbox(id) on delete set null, at timestamptz not null default clock_timestamp());
comment on table contractor_notices is 'Each notice sent to a contractor, once a person (0806).';
select _org_table('contractor_notices');
create unique index contractor_notices_once on contractor_notices (org_id, about, ref, mark, person);
create index contractor_notices_email on contractor_notices (email);
create index contractor_notices_person on contractor_notices (person);
select _legal_hold_guard_on('contractor_notices');
-- Read only through the functions below; no policy lets a screen read it

-- To the person who sent it while their access lasts, otherwise to everyone at the firm who can sign in to that contract
create function _contractor_tell(p_about text, p_ref text, p_mark text, p_cc text, p_by uuid, p_tab text, p_subject text, p_body text) returns int language plpgsql security definer set search_path = public as $$
declare k contractor_people; nid bigint; n int := 0; pj text;
begin
  if p_cc is null or not coalesce((_setting('capital_notices_on') #>> '{}')::boolean, true) or not _contractor_open() then return 0; end if;
  select p.name into pj from construction_contracts c join capital_projects p on p.id = c.project where c.id = p_cc;
  for k in select z.* from contractor_people z where z.org_id = current_org() and z.cc = p_cc and _contractor_live(z)
      and (z.id = p_by or not exists (select 1 from contractor_people s where s.id = p_by and s.cc = p_cc and _contractor_live(s))) order by z.invited_at loop
    nid := null;
    insert into contractor_notices (about, ref, mark, person) values (p_about, p_ref, p_mark, k.id) on conflict (org_id, about, ref, mark, person) do nothing returning id into nid;
    continue when nid is null;
    update contractor_notices set email = _queue_email('capital:' || p_about, null, k.email, k.name, p_subject, format(E'Hello %s,\n\n%s\n\nProject: %s\n\n%s', split_part(k.name, ' ', 1), p_body, pj, _district_display()),
      _portal_link('contractor?t=' || p_tab || '&c=' || p_cc), 'Open it') where id = nid;
    n := n + 1;
  end loop;
  return n;
end $$;
create function _contractor_tell_change(p_id text) returns void language plpgsql security definer set search_path = public as $$
declare co change_orders; what text;
begin
  select * into co from change_orders where id = p_id;
  what := concat_ws(' and ', case when co.amount <> 0 then format('%s %s', case when co.amount > 0 then 'adds' else 'takes off' end, money_text(abs(co.amount))) end, case when co.days <> 0 then format('%s %s', case when co.days > 0 then 'adds' else 'takes off' end, _n_words(abs(co.days), 'day', 'days')) end);
  perform _contractor_tell('change_order', co.id, co.status, co.cc, null, 'contract', format('Change order %s: %s', co.number, lower(co.status)),
    case when co.status = 'Approved' then format(E'The district approved change order %s, %s. It %s.\n\nIt is part of your contract now. If it changes the price, you bill it as its own line on your next pay application.', co.number, co.title, coalesce(nullif(what, ''), 'changes the contract'))
      else format(E'The district did not approve change order %s, %s. Your contract stays as it was.\n\nCall the project manager with any question.', co.number, co.title) end);
end $$;

-- What a contractor sent, to the project's manager; with none named, to whoever may certify a pay application, three at most
create function _capital_tell_staff(p_cc text, p_what text, p_detail text, p_link text) returns void language plpgsql security definer set search_path = public as $$
declare who uuid; pj capital_projects; d jsonb;
begin
  if not coalesce((_setting('capital_notices_on') #>> '{}')::boolean, true) then return; end if;
  select p.* into pj from construction_contracts c join capital_projects p on p.id = c.project where c.id = p_cc;
  d := jsonb_build_object('firm', coalesce(_site_firm(p_cc), 'A contractor'), 'what', p_what, 'detail', p_detail, 'project', pj.name, 'link', p_link);
  if exists (select 1 from people where id = pj.manager and active) then perform notify(pj.manager, 'capital.contractor_sent', d);
  else for who in select w.id from _who_may('capital.pay_app.certify', dept_for('capital')) w limit 3 loop perform notify(who, 'capital.contractor_sent', d); end loop; end if;
end $$;

-- What became of the newest email about one item, for staff
create function _contractor_told(p_about text, p_ref text) returns text language sql stable security definer set search_path = public as $$
  select case when bool_or(e.status = 'Failed') then format('The email to %s didn''t go through. Call them.', string_agg(k.email, ', ') filter (where e.status = 'Failed'))
      when bool_and(e.status = 'Skipped') then format('Not emailed: %s', coalesce(min(e.error), 'the email was skipped.'))
      else format('Emailed %s on %s', string_agg(k.email, ', ' order by k.email), to_char(max(n.at) at time zone _tz(), 'FMMon FMDD')) end
    from contractor_notices n join contractor_people k on k.id = n.person left join email_outbox e on e.id = n.email
   where n.about = p_about and n.ref = p_ref and n.mark = (select x.mark from contractor_notices x where x.about = p_about and x.ref = p_ref order by x.at desc, x.id desc limit 1) having count(*) > 0 $$;
-- The website's paper screens read this answer already (0783): the files, and now the newest email about each
do $$ begin
  perform pg_temp.swap('project_paper_files()', $x$  return jsonb_build_object('allowed', true, 'may_add', capital_staff(), 'files',$x$, $x$  return jsonb_build_object('allowed', true, 'may_add', capital_staff(),
    'told', (select coalesce(jsonb_object_agg(z.about || ':' || z.ref, _contractor_told(z.about, z.ref)), '{}') from (select about, ref from contractor_notices group by about, ref order by max(at) desc limit 500) z), 'files',$x$);
end $$;

-- ---------------------------------------------------------------- where each one is decided
create or replace function answer_rfi(p_id text, p_answer text, p_close boolean default false) returns jsonb language plpgsql security definer set search_path = public as $$
declare was rfis; f rfis;
begin
  if not capital_staff() then return refuse('capital.rfi.answer', 'Only Construction staff record RFI answers.', p_id); end if;
  select * into was from rfis where id = p_id for update;
  update rfis set answer = coalesce(nullif(trim(p_answer), ''), answer), status = case when p_close then 'Closed' else 'Answered' end,
    ball_in_court = 'Contractor', answered_by = current_person_id(), answered_at = now() where id = p_id and status <> 'Closed' returning * into f;
  if f.id is null then return jsonb_build_object('allowed', false, 'reason', 'That RFI is closed.'); end if;
  -- A new or changed answer, or a question closed with none. Closing one they already read the answer to says nothing new
  if f.answer is distinct from was.answer then
    perform _contractor_tell('question', f.id, 'answer ' || md5(f.answer), f.cc, f.asked_by_contact, 'questions', format('Answered: %s', f.subject), format('The district answered your question %s, %s. Sign in to read the answer.', f.id, f.subject));
  elsif f.answer is null then
    perform _contractor_tell('question', f.id, 'closed', f.cc, f.asked_by_contact, 'questions', format('Closed: %s', f.subject), format('The district closed your question %s, %s, without an answer. Call the project manager if you still need one.', f.id, f.subject));
  end if;
  return jsonb_build_object('allowed', true);
end $$;
do $$ begin
  perform pg_temp.swap('review_submittal(text,text,text)', $x$  return jsonb_build_object('allowed', true);$x$, $x$  if p_status <> 'Submitted' then
    perform _contractor_tell('submittal', s.id, format('%s %s', s.revision, s.status), s.cc, s.sent_by_contact, 'submittals', format('%s: %s', s.status, s.title),
        format(E'The district reviewed your submittal %s, %s. The answer: %s.%s', s.id, s.title, lower(s.status), case when s.status in ('Revise and resubmit', 'Rejected') then E'\n\nSign in to read what to change, and send it again.' else E'\n\nSign in to read any notes before you order or build.' end))
      from submittals s where s.id = p_id;
  end if;
  return jsonb_build_object('allowed', true);$x$);
  perform pg_temp.swap('return_pay_app(text,text)', $x$  update pay_apps set status = 'Returned', note = p_reason where id = p_id;$x$, $x$  update pay_apps set status = 'Returned', note = p_reason where id = p_id;
  perform _contractor_tell('pay_app', p_id, 'Returned', p.cc, p.submitted_by_contact, 'pay-applications', format('Sent back: pay application %s', p.number),
    format(E'The district sent back pay application %s, for %s.\n\nWhat to fix: %s\n\nSend a new one when it is right.', p.number, money_text(p.amount_due), trim(p_reason)));$x$);
  perform pg_temp.swap('approve_pay_app(text)', $x$  return a || jsonb_build_object('invoice', inv, 'event', ev);$x$, $x$  perform _contractor_tell('pay_app', p_id, 'Approved', p.cc, p.submitted_by_contact, 'pay-applications', format('Approved: pay application %s', p.number),
    format('The district approved pay application %s, for %s. It is waiting to be paid, and there is nothing more for you to do.', p.number, money_text(p.amount_due)));
  return a || jsonb_build_object('invoice', inv, 'event', ev);$x$);
  perform pg_temp.swap('approve_change_order(text,text)', $x$  return a || jsonb_build_object('id', p_id, 'status', 'Approved', 'event', ev);$x$, $x$  perform _contractor_tell_change(p_id);
  return a || jsonb_build_object('id', p_id, 'status', 'Approved', 'event', ev);$x$, 2);
  perform pg_temp.swap('reject_change_order(text,text)', $x$decided_at = now() where id = p_id;
  return a;$x$, $x$decided_at = now() where id = p_id;
  perform _contractor_tell_change(p_id);
  return a;$x$);
  -- What a contractor sends
  perform pg_temp.swap('contractor_ask(text,text,text,text,boolean,boolean)', $x$  return jsonb_build_object('allowed', true, 'id', v_id);$x$, $x$  perform _capital_tell_staff(p_cc, 'a question', format('%s: %s', v_id, trim(p_subject)), '#/projects/rfis-and-submittals');
  return jsonb_build_object('allowed', true, 'id', v_id);$x$);
  perform pg_temp.swap('contractor_send_submittal(text,text,text,text,text,text)', $x$  return jsonb_build_object('allowed', true, 'id', v_id);$x$, $x$  perform _capital_tell_staff(p_cc, case when p_id is null then 'a submittal' else 'a submittal again' end, (select format('%s: %s', s.id, s.title) from submittals s where s.id = v_id), '#/projects/rfis-and-submittals');
  return jsonb_build_object('allowed', true, 'id', v_id);$x$);
  perform pg_temp.swap('contractor_send_pay_app(text,text,date,jsonb)', $x$  r := _submit_pay_app(p_cc, p_period_to, coalesce(ls, '[]'), null, k.id);$x$, $x$  r := _submit_pay_app(p_cc, p_period_to, coalesce(ls, '[]'), null, k.id);
  if (r ->> 'allowed')::boolean then perform _capital_tell_staff(p_cc, 'a pay application', format('%s, for %s', r ->> 'id', money_text((r ->> 'amount_due')::numeric)), '#/projects/pay-applications'); end if;$x$);
  -- Staff see on the phone what the website shows
  perform pg_temp.swap('_capital_app_rfi_rows(text)', $x$      'files', $x$, $x$      'told', _contractor_told('question', f.id), 'files', $x$);
  perform pg_temp.swap('_capital_app_submittal_rows(text)', $x$      'files', $x$, $x$      'told', _contractor_told('submittal', s.id), 'files', $x$);
  perform pg_temp.swap('_capital_app_pay_apps(text)', $x$'invoice', pa.invoice, 'files',$x$, $x$'invoice', pa.invoice, 'told', _contractor_told('pay_app', pa.id), 'files',$x$);
  perform pg_temp.swap('_capital_app_change_orders(text)', $x$'board_action', co.board_action, 'note', co.note,$x$, $x$'board_action', co.board_action, 'note', co.note, 'told', _contractor_told('change_order', co.id),$x$);
end $$;

do $$ declare f text; begin
  foreach f in array array['_contractor_tell(text, text, text, text, uuid, text, text, text)', '_contractor_tell_change(text)', '_capital_tell_staff(text, text, text, text)', '_contractor_told(text, text)'] loop
    execute format('revoke all on function %s from public, anon, authenticated', f);
  end loop;
end $$;
select _hand_functions_to_app();
