-- 0273: department approvals on the phone take Face ID; releasing payment moves back to the website (2026-12-20).
--
-- Thomas, Dec 19: "Releasing the payment should be done on the website. Approval from the department should be face
-- ID. Once it hits business and finance it's got to be on the site so I can have better security parameters".
--
--   * Releasing a payment run from the phone (0251) stops: release_challenge says it is done on the website. The
--     phone still shows where a run stands and who has it next.
--   * A department's money approval taken on the phone is proved the way a phone release was: the phone's Secure
--     Enclave key signs a one-time challenge only after Face ID, the district's payment-release service checks the
--     signature against the key on file for that person and phone, and only then does the approval run, as the person,
--     through the stack's own function with every rule it has. The steps it covers:
--       - approving a requisition (finance.needs_me "Approve a requisition"): approve_requisition
--       - approving a mileage or expense report (finance.expense_reports): decide_expense_report
--       - certifying and approving a contractor's pay application (capital.pay_apps): certify_pay_app, approve_pay_app
--       - approving a field or extracurricular trip, which sets its cost aside (transportation.trips): tr_decide_trip
--     Returning or denying one does not move money and needs no Face ID. The website's own buttons are as they were.
--   * Business and Finance's own steps stay on the website: the phone offers none of them (app side).
--   * Anyone on staff may add a phone for Face ID approvals; a new phone still waits phone_release_wait_hours.

-- ---------------------------------------------------------------- a challenge for an approval
alter table release_challenges alter column run drop not null;
alter table release_challenges alter column total drop not null;
alter table release_challenges alter column invoices drop not null;
alter table release_challenges add column if not exists approval_source text;
alter table release_challenges add column if not exists approval_key text;
alter table release_challenges add column if not exists approval_note text;
alter table release_challenges drop constraint if exists release_challenges_one_kind;
alter table release_challenges add constraint release_challenges_one_kind check ((run is null) <> (approval_source is null));

-- The department approvals the phone takes with Face ID, and the stack's own function each runs.
create or replace function _face_id_step(p_source text, p_key text) returns text
language sql immutable set search_path = public as $$
  select case
    when p_source = 'finance.needs_me' and split_part(p_key, ':', 1) = 'Approve a requisition' then 'approve_requisition'
    when p_source = 'finance.expense_reports' then 'decide_expense_report'
    when p_source = 'capital.pay_apps' and split_part(p_key, ':', 1) = 'Certify' then 'certify_pay_app'
    when p_source = 'capital.pay_apps' and split_part(p_key, ':', 1) = 'Approve' then 'approve_pay_app'
    when p_source = 'transportation.trips' and p_key like 'tr-trip:%:approve' then 'tr_decide_trip'
  end
$$;
revoke all on function _face_id_step(text, text) from public, anon, authenticated;

-- ---------------------------------------------------------------- who may add a phone
create or replace function _may_add_face_id_phone(p uuid) returns boolean language sql stable security definer set search_path = public as $$
  select p is not null and exists (select 1 from people where id = p and active and level between 1 and 5)
$$;
revoke all on function _may_add_face_id_phone(uuid) from public, anon, authenticated;

create or replace function release_key_status() returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    -- Releasing a payment run is done on the website (Thomas, Dec 19).
    'may_release', false,
    'may_approve', _may_add_face_id_phone(current_person_id()),
    'wait_hours', coalesce(setting_num('phone_release_wait_hours'), 24),
    'keys', coalesce((select jsonb_agg(jsonb_build_object('id', k.id, 'device', k.device, 'added_at', k.added_at,
                                         'usable_from', k.usable_from, 'ready', k.usable_from <= now()) order by k.added_at)
                        from release_keys k
                       where k.org_id = current_org() and k.person = current_person_id() and k.removed_at is null), '[]'))
$$;

do $do$
declare def text := pg_get_functiondef('register_release_key(text, text, uuid)'::regprocedure);
        old_check text := $s$if check_authority(me, 'finance.payment.release', dept_for('accounts_payable'), null, '{}') is not null then
    return refuse('finance.payment.release', 'Only people who release payment runs can add a phone for it. Ask Finance if you should be one of them.', null);$s$;
begin
  if position(old_check in def) = 0 then raise exception '0273: register_release_key is not the function this migration expects'; end if;
  def := replace(def, old_check, $s$if not _may_add_face_id_phone(me) then
    return refuse('finance.payment.release', 'Only district staff can add a phone for Face ID approvals. Approve on the website instead.', null);$s$);
  def := replace(def, 'Sign in first. Then open the payment run again.', 'Sign in first. Then try again.');
  def := replace(def, 'You already have three phones that can release payments. Remove one first.', 'You already have three phones for Face ID approvals. Remove one first.');
  def := replace(def, 'This phone can now release payment runs with your Face ID.', 'This phone can now approve with your Face ID.');
  def := replace(def, 'This phone can release payment runs with your Face ID from %s. Until then, release them on the website.',
                      'This phone can approve with your Face ID from %s. Until then, approve on the website.');
  execute def;
