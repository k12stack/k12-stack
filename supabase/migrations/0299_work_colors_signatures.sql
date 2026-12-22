-- 0299: signatures live in the work list, signed on the phone with Face ID; the work list knows the district's day.
--
-- Thomas, Dec 22: "Let's add visual queues to the work lists. If a task is past due it should have a red hue to the
-- edge of the glass cards. Yellow if they are due within 24 hours and green if they have time to do. Also the areas
-- section in each user screen has multiple signature sections. I want signatures to be imbedded in the workflow not
-- separate and not repeated multiple times on a page. If a signature is needed it shows up in the task list and you
-- can sign with face ID."
--
--   * my_work() says which time zone its dates are in (the district's, _tz()), so the phone can tell when a
--     date-only due ends: a to-do due December 22 is past due once December 22 has ended in the district.
--   * The Signatures screen that 0278 put in Areas on 14 stacks leaves the phone's Areas. The website's menus are as
--     they were. A signature now waits in the signer's own work list (core.signatures): one to-do per document where
--     it is that person's turn, titled "Sign: <document>", due the day signing closes.
--   * Signing it on the phone takes Face ID, checked by the district the way a department approval is (0273, 0298):
--     signature_challenge checks the person's own entries, then approval_challenge makes the one-time challenge the
--     phone's Secure Enclave key signs after Face ID; the payment-release service checks that signature, and only
--     then is the signature recorded, through the same steps the signing page takes (_sig_submit), with "on the
--     K12 Stack app, confirmed with Face ID" in the envelope's audit trail.
--   * Papers that move money stay on the website (Thomas, Dec 19): a document from Payroll, Accounts Payable, a
--     journal entry, a budget transfer or a payment run still shows in the work list, says it is signed on the
--     website, and takes no phone signature.
--   * Nothing changes for a signer outside the district: they sign by the emailed link, as before.
--   * Every other paper a person signs waits in their work list too. A person's own weekly timesheet (HR 0020) and a
--     supplemental agreement offered to a teacher (Learning 0079, TEC 21.4045) are signed on the phone with the same
--     Face ID check, through the record's own function (submit_timesheet, respond_supplemental_agreement). The
--     investment report, a bank reconciliation, the finance cut-over checklist, the payroll cut-over and a part of a
--     state report show in their signer's list and are signed on the website (Thomas, Dec 16 and Dec 19).

-- ---------------------------------------------------------------- the work list's time zone
-- The list itself is _my_work_now(); my_work() (0295) calls it with its memo open, so it stays fast.
create or replace function _my_work_now() returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); items jsonb; p record; got jsonb; off jsonb := '[]';
begin
  if me is null or coalesce(current_level(), 6) = 6 then
    return jsonb_build_object('allowed', false, 'reason', 'Sign in with your own staff account to see your work.');
  end if;
  select coalesce(jsonb_agg(jsonb_build_object('source', 'core.tasks', 'stack', 'core', 'key', a.id::text, 'title', k.title,
           'detail', k.details, 'due', k.due, 'link', null)), '[]')
    into items
    from task_assignments a join tasks k on k.id = a.task_id
   where a.assignee = me and a.status = 'Assigned' and k.status = 'Open';
  for p in select c.key, c.module, c.label from core_providers c
            where c.kind = 'todo'
              and (c.module = 'core' or exists (select 1 from org_stacks o where o.org_id = current_org() and o.stack_id = c.module))
            order by c.key loop
    begin
      got := call_provider('todo', p.key, '{}');
      items := items || coalesce((select jsonb_agg(x || jsonb_build_object('source', p.key, 'stack', p.module))
                                    from jsonb_array_elements(got) x), '[]');
    exception when others then
      off := off || jsonb_build_object('source', p.key, 'label', p.label);
    end;
  end loop;
  -- A due is a day in the district's own time zone; the phone colors it by when that day ends there (0299).
  return jsonb_build_object('allowed', true, 'count', jsonb_array_length(items), 'unavailable', off, 'time_zone', _tz(),
    'items', (select coalesce(jsonb_agg(x order by x ->> 'due' nulls last, x ->> 'title'), '[]') from jsonb_array_elements(items) x));
end $$;

-- ---------------------------------------------------------------- Signatures leaves the phone's Areas
-- Only a migration removes a screen, as the table's owner (like _register_app_screen, 0272).
create or replace function _unregister_app_screen(p_stack text, p_screen text) returns void
language sql set search_path = public as $$
  delete from app_screens where stack = p_stack and screen = p_screen
$$;
revoke all on function _unregister_app_screen(text, text) from public, anon, authenticated;

select _unregister_app_screen('work_orders', 'Signatures');
select _unregister_app_screen('facility_rentals', 'Signatures');
select _unregister_app_screen('projects', 'Signatures');
select _unregister_app_screen('energy', 'Signatures');
select _unregister_app_screen('business_office', 'Signatures');
select _unregister_app_screen('hr', 'Signatures');
select _unregister_app_screen('campus', 'Signatures');
select _unregister_app_screen('learning', 'Signatures');
select _unregister_app_screen('student_records', 'Signatures');
select _unregister_app_screen('elevate', 'Signatures');
select _unregister_app_screen('technology', 'Signatures');
select _unregister_app_screen('governance', 'Signatures');
select _unregister_app_screen('public_information', 'Signatures');
select _unregister_app_screen('communications', 'Signatures');

