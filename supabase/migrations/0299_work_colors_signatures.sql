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

-- ---------------------------------------------------------------- the work list's time zone
create or replace function my_work() returns jsonb language plpgsql security definer set search_path = public as $$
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

-- The department approvals the phone takes with Face ID (0273, 0298), and now signing a document that waits on you.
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

select _hand_functions_to_app();