end $do$;

do $do$
declare def text := pg_get_functiondef('remove_release_key(uuid)'::regprocedure);
begin
  execute replace(def, 'This phone can no longer release payment runs.', 'This phone can no longer approve with your Face ID.');
end $do$;

update notification_topics set label = 'A phone was added or removed for Face ID approvals',
       subject = 'A phone was added for Face ID approvals',
       body = '{device} was {what} for approving with Face ID. {when} If this was not you, tell your supervisor.'
 where topic = 'finance.release_phone';
update notification_templates set subject = 'A phone was added for Face ID approvals',
       body = '{device} was {what} for approving with Face ID. {when} If this was not you, tell your supervisor.'
 where topic = 'finance.release_phone' and subject = 'A phone was added for releasing payments';

-- ---------------------------------------------------------------- releasing payment is on the website
create or replace function release_challenge(p_run text, p_key uuid) returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  return jsonb_build_object('allowed', false, 'website', true,
    'reason', 'Releasing a payment run is done on the website, where the district keeps its tighter security for Business and Finance. Nothing was released.');
end $$;

-- ---------------------------------------------------------------- the challenge for a department approval
create or replace function approval_challenge(p_source text, p_key text, p_note text, p_phone uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); k release_keys; step text := _face_id_step(p_source, p_key); review jsonb; cid uuid;
        nonce text := replace(gen_random_uuid()::text || gen_random_uuid()::text, '-', ''); expires timestamptz := now() + interval '2 minutes';
        body text; title text;
begin
  if me is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in first. Then try again.'); end if;
  if step is null then return jsonb_build_object('allowed', false, 'reason', 'That step does not take Face ID on the phone. Open it on the website.'); end if;
  select * into k from release_keys where id = p_phone and org_id = current_org();
  if not found or k.person <> me or k.removed_at is not null then
    return jsonb_build_object('allowed', false, 'reason', 'This phone is not set up for Face ID approvals. Add it again.', 'set_up', true);
  end if;
  if k.usable_from > now() then
    return jsonb_build_object('allowed', false, 'reason', format('This phone can approve with Face ID from %s. Until then, approve on the website.',
                                                                to_char(k.usable_from at time zone _tz(), 'FMMon FMDD at FMHH12:MI AM')), 'waiting', k.usable_from);
  end if;
  -- It must be on the person's own list, as the stack's card says, right now.
  review := my_work_review(p_source, p_key);
  if not coalesce((review ->> 'allowed')::boolean, false) then
    return jsonb_build_object('allowed', false, 'reason', coalesce(review ->> 'reason', 'That is not on your list. It may already be done.'));
  end if;
  title := coalesce(review -> 'item' ->> 'title', p_key);
  body := concat_ws('|', 'k12stack-approve-v1', current_org(), p_source, p_key, nonce, floor(extract(epoch from expires))::bigint);
  insert into release_challenges (person, key_id, approval_source, approval_key, approval_note, payload, expires_at)
    values (me, k.id, p_source, p_key, nullif(trim(coalesce(p_note, '')), ''), body, expires) returning id into cid;
  perform write_audit('approval.face_id_challenge', 'Allowed', format('%s %s %s', p_source, p_key, k.device));
  return jsonb_build_object('allowed', true, 'challenge', cid, 'payload', body, 'expires_at', expires, 'face_id', title);
end $$;
grant execute on function approval_challenge(text, text, text, uuid) to authenticated;
revoke execute on function approval_challenge(text, text, text, uuid) from public, anon;

-- Runs the approval as the person, once the payment-release service has checked the phone's signature.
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
  end;
  if coalesce((out ->> 'allowed')::boolean, true) then
    perform write_audit('approval.face_id', 'Allowed', format('%s %s', c.approval_source, c.approval_key));
    out := coalesce(out, '{}'::jsonb) || jsonb_build_object('allowed', true, 'face_id', true);
  end if;
  return out;
end $$;
revoke all on function _approval_verified(release_challenges) from public, anon, authenticated;

do $do$
declare def text := pg_get_functiondef('release_payment_run_verified(uuid)'::regprocedure);
        old_mark text := $s$  update release_challenges set used_at = now() where id = c.id;
  select * into k from release_keys where id = c.key_id;
  if k.removed_at is not null or k.person <> me then
    return jsonb_build_object('allowed', false, 'reason', 'This phone is not set up to release payments for you. Nothing was released.');
  end if;$s$;
begin
  if position(old_mark in def) = 0 then raise exception '0273: release_payment_run_verified is not the function this migration expects'; end if;
  def := replace(def, old_mark, old_mark || $s$
  -- A department approval (0273). A payment run's release is done on the website now.
  if c.approval_source is not null then return _approval_verified(c); end if;
  return jsonb_build_object('allowed', false, 'reason', 'Releasing a payment run is done on the website. Nothing was released.');$s$);
  execute def;
end $do$;

select _hand_functions_to_app();