-- ---------------------------------------------------------------- which papers are signed on the website only
-- Payroll's papers, and any paper about an invoice, a payment, a payment run, a journal entry, a budget transfer or a
-- vendor's bank details, from whichever stack. A contract, a change order, an offer letter or a plan is not one.
create or replace function _sig_website_only(e sig_envelopes) returns boolean
language sql immutable set search_path = public as $$
  select coalesce(e.source_stack, '') = 'payroll'
      or coalesce(e.source_kind, '') ~ '^(invoice|ap_|accounts_payable|payment|journal|budget_transfer|payroll|pay_run|pay_adjustment|vendor_bank|bank_|direct_deposit)'
$$;
revoke all on function _sig_website_only(sig_envelopes) from public, anon, authenticated;

-- The signer row of the signed-in person whose turn it is on an envelope out for signature, or null.
create or replace function _sig_my_turn(p_envelope uuid) returns sig_recipients
language sql stable security definer set search_path = public as $$
  select r.* from sig_recipients r join sig_envelopes e on e.id = r.envelope
   where r.envelope = p_envelope and r.person = current_person_id() and current_person_id() is not null
     and r.role = 'Signer' and r.status in ('Notified', 'Viewed') and e.status = 'Sent'
     and (e.expires_at is null or e.expires_at > now())
     and not exists (select 1 from sig_recipients x where x.envelope = e.id and x.role = 'Signer' and x.step < r.step and x.status <> 'Signed')
   order by r.step limit 1
$$;
revoke all on function _sig_my_turn(uuid) from public, anon, authenticated;

-- ---------------------------------------------------------------- one way to record a signature
-- What a signer filled in, checked as the signing page checks it (0204): null when it is complete.
create or replace function _sig_values_problem(r sig_recipients, p_values jsonb) returns text
language plpgsql stable security definer set search_path = public as $$
declare missing text; vals jsonb := coalesce(p_values -> 'fields', '{}');
begin
  if coalesce(p_values ->> 'signature_png', '') !~ '^data:image/png;base64,[A-Za-z0-9+/=]+$' or length(p_values ->> 'signature_png') > 300000 then
    return 'Type or draw your signature.'; end if;
  if coalesce(p_values ->> 'method', '') not in ('typed', 'drawn') then return 'Type or draw your signature.'; end if;
  if exists (select 1 from sig_fields where recipient = r.id and kind = 'Initials')
     and (coalesce(p_values ->> 'initials_png', '') !~ '^data:image/png;base64,[A-Za-z0-9+/=]+$' or length(p_values ->> 'initials_png') > 150000) then
    return 'Add your initials.'; end if;
  select string_agg(coalesce(fx.label, fx.kind), ', ') into missing from sig_fields fx
   where fx.recipient = r.id and fx.required and fx.kind in ('Text', 'Checkbox')
     and nullif(trim(coalesce(vals ->> fx.id::text, '')), '') is null;
  if missing is not null then return 'Fill in: ' || missing || '.'; end if;
  return null;
end $$;
revoke all on function _sig_values_problem(sig_recipients, jsonb) from public, anon, authenticated;

-- Records a signer's signature: the signing page's own steps (0204), shared by the link and the phone. p_how names
-- how it was signed when it was not by the link ('phone': on the K12 Stack app, confirmed with Face ID).
create or replace function _sig_submit(r sig_recipients, p_values jsonb, p_how text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare e sig_envelopes; f sig_fields; v text; bad text; rq jsonb := _sig_request(); today text; vals jsonb := coalesce(p_values -> 'fields', '{}');
begin
  select * into e from sig_envelopes where id = r.envelope for update;
  select * into r from sig_recipients where id = r.id;
  if e.status <> 'Sent' or r.status not in ('Notified', 'Viewed') then return jsonb_build_object('allowed', false, 'reason', 'This envelope isn''t waiting on your signature.'); end if;
  if exists (select 1 from sig_recipients x where x.envelope = e.id and x.role = 'Signer' and x.step < r.step and x.status <> 'Signed') then
    return jsonb_build_object('allowed', false, 'reason', 'Someone signs before you. You''ll get an email when it''s your turn.'); end if;
  if r.consent_at is null then return jsonb_build_object('allowed', false, 'reason', 'Agree to use electronic records and signatures first.'); end if;
  bad := _sig_values_problem(r, p_values);
  if bad is not null then return jsonb_build_object('allowed', false, 'reason', bad); end if;
  today := to_char(now() at time zone _tz(), 'MM/DD/YYYY');
  for f in select * from sig_fields where recipient = r.id loop
    v := case f.kind when 'Signature' then 'signed' when 'Initials' then 'initialed' when 'Date signed' then today when 'Name' then r.name
                     when 'Checkbox' then case when lower(coalesce(vals ->> f.id::text, '')) in ('true', 'yes', 'on', '1', 'x') then 'X' end
                     else nullif(left(trim(coalesce(vals ->> f.id::text, '')), 500), '') end;
    update sig_fields set value = v, filled_at = now() where id = f.id;
  end loop;
  update sig_recipients set status = 'Signed', signed_at = now(), signature_png = p_values ->> 'signature_png', initials_png = nullif(p_values ->> 'initials_png', ''),
         signature_method = p_values ->> 'method', signed_name = coalesce(nullif(left(trim(p_values ->> 'typed_name'), 120), ''), r.name),
         signed_ip = nullif(rq ->> 'ip', ''), signed_agent = nullif(rq ->> 'agent', ''), verified_until = null
   where id = r.id;
  perform _sig_log(e.id, 'signed', format('%s signed (%s signature, SHA-256 %s)', r.name, p_values ->> 'method', _sig_hash(p_values ->> 'signature_png'))
    || case p_how when 'phone' then ' on the K12 Stack app, confirmed with Face ID' else '' end, r.id, r.name);
  perform _publish('core.signature.signed', jsonb_build_object('envelope', e.id, 'recipient', r.id, 'title', e.title,
    'source', jsonb_build_object('stack', e.source_stack, 'kind', e.source_kind, 'id', e.source_id, 'ref', e.source_ref)), null);
  if not exists (select 1 from sig_recipients x where x.envelope = e.id and x.role = 'Signer' and x.step = r.step and x.status <> 'Signed') then
    perform _sig_advance(e.id);
  end if;
  return jsonb_build_object('allowed', true, 'completed', (select status from sig_envelopes where id = e.id) = 'Completed');
end $$;
revoke all on function _sig_submit(sig_recipients, jsonb, text) from public, anon, authenticated;

-- The signing page submits through the same steps; what it checks and says is unchanged.
create or replace function public_signature_submit(p_token text, p_values jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare r sig_recipients := _sig_by_token(p_token);
begin
  if _sig_link_state(r) <> 'ok' or not _sig_proved(r) or r.role <> 'Signer' then return jsonb_build_object('allowed', false, 'reason', 'This link can''t be used to sign now.'); end if;
  return _sig_submit(r, p_values);
end $$;

-- ---------------------------------------------------------------- the to-do: a document waiting on your signature
create or replace function signature_todo(p_args jsonb) returns table (key text, title text, detail text, due date, link text)
language sql stable security definer set search_path = public as $$
  select distinct on (e.id)
         case when _sig_website_only(e) then 'website:' else 'sign:' end || e.id::text,
         'Sign: ' || e.title,
         concat_ws(' · ', 'From ' || (select full_name from people where id = e.created_by), 'You sign as ' || nullif(r.title, ''),
                   case when _sig_website_only(e) then 'Signed on the K12 Stack website' end),
         (e.expires_at at time zone _tz())::date,
         '#/signatures?e=' || e.id
    from sig_recipients r join sig_envelopes e on e.id = r.envelope
   where current_person_id() is not null and r.person = current_person_id() and r.role = 'Signer' and r.status in ('Notified', 'Viewed')
     and e.status = 'Sent' and (e.expires_at is null or e.expires_at > now())
     and not exists (select 1 from sig_recipients x where x.envelope = e.id and x.role = 'Signer' and x.step < r.step and x.status <> 'Signed')
   order by e.id, r.step
$$;
revoke all on function signature_todo(jsonb) from public, anon, authenticated;
select _register_provider('todo', 'core.signatures', 'core', 'signature_todo(jsonb)', 'Documents waiting on your signature');

-- The card behind it: where the document stands, and whether the phone may sign it.
create or replace function signature_todo_review(p_args jsonb) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare e sig_envelopes; r sig_recipients; id_ uuid; web boolean; nxt text; reasons jsonb;
begin
  begin id_ := split_part(p_args ->> 'key', ':', 2)::uuid; exception when others then return null; end;
  r := _sig_my_turn(id_);
  if r.id is null then return null; end if;
  select * into e from sig_envelopes where id = id_;
  web := _sig_website_only(e);
  select string_agg(x.name, ', ' order by x.name) into nxt from sig_recipients x
   where x.envelope = e.id and x.role = 'Signer' and x.status <> 'Signed'
     and x.step = (select min(y.step) from sig_recipients y where y.envelope = e.id and y.role = 'Signer' and y.step > r.step);
  reasons := jsonb_build_array(
    jsonb_build_object('name', 'Your turn', 'ok', true,
      'text', case when exists (select 1 from sig_recipients x where x.envelope = e.id and x.role = 'Signer' and x.step < r.step)
                   then 'Everyone who signs before you has signed.' else 'You are the first to sign.' end),
    case when web then jsonb_build_object('name', 'Where it is signed', 'ok', false,
                         'text', 'This paper moves money, so it is signed on the K12 Stack website, where the district keeps its tighter security for money.',
                         'fix', 'Open it on the website to sign.')
         else jsonb_build_object('name', 'Where it is signed', 'ok', true, 'text', 'You can sign it here, with Face ID.') end,
    case when r.consent_at is not null then jsonb_build_object('name', 'Signing electronically', 'ok', true, 'text', 'You agreed to use electronic records and signatures.')
         else jsonb_build_object('name', 'Signing electronically', 'ok', null, 'text', 'Read the district''s words on signing electronically, and agree if you do.',
                'fix', 'You agree before you sign. You can decline instead.') end,
    case when _sig_chain_ok(e.id) then jsonb_build_object('name', 'Audit trail', 'ok', true, 'text', 'Every step so far is recorded, and the record checks out.')
         else jsonb_build_object('name', 'Audit trail', 'ok', false, 'text', 'The envelope''s audit trail does not check out.', 'fix', 'Ask the sender to void it and send it again.') end);
  return jsonb_build_object(
    'facts', jsonb_build_array(
      jsonb_build_array('Document', e.title),
      jsonb_build_array('From', (select full_name from people where id = e.created_by)),
      jsonb_build_array('You sign as', coalesce(nullif(r.title, ''), r.name)),
      jsonb_build_array('Signed so far', format('%s of %s', (select count(*) from sig_recipients x where x.envelope = e.id and x.role = 'Signer' and x.status = 'Signed'),
                                                          (select count(*) from sig_recipients x where x.envelope = e.id and x.role = 'Signer'))),
      jsonb_build_array('Signing closes', to_char(e.expires_at at time zone _tz(), 'FMMon FMDD, YYYY'))),
    'rec', _review_rec(reasons, 'Ready to sign', 'Read it before you sign', case when web then 'Sign it on the website' else 'Do not sign yet' end),
    'next', case when nxt is not null then jsonb_build_object('who', nxt, 'mine', false, 'text', 'After you sign, it goes to ' || nxt || '.')
                 else jsonb_build_object('who', (select full_name from people where id = e.created_by), 'mine', false,
                                         'text', 'You are the last to sign. Then the signed copy is sealed and sent to everyone.') end);
end $$;
revoke all on function signature_todo_review(jsonb) from public, anon, authenticated;
select _register_provider('review', 'core.signatures', 'core', 'signature_todo_review(jsonb)', 'Signing a document');

-- ---------------------------------------------------------------- signing with Face ID
alter table release_challenges add column if not exists approval_values jsonb;

-- The department approvals the phone takes with Face ID (0273, 0298), and now signing a document that waits on you,
-- your own weekly timesheet, and a supplemental agreement offered to you (TEC 21.4045).
create or replace function _face_id_step(p_source text, p_key text) returns text
language sql immutable set search_path = public as $$
  select case
    when p_source = 'finance.needs_me' and split_part(p_key, ':', 1) = 'Approve a requisition' then 'approve_requisition'
    when p_source = 'finance.expense_reports' then 'decide_expense_report'
    when p_source = 'capital.pay_apps' and split_part(p_key, ':', 1) = 'Certify' then 'certify_pay_app'
    when p_source = 'capital.pay_apps' and split_part(p_key, ':', 1) = 'Approve' then 'approve_pay_app'
    when p_source = 'transportation.trips' and p_key like 'tr-trip:%:approve' then 'tr_decide_trip'
    when p_source = 'technology.requisitions' and split_part(p_key, ':', 1) = 'Approve a department purchase' then 'approve_department_requisition'
    when p_source = 'core.signatures' and split_part(p_key, ':', 1) = 'sign' then 'signature_sign_app'
    when p_source = 'people.timesheet_sign' and split_part(p_key, ':', 1) = 'timesheet' then 'submit_timesheet'
    when p_source = 'learning.agreements' and split_part(p_key, ':', 1) = 'agreement' then 'respond_supplemental_agreement'
  end
$$;
revoke all on function _face_id_step(text, text) from public, anon, authenticated;

-- Records the person's signature once the payment-release service has checked the phone's Face ID signature.
create or replace function _sig_sign_verified(c release_challenges) returns jsonb
language plpgsql security definer set search_path = public as $$
declare id_ uuid; r sig_recipients; e sig_envelopes;
begin
  begin id_ := split_part(c.approval_key, ':', 2)::uuid; exception when others then
    return jsonb_build_object('allowed', false, 'reason', 'That Face ID check is not for a document. Nothing was signed.'); end;
  if c.person is distinct from current_person_id() then
    return jsonb_build_object('allowed', false, 'reason', 'That Face ID check was made for someone else. Nothing was signed.'); end if;
  r := _sig_my_turn(id_);
  if r.id is null then
    return refuse('core.signatures.sign', 'This document isn''t waiting on your signature now. It may already be signed, or closed.', id_::text); end if;
  select * into e from sig_envelopes where id = id_;
  if _sig_website_only(e) then
    return refuse('core.signatures.sign', 'This document is signed on the K12 Stack website, where the district keeps its tighter security for money. Nothing was signed.', id_::text); end if;
  return _sig_submit(r, coalesce(c.approval_values, '{}'), 'phone');
end $$;
revoke all on function _sig_sign_verified(release_challenges) from public, anon, authenticated;

-- Runs the approval as the person, once the payment-release service has checked the phone's signature (0273, 0298).
create or replace function _approval_verified(c release_challenges) returns jsonb
language plpgsql security definer set search_path = public as $$
declare step text := _face_id_step(c.approval_source, c.approval_key);
        id_ text := substr(c.approval_key, position(':' in c.approval_key) + 1); out jsonb;
begin
  if step = 'tr_decide_trip' then id_ := split_part(c.approval_key, ':', 2); end if;
  if c.approval_source = 'finance.expense_reports' and position(':' in c.approval_key) = 0 then id_ := c.approval_key; end if;
  out := case step
    when 'approve_requisition' then approve_requisition(id_)
    when 'decide_expense_report' then decide_expense_report(id_, true, c.approval_note)
    when 'certify_pay_app' then certify_pay_app(id_)
    when 'approve_pay_app' then approve_pay_app(id_)
    when 'tr_decide_trip' then tr_decide_trip(id_, true, c.approval_note)
    when 'approve_department_requisition' then approve_department_requisition(id_, c.approval_note)
    when 'signature_sign_app' then _sig_sign_verified(c)
    when 'submit_timesheet' then _timesheet_sign_verified(c)
    when 'respond_supplemental_agreement' then _agreement_sign_verified(c)
  end;
  if coalesce((out ->> 'allowed')::boolean, true) then
    perform write_audit('approval.face_id', 'Allowed', format('%s %s', c.approval_source, c.approval_key));
    out := coalesce(out, '{}'::jsonb) || jsonb_build_object('allowed', true, 'face_id', true);
  end if;
  return out;
end $$;
revoke all on function _approval_verified(release_challenges) from public, anon, authenticated;

-- The phone's first step: the person's own entries are checked, then the one-time challenge their phone signs after
-- Face ID (approval_challenge, 0273). The entries wait with the challenge; nothing is signed until the district has
-- checked the phone's signature. p_values is what the signing page submits: {signature_png, initials_png?, method,
-- typed_name?, fields: {<field id>: value}}.
create or replace function signature_challenge(p_envelope uuid, p_values jsonb, p_phone uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare r sig_recipients; e sig_envelopes; bad text; out jsonb;
begin
  if current_person_id() is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in first. Then try again.'); end if;
  r := _sig_my_turn(p_envelope);
  if r.id is null then
    return refuse('core.signatures.sign', 'This document isn''t waiting on your signature now. It may already be signed, or someone signs before you.', p_envelope::text); end if;
  select * into e from sig_envelopes where id = p_envelope;
  if _sig_website_only(e) then
    return refuse('core.signatures.sign', 'This document is signed on the K12 Stack website, where the district keeps its tighter security for money. Open it there to sign.', p_envelope::text); end if;
  if r.consent_at is null then
    return refuse('core.signatures.sign', 'Agree to use electronic records and signatures first. Then sign again.', p_envelope::text); end if;
  bad := _sig_values_problem(r, coalesce(p_values, '{}'));
  if bad is not null then return refuse('core.signatures.sign', bad || ' Then sign again.', p_envelope::text); end if;
  out := approval_challenge('core.signatures', 'sign:' || e.id::text, null, p_phone);
  if coalesce((out ->> 'allowed')::boolean, false) then
    update release_challenges set approval_values = p_values where id = (out ->> 'challenge')::uuid;
  end if;
  return out;
end $$;
grant execute on function signature_challenge(uuid, jsonb, uuid) to authenticated;
revoke execute on function signature_challenge(uuid, jsonb, uuid) from public, anon;

-- ================================================================ every other paper that waits on a signature
-- Thomas, Dec 22: "If a signature is needed it shows up in the task list." Besides the envelopes above, a person signs
-- their own weekly timesheet (HR 0020) and a supplemental agreement offered to them (Learning 0079, TEC 21.4045); both
-- are signed on the phone with Face ID, through the record's own function. Five papers of Business and Finance, Payroll
-- and state reporting show in the signer's list too, and are signed on the website (Thomas, Dec 16 and Dec 19).

-- Whether the district has a stack turned on (a module id, as core_providers and org_stacks name it).
create or replace function _stack_on(p_module text) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from org_stacks where org_id = current_org() and stack_id = p_module)
$$;
revoke all on function _stack_on(text) from public, anon, authenticated;

-- ---------------------------------------------------------------- your weekly timesheet
-- A week that has ended, still open or sent back, in the last seven weeks: the weeks the website's My HR offers to
-- sign. Due the day the supervisor's approval is due (hr_time_approval_days after the week, as the time sweep sets it),
-- so payroll can pay it on time.
create or replace function timesheet_sign_todo(p_args jsonb) returns table (key text, title text, detail text, due date, link text)
language sql stable security definer set search_path = public as $$
  select 'timesheet:' || t.week_start::text,
         'Sign: your timesheet for the week of ' || to_char(t.week_start, 'FMMon FMDD'),
         concat_ws(' · ', trim_scale(t.regular_hours + t.overtime_hours)::text || ' hours',
                   case when t.status = 'Returned' then 'Sent back to you' || coalesce(': ' || t.decision_note, '') end,
                   case when jsonb_array_length(t.exceptions) > 0 then 'Ask your supervisor to fix the punches' end,
                   'Signing sends it to your supervisor to approve'),
         t.week_start + 7 + hr_setting_int('hr_time_approval_days', 2),
         '#/hr/my-hr'
    from timesheets t
   where current_person_id() is not null and t.person = current_person_id()
     and _hr_time_employee(t.person) is null
     and t.status in ('Open', 'Returned')
     and t.week_start + 7 <= _hr_local_today()
     and t.week_start >= _hr_week_start(_hr_local_today()) - 49
$$;
revoke all on function timesheet_sign_todo(jsonb) from public, anon, authenticated;
select _register_provider('todo', 'people.timesheet_sign', 'people', 'timesheet_sign_todo(jsonb)', 'Your timesheets to sign');

-- The week of a timesheet key, or null.
create or replace function _timesheet_key_week(p_key text) returns date
language plpgsql immutable set search_path = public as $$
begin
  if split_part(p_key, ':', 1) <> 'timesheet' then return null; end if;
  return split_part(p_key, ':', 2)::date;
exception when others then return null;
end $$;
revoke all on function _timesheet_key_week(text) from public, anon, authenticated;

create or replace function timesheet_sign_review(p_args jsonb) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare wk date := _timesheet_key_week(p_args ->> 'key'); t timesheets; sup text; reasons jsonb;
begin
  if wk is null or current_person_id() is null then return null; end if;
  select * into t from timesheets where person = current_person_id() and week_start = wk;
  if not found then return null; end if;
  sup := (select full_name from people where id = hr_supervisor(t.person));
  reasons := jsonb_build_array(
    jsonb_build_object('name', 'The week has ended', 'ok', true, 'text', format('The week of %s ended on %s.', to_char(wk, 'FMMon FMDD'), to_char(wk + 6, 'FMMon FMDD'))),
    case when jsonb_array_length(t.exceptions) = 0 then jsonb_build_object('name', 'Clock-ins and clock-outs', 'ok', true, 'text', 'Every clock-in has its clock-out.')
         else jsonb_build_object('name', 'Clock-ins and clock-outs', 'ok', null, 'text', t.exceptions ->> 0,
                                 'fix', 'Ask your supervisor to fix it. Your supervisor can''t approve the week until it is fixed.') end,
    case when t.status = 'Returned' then jsonb_build_object('name', 'Sent back', 'ok', null, 'text', 'Your supervisor sent it back' || coalesce(': ' || t.decision_note, '.'),
                                                         'fix', 'Read the note, then sign it again.')
         else jsonb_build_object('name', 'Where it is signed', 'ok', true, 'text', 'You can sign it here, with Face ID.') end);
  return jsonb_build_object(
    'facts', jsonb_build_array(
      jsonb_build_array('Week', format('%s to %s', to_char(wk, 'FMMon FMDD'), to_char(wk + 6, 'FMMon FMDD, YYYY'))),
      jsonb_build_array('Hours', trim_scale(t.regular_hours + t.overtime_hours)::text),
      jsonb_build_array('Overtime', trim_scale(t.overtime_hours)::text),
      jsonb_build_array('Status', t.status)),
    'rec', _review_rec(reasons, 'Ready to sign', 'Read it before you sign', 'Do not sign yet'),
    'next', jsonb_build_object('who', coalesce(sup, 'Human Resources'), 'mine', false,
                               'text', 'After you sign, it goes to ' || coalesce(sup, 'Human Resources') || ' to approve. Payroll pays the approved hours.'));
end $$;
revoke all on function timesheet_sign_review(jsonb) from public, anon, authenticated;
select _register_provider('review', 'people.timesheet_sign', 'people', 'timesheet_sign_review(jsonb)', 'Signing your timesheet');

-- Signs the week as the person, once the payment-release service has checked the phone's Face ID signature.
create or replace function _timesheet_sign_verified(c release_challenges) returns jsonb
language plpgsql security definer set search_path = public as $$
declare wk date := _timesheet_key_week(c.approval_key); t timesheets;
begin
  if c.person is distinct from current_person_id() then
    return jsonb_build_object('allowed', false, 'reason', 'That Face ID check was made for someone else. Nothing was signed.'); end if;
  select * into t from timesheets where person = current_person_id() and week_start = wk;
  if wk is null or not found or t.status not in ('Open', 'Returned') then
    return refuse('people.timesheet.submit', 'This week isn''t waiting on your signature now. It may already be signed.', coalesce(wk::text, c.approval_key)); end if;
  return submit_timesheet(wk);
end $$;
revoke all on function _timesheet_sign_verified(release_challenges) from public, anon, authenticated;

-- ---------------------------------------------------------------- a supplemental agreement offered to you
-- TEC 21.4045: only the teacher signs their own. Due the day the agreement starts.
create or replace function agreement_sign_todo(p_args jsonb) returns table (key text, title text, detail text, due date, link text)
language sql stable security definer set search_path = public as $$
  select 'agreement:' || a.id::text,
         'Sign: supplemental agreement, ' || left(a.description, 80),
         concat_ws(' · ', 'From ' || (select full_name from people where id = a.offered_by),
                   format('%s to %s', to_char(a.starts_on, 'FMMon FMDD'), to_char(a.ends_on, 'FMMon FMDD, YYYY')),
                   nullif(a.compensation, ''), 'You may decline'),
         a.starts_on,
         '#/learning/library'
    from supplemental_agreements a
   where current_person_id() is not null and a.teacher = current_person_id() and a.status = 'offered'
$$;
revoke all on function agreement_sign_todo(jsonb) from public, anon, authenticated;
select _register_provider('todo', 'learning.agreements', 'learning', 'agreement_sign_todo(jsonb)', 'Supplemental agreements to sign');

create or replace function _agreement_key_id(p_key text) returns uuid
language plpgsql immutable set search_path = public as $$
begin
  if split_part(p_key, ':', 1) <> 'agreement' then return null; end if;
  return split_part(p_key, ':', 2)::uuid;
exception when others then return null;
end $$;
revoke all on function _agreement_key_id(text) from public, anon, authenticated;

create or replace function agreement_sign_review(p_args jsonb) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare a supplemental_agreements; who text; reasons jsonb;
begin
  select * into a from supplemental_agreements where id = _agreement_key_id(p_args ->> 'key') and teacher = current_person_id() and status = 'offered';
  if not found then return null; end if;
  who := (select full_name from people where id = a.offered_by);
  reasons := jsonb_build_array(
    jsonb_build_object('name', 'Your choice', 'ok', null, 'text',
      'TEC 21.4045: you can''t be required to use planning time to create or select materials that first cover the TEKS unless you sign an agreement like this. You may decline.',
      'fix', 'Read the work, the dates and the pay before you sign.'),
    case when nullif(a.extra_duties, '') is not null then jsonb_build_object('name', 'Extra duties', 'ok', null, 'text', a.extra_duties)
         else jsonb_build_object('name', 'Extra duties', 'ok', true, 'text', 'No extra duties are listed.') end,
    jsonb_build_object('name', 'Where it is signed', 'ok', true, 'text', 'You can sign it here, with Face ID.'));
  return jsonb_build_object(
    'facts', jsonb_build_array(
      jsonb_build_array('The work', a.description),
      jsonb_build_array('From', who),
      jsonb_build_array('Dates', format('%s to %s', to_char(a.starts_on, 'FMMon FMDD'), to_char(a.ends_on, 'FMMon FMDD, YYYY'))),
      jsonb_build_array('Pay', coalesce(nullif(a.compensation, ''), 'None listed'))),
    'rec', _review_rec(reasons, 'Ready to sign', 'Read it before you sign', 'Do not sign yet'),
    'next', jsonb_build_object('who', who, 'mine', false, 'text', 'After you sign, ' || coalesce(who, 'the office that offered it') || ' is told, and the agreement is in effect from ' || to_char(a.starts_on, 'FMMon FMDD') || '.'));
end $$;
revoke all on function agreement_sign_review(jsonb) from public, anon, authenticated;
select _register_provider('review', 'learning.agreements', 'learning', 'agreement_sign_review(jsonb)', 'Signing a supplemental agreement');

-- Signs the agreement as the teacher once the district has checked the phone's Face ID signature. Face ID stands in for
-- the typed name: the person's own name is recorded, with how they signed.
create or replace function _agreement_sign_verified(c release_challenges) returns jsonb
language plpgsql security definer set search_path = public as $$
declare id_ uuid := _agreement_key_id(c.approval_key); out jsonb;
begin
  if c.person is distinct from current_person_id() then
    return jsonb_build_object('allowed', false, 'reason', 'That Face ID check was made for someone else. Nothing was signed.'); end if;
  if id_ is null then return jsonb_build_object('allowed', false, 'reason', 'That Face ID check is not for an agreement. Nothing was signed.'); end if;
  out := respond_supplemental_agreement(id_, true, (select full_name from people where id = current_person_id()));
  if coalesce((out ->> 'allowed')::boolean, false) then
    update supplemental_agreements set accepted_record = accepted_record || jsonb_build_object('signed_with', 'Face ID on the K12 Stack app')
     where id = id_;
  end if;
  return out;
end $$;
revoke all on function _agreement_sign_verified(release_challenges) from public, anon, authenticated;

-- ---------------------------------------------------------------- papers signed on the website
-- Each shows in its signer's own list with "Signed on the K12 Stack website" and a card saying who signs it and why it
-- is not signed on the phone. None takes Face ID: approval_challenge refuses them (_face_id_step has no step for them).
--   investment:<report>         each investment officer on the report date (sign_investment_report, 0136)
--   reconciliation:<statement>  someone with finance.bank.reconcile who didn't release, bank or receipt the money on it,
--                               once every line is matched and the bank and books agree (sign_reconciliation, 0105)
--   switch_over:<plan>          the chief over finance, once freeze, final import and tie-out are done (sign_cutover, 0141)
--   payroll_cutover:<run>       the chief over Payroll, on a parallel run with no differences (sign_payroll_cutover, 0149)
--   state_report:<run>:<part>   a Manager or above in the department that feeds the part, never whoever built the run
--                               (sign_report_part, 0145)
create or replace function signoff_todo(p_args jsonb) returns table (key text, title text, detail text, due date, link text)
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); st jsonb; s record; v_run text;
begin
  if me is null then return; end if;
  if _stack_on('finance') then
    return query
      select 'investment:' || r.id, 'Sign: investment report ' || r.id || ' for ' || to_char(r.period_start, 'FMMon FMDD') || ' to ' || to_char(r.period_end, 'FMMon FMDD, YYYY'),
             'Each investment officer on the report date signs it · Signed on the K12 Stack website', null::date, '#/business_office/investments'
        from investment_reports r
       where r.status = 'Prepared' and (r.snapshot -> 'officers') ? me::text
         and not exists (select 1 from investment_report_signatures x where x.report = r.id and x.person = me);
    if check_authority(me, 'finance.bank.reconcile', dept_for('accounts_payable')) is null then
      for s in select b.id, b.statement_date, coalesce(a.name, 'the bank account') as account from bank_statements b left join records a on a.id = b.bank_account
                where not exists (select 1 from reconciliations x where x.statement = b.id)
                order by b.statement_date desc, b.id limit 12 loop
        st := _reconciliation_state_all(s.id);
        continue when st ? 'error' or coalesce((st ->> 'signed')::boolean, false) or coalesce((st ->> 'unmatched')::int, 1) > 0
                   or coalesce((st ->> 'difference')::numeric, 1) <> 0;
        continue when not coalesce((st ->> 'small_office')::boolean, false)
                  and (me::text in (select jsonb_array_elements_text(_json_array(st -> 'released_by')))
                       or me::text in (select jsonb_array_elements_text(_json_array(st -> 'deposited_by')))
                       or me::text in (select jsonb_array_elements_text(_json_array(st -> 'received_by'))));
        key := 'reconciliation:' || s.id;
        title := format('Sign: bank reconciliation for %s, statement of %s', s.account, to_char(s.statement_date, 'FMMon FMDD, YYYY'));
        detail := 'Every line is matched and the bank and books agree · Signed on the K12 Stack website';
        due := null; link := '#/business_office/bank-reconciliation';
        return next;
      end loop;
    end if;
    if chief_over(me, dept_for('accounts_payable')) then
      return query
        select 'switch_over:' || p.id, 'Sign: cut-over checklist ' || p.id || ', switching over on ' || to_char(p.cutover_on, 'FMMon FMDD, YYYY'),
               'Freeze, final import and tie-out are done · The chief over finance signs it · Signed on the K12 Stack website',
               (select x.due_on from cutover_steps x where x.plan = p.id and x.n = 4), '#/business_office/switching-over'
          from cutover_plans p
         where p.status = 'Open'
           and not exists (select 1 from cutover_steps x where x.plan = p.id and x.n < 4 and x.done_at is null);
    end if;
  end if;
  if _stack_on('payroll') and chief_over(me, 'payroll') and check_authority(me, 'payroll.cutover.sign', 'payroll') is null
     and not exists (select 1 from payroll_cutover where signed_at is not null) then
    select r.id into v_run from pay_runs r where exists (select 1 from payroll_register_lines l where l.pay_date = r.pay_date)
     order by r.pay_date desc, r.id desc limit 1;
    if v_run is not null and jsonb_array_length(coalesce(compare_pay_run(v_run) -> 'differences', '[1]')) = 0 then
      key := 'payroll_cutover:' || v_run;
      title := 'Sign: payroll cut-over on parallel run ' || v_run;
      detail := 'The run matches the old system''s register · The chief over Payroll signs it · Signed on the K12 Stack website';
      due := null; link := '#/business_office/payroll?run=' || v_run;
      return next;
    end if;
  end if;
  return query
    select 'state_report:' || r.id::text || ':' || f.feed_key, 'Sign: ' || c.name || ', ' || f.label,
           format('Built %s · A manager in the department that feeds it signs · Signed on the K12 Stack website', to_char(r.built_at at time zone _tz(), 'FMMon FMDD')),
           null::date, '#/core/reporting'
      from report_runs r join report_collections c on c.id = r.collection and not c.fixture
      join report_collection_feeds f on f.collection = r.collection
     where r.status = 'Checked'
       and not exists (select 1 from report_signoffs x where x.run = r.id and x.feed_key = f.feed_key)
       and check_authority(me, 'core.report.sign', coalesce(dept_for(f.department_work), f.department_work), null, array[r.built_by]) is null;
end $$;
revoke all on function signoff_todo(jsonb) from public, anon, authenticated;
select _register_provider('todo', 'core.signoffs', 'core', 'signoff_todo(jsonb)', 'Papers you sign on the website');

-- The card: what it is, who signs it, and why it is signed on the website, not the phone.
create or replace function signoff_review(p_args jsonb) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare k text := p_args ->> 'key'; kind text := split_part(k, ':', 1); item jsonb; who text; why text; after text; paper text;
begin
  select to_jsonb(x) into item from signoff_todo('{}') x where x.key = k;
  if item is null then return null; end if;
  case kind
    when 'investment' then
      paper := 'The investment report'; who := 'Each investment officer on the report date signs it.';
      why := 'It is Business and Finance''s paper, so it is signed on the K12 Stack website, where the district keeps its tighter security for money.';
      after := 'When every officer has signed, it is delivered to the board and the superintendent.';
    when 'reconciliation' then
      paper := 'The bank reconciliation'; who := 'Someone in the business office who didn''t release, bank or write receipts for the money on this statement signs it.';
      why := 'It is Business and Finance''s paper, so it is signed on the K12 Stack website, where the district keeps its tighter security for money.';
      after := 'Signing records the reconciliation for good. A signed reconciliation is final.';
    when 'switch_over' then
      paper := 'The cut-over checklist'; who := 'The chief over finance signs off the cut-over.';
      why := 'It is Business and Finance''s paper, so it is signed on the K12 Stack website, where the district keeps its tighter security for money.';
      after := 'Signing files the checklist as a sealed document. The district then works in K12 Stack.';
    when 'payroll_cutover' then
      paper := 'The payroll cut-over'; who := 'The chief over Payroll signs the cut-over.';
      why := 'Payroll''s steps are signed on the K12 Stack website, where the district keeps its tighter security for Business and Finance.';
      after := 'Then the chief over Payroll can turn real pay releases on.';
    else
      paper := 'A part of a state report'; who := 'A manager or above in the department that feeds this part signs it, never whoever built the run.';
      why := 'A state report is sealed and filed from the website, so its parts are signed there too.';
      after := 'When every part is signed, a manager seals the file and records the agency''s receipt.';
  end case;
  return jsonb_build_object(
    'facts', jsonb_build_array(jsonb_build_array('Paper', item ->> 'title'), jsonb_build_array('Who signs', who), jsonb_build_array('Where', 'The K12 Stack website')),
    'rec', _review_rec(jsonb_build_array(
      jsonb_build_object('name', 'Your signature', 'ok', true, 'text', paper || ' is waiting on your signature.'),
      jsonb_build_object('name', 'Where it is signed', 'ok', false, 'text', why, 'fix', 'Open it on the website to sign.')),
      'Ready to sign', 'Read it before you sign', 'Sign it on the website'),
    'next', jsonb_build_object('who', null, 'mine', false, 'text', after));
end $$;
revoke all on function signoff_review(jsonb) from public, anon, authenticated;
select _register_provider('review', 'core.signoffs', 'core', 'signoff_review(jsonb)', 'A paper signed on the website');

select _hand_functions_to_app();
