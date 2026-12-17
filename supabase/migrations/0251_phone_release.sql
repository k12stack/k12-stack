-- 0251: release a payment run from the phone, with Face ID (2026-12-16).
--
-- Thomas: "Releasing payment should be fine too as long as all of the approvals are in place and a FACE ID is used to
-- verify the person releasing the payment is the correct person."
--
-- How the phone proves it is the right person:
--   1. The person adds this phone once (register_release_key). The phone makes a key inside its Secure Enclave that
--      only signs after Face ID, and only for the faces enrolled today (a new face added to the phone voids it). The
--      private key never leaves the phone; the district keeps the public half. The person is told a phone was added,
--      and the phone can release only after phone_release_wait_hours (24 unless the district changes it), so a phone
--      added by someone who learned a password cannot release that day.
--   2. To release, the phone asks for a challenge (release_challenge). The district checks the run first: still a
--      draft, every invoice approved (and second-approved where the district requires it), no bank or paperwork hold,
--      and the person may release it under the district's rules (not whoever entered, approved or created anything in
--      it). The challenge names the district, the run, its total, its invoices and a one-time number, and lasts two
--      minutes.
--   3. The phone shows what is being released, asks for Face ID, and signs the challenge. The district's
--      payment-release service checks the signature against the key on file for that person and phone
--      (release_proof_input, then _release_mark_verified, which only that service can call), and then the release runs
--      as the signed-in person (release_payment_run_verified), through release_payment_run with every rule it has.
--      If the run changed after the challenge (another invoice, another total), nothing is released.
--   Each challenge is used once. Every step is in the audit log, and the run records which phone released it.
--
-- The website's own release is as it was; whether it also needs a second check is the district's decision.

-- ---------------------------------------------------------------- the phones that may release
create table release_keys (
  id          uuid primary key default gen_random_uuid(),
  person      uuid not null references people(id),
  public_key  text not null,           -- base64 of the 65-byte uncompressed P-256 public key (X9.63)
  device      text not null,
  added_at    timestamptz not null default now(),
  usable_from timestamptz not null,
  removed_at  timestamptz,
  removed_by  uuid references people(id)
);
select _org_table('release_keys');
create index on release_keys (person) where removed_at is null;
revoke select, insert, update, delete on release_keys from authenticated;

create table release_challenges (
  id          uuid primary key default gen_random_uuid(),
  person      uuid not null references people(id),
  key_id      uuid not null references release_keys(id),
  run         text not null references payment_runs(id),
  total       numeric(14,2) not null,
  invoices    text[] not null,
  payload     text not null,
  made_at     timestamptz not null default now(),
  expires_at  timestamptz not null,
  verified_at timestamptz,
  used_at     timestamptz
);
select _org_table('release_challenges');
revoke select, insert, update, delete on release_challenges from authenticated;

alter table payment_runs add column if not exists released_with_key uuid references release_keys(id);

insert into settings (org_id, key, value, basis, category, label, description, value_type, owner)
select o.id, 'phone_release_wait_hours', '24'::jsonb,
       'A district choice. 24 hours unless the district changes it.',
       'Finance', 'Hours before a new phone can release payments',
       'A phone added for releasing payment runs with Face ID can release only after this many hours. The person is told when a phone is added.',
       'number', 'cfo'
  from organizations o
 where not exists (select 1 from settings s where s.org_id = o.id and s.key = 'phone_release_wait_hours');

insert into notification_topics (topic, module, label, required, default_channels, subject, body, link) values
  ('finance.release_phone', 'finance', 'A phone was added or removed for releasing payments', true, '{inapp}',
   'A phone was added for releasing payments',
   '{device} was {what} for releasing payment runs with Face ID. {when} If this was not you, tell Business and Finance.',
   '#/business_office/payments')
on conflict (topic) do nothing;
insert into notification_templates (org_id, topic, subject, body)
select o.id, t.topic, t.subject, t.body from organizations o, notification_topics t
 where t.topic = 'finance.release_phone' on conflict do nothing;

-- ---------------------------------------------------------------- who and what a release touches
-- Everyone who made something in the run, exactly as release_payment_run counts them (0003, 0133).
create or replace function _release_creators(p_run text) returns uuid[]
language sql stable security definer set search_path = public as $$
  select coalesce(array_agg(distinct x) filter (where x is not null), '{}') from (
    select v.created_by x from invoices iv join records v on v.id = iv.vendor where iv.run = p_run
    union select entered_by from invoices where run = p_run
    union select approved_by from invoices where run = p_run
    union select second_approved_by from invoices where run = p_run
    union select created_by from payment_runs where id = p_run
    union select unnest(_payee_creators(iv.vendor)) from invoices iv where iv.run = p_run) s
$$;
revoke all on function _release_creators(text) from public, anon, authenticated;

-- What the person sees before Face ID: the run, each invoice and who approved it, and anything that holds it.
create or replace function _release_facts(p_run text) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare r payment_runs; me uuid := current_person_id(); second numeric := setting_num('ap_second_approval');
        invs jsonb; holds jsonb := '[]'; missing int; why text; banks jsonb; held jsonb;
begin
  select * into r from payment_runs where id = p_run and org_id = current_org();
  if not found then return null; end if;
  select coalesce(jsonb_agg(jsonb_build_object(
           'id', i.id, 'vendor', v.name, 'invoice_no', i.invoice_no, 'amount', i.pay_amount, 'amount_text', money_text(i.pay_amount),
           'entered', (select full_name from people where id = i.entered_by),
           'approved', (select full_name from people where id = i.approved_by),
           'needs_second', second is not null and i.pay_amount >= second,
           'second', (select full_name from people where id = i.second_approved_by)) order by i.id), '[]'),
         count(*) filter (where i.approved_by is null or (second is not null and i.pay_amount >= second and i.second_approved_by is null))
    into invs, missing
    from invoices i join records v on v.id = i.vendor where i.run = p_run;
  if missing > 0 then
    holds := holds || jsonb_build_array(format('%s waiting on an approval', _n_words(missing, 'invoice is', 'invoices are')));
  end if;
  banks := payment_run_bank_holds(p_run);
  if jsonb_array_length(banks) > 0 then
    holds := holds || (select jsonb_agg(format('%s: %s', x ->> 'name', x ->> 'why')) from jsonb_array_elements(banks) x);
  end if;
  if coalesce((_setting('vendor_compliance_holds_payment') #>> '{}')::boolean, false) then
    held := payment_run_compliance(p_run) -> 'vendors';
    if jsonb_array_length(coalesce(held, '[]')) > 0 then
      holds := holds || (select jsonb_agg(format('%s is missing vendor paperwork', x ->> 'name')) from jsonb_array_elements(held) x);
    end if;
  end if;
  why := case when r.status <> 'Draft' then format('%s was already released.', r.id)
              when jsonb_array_length(invs) = 0 then format('%s has no invoices in it.', r.id)
              else check_authority(me, 'finance.payment.release', dept_for('accounts_payable'), null, _release_creators(p_run)) end;
  return jsonb_build_object(
    'run', r.id, 'status', r.status, 'total', r.total, 'total_text', money_text(r.total), 'run_date', r.run_date,
    'made_by', (select full_name from people where id = r.created_by),
    'invoices', invs, 'holds', holds,
    'approvals_in_place', missing = 0,
    'ready', why is null and jsonb_array_length(holds) = 0,
    'reason', coalesce(why, case when jsonb_array_length(holds) > 0 then format('%s is held: %s.', r.id,
                                  (select string_agg(h #>> '{}', '; ') from jsonb_array_elements(holds) h)) end));
end $$;
revoke all on function _release_facts(text) from public, anon, authenticated;

-- ---------------------------------------------------------------- the phone's key
create or replace function release_key_status() returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'may_release', current_person_id() is not null
                   and check_authority(current_person_id(), 'finance.payment.release', dept_for('accounts_payable'), null, '{}') is null,
    'wait_hours', coalesce(setting_num('phone_release_wait_hours'), 24),
    'keys', coalesce((select jsonb_agg(jsonb_build_object('id', k.id, 'device', k.device, 'added_at', k.added_at,
                                         'usable_from', k.usable_from, 'ready', k.usable_from <= now()) order by k.added_at)
                        from release_keys k
                       where k.org_id = current_org() and k.person = current_person_id() and k.removed_at is null), '[]'))
$$;

create or replace function register_release_key(p_public_key text, p_device text, p_replaces uuid default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); raw bytea; hours numeric := coalesce(setting_num('phone_release_wait_hours'), 24);
        dev text := left(trim(coalesce(p_device, '')), 60); kid uuid; usable timestamptz;
begin
  if me is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in first. Then open the payment run again.'); end if;
  if check_authority(me, 'finance.payment.release', dept_for('accounts_payable'), null, '{}') is not null then
    return refuse('finance.payment.release', 'Only people who release payment runs can add a phone for it. Ask Finance if you should be one of them.', null);
  end if;
  begin raw := decode(coalesce(p_public_key, ''), 'base64'); exception when others then raw := null; end;
  if raw is null or length(raw) <> 65 or get_byte(raw, 0) <> 4 then
    return jsonb_build_object('allowed', false, 'reason', 'The phone''s key could not be read. Try again.');
  end if;
  if dev = '' then dev := 'An iPhone'; end if;
  if exists (select 1 from release_keys where org_id = current_org() and public_key = p_public_key) then
    return jsonb_build_object('allowed', false, 'reason', 'This key is already on file. Nothing more is needed.');
  end if;
  if p_replaces is not null then
    update release_keys set removed_at = now(), removed_by = me
     where id = p_replaces and person = me and org_id = current_org() and removed_at is null;
  end if;
  if (select count(*) from release_keys where org_id = current_org() and person = me and removed_at is null) >= 3 then
    return jsonb_build_object('allowed', false, 'reason', 'You already have three phones that can release payments. Remove one first.');
  end if;
  usable := now() + make_interval(mins => (hours * 60)::int);
  insert into release_keys (person, public_key, device, usable_from) values (me, p_public_key, dev, usable) returning id into kid;
  perform notify(me, 'finance.release_phone', jsonb_build_object('device', dev, 'what', 'added',
    'when', case when hours <= 0 then 'It can release now.'
                 else format('It can release from %s.', to_char(usable at time zone _tz(), 'FMMon FMDD at FMHH12:MI AM')) end));
  perform write_audit('finance.payment.release_phone', 'Allowed', format('added %s %s', kid, dev));
  return jsonb_build_object('allowed', true, 'id', kid, 'usable_from', usable, 'ready', usable <= now(),
    'say', case when usable <= now() then 'This phone can now release payment runs with your Face ID.'
                else format('This phone can release payment runs with your Face ID from %s. Until then, release them on the website.',
                            to_char(usable at time zone _tz(), 'FMMon FMDD at FMHH12:MI AM')) end);
end $$;

create or replace function remove_release_key(p_id uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); dev text;
begin
  update release_keys set removed_at = now(), removed_by = me
   where id = p_id and person = me and org_id = current_org() and removed_at is null returning device into dev;
  if dev is null then return jsonb_build_object('allowed', false, 'reason', 'That phone is not one of yours. Look at your list of phones again.'); end if;
  perform notify(me, 'finance.release_phone', jsonb_build_object('device', dev, 'what', 'removed', 'when', ''));
  perform write_audit('finance.payment.release_phone', 'Allowed', format('removed %s %s', p_id, dev));
  return jsonb_build_object('allowed', true, 'say', 'This phone can no longer release payment runs.');
end $$;

-- ---------------------------------------------------------------- the challenge
create or replace function release_challenge(p_run text, p_key uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); k release_keys; f jsonb; r payment_runs; inv text[]; cid uuid;
        nonce text := replace(gen_random_uuid()::text || gen_random_uuid()::text, '-', ''); expires timestamptz := now() + interval '2 minutes';
        body text;
begin
  if me is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in first. Then open the payment run again.'); end if;
  select * into k from release_keys where id = p_key and org_id = current_org();
  if not found or k.person <> me or k.removed_at is not null then
    return jsonb_build_object('allowed', false, 'reason', 'This phone is not set up to release payments for you. Add it again.', 'set_up', true);
  end if;
  if k.usable_from > now() then
    return jsonb_build_object('allowed', false, 'reason', format('This phone can release payments from %s. Until then, release it on the website.',
                                                                to_char(k.usable_from at time zone _tz(), 'FMMon FMDD at FMHH12:MI AM')));
  end if;
  f := _release_facts(p_run);
  if f is null then return jsonb_build_object('allowed', false, 'reason', 'That payment run is not in this district. Open it from your K12 Stack list.'); end if;
  if not (f ->> 'ready')::boolean then
    return jsonb_build_object('allowed', false, 'reason', f ->> 'reason', 'facts', f);
  end if;
  select * into r from payment_runs where id = p_run;
  select coalesce(array_agg(id order by id), '{}') into inv from invoices where run = p_run;
  body := concat_ws('|', 'k12stack-release-v1', current_org(), r.id, to_char(r.total, 'FM999999999990.00'),
                    array_to_string(inv, ','), nonce, floor(extract(epoch from expires))::bigint);
  insert into release_challenges (person, key_id, run, total, invoices, payload, expires_at)
    values (me, k.id, r.id, r.total, inv, body, expires) returning id into cid;
  perform write_audit('finance.payment.release_challenge', 'Allowed', format('%s %s', r.id, k.device));
  return jsonb_build_object('allowed', true, 'challenge', cid, 'payload', body, 'expires_at', expires, 'facts', f,
    'face_id', format('Release %s: %s to %s', r.id, money_text(r.total),
                      (select case when count(distinct vendor) = 1 then min(v.name) else count(distinct vendor) || ' vendors' end
                         from invoices i join records v on v.id = i.vendor where i.run = r.id)));
end $$;

-- What the district's payment-release service checks the phone's signature against. Only the person's own open
-- challenge, with the key it was made for.
create or replace function release_proof_input(p_challenge uuid) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare c release_challenges; k release_keys;
begin
  select * into c from release_challenges where id = p_challenge and org_id = current_org();
  if not found or c.person <> current_person_id() then
    return jsonb_build_object('allowed', false, 'reason', 'That release check is not yours. Look again.');
  end if;
  if c.used_at is not null or c.verified_at is not null then
    return jsonb_build_object('allowed', false, 'reason', 'That release check was already used. Look again.');
  end if;
  if c.expires_at <= now() then
    return jsonb_build_object('allowed', false, 'reason', 'The release check ran out of time. Look again and use Face ID within two minutes.');
  end if;
  select * into k from release_keys where id = c.key_id;
  if k.removed_at is not null or k.usable_from > now() then
    return jsonb_build_object('allowed', false, 'reason', 'This phone is not set up to release payments for you. Add it again.');
  end if;
  return jsonb_build_object('allowed', true, 'payload', c.payload, 'public_key', k.public_key);
end $$;

-- Called only by the payment-release service, after it has checked the signature.
create or replace function _release_mark_verified(p_challenge uuid) returns boolean
language plpgsql security definer set search_path = public as $$
declare n int;
begin
  update release_challenges set verified_at = now()
   where id = p_challenge and verified_at is null and used_at is null and expires_at > now();
  get diagnostics n = row_count;
  return n = 1;
end $$;

create or replace function release_payment_run_verified(p_challenge uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); c release_challenges; k release_keys; r payment_runs; inv text[]; out jsonb;
begin
  select * into c from release_challenges where id = p_challenge and org_id = current_org() for update;
  if not found or c.person is distinct from me then
    return jsonb_build_object('allowed', false, 'reason', 'That release check is not yours. Nothing was released.');
  end if;
  if c.used_at is not null then return jsonb_build_object('allowed', false, 'reason', 'That release check was already used. Nothing more was released.'); end if;
  if c.verified_at is null or c.verified_at < now() - interval '2 minutes' then
    return jsonb_build_object('allowed', false, 'reason', 'Face ID was not confirmed for this release. Nothing was released.');
  end if;
  update release_challenges set used_at = now() where id = c.id;
  select * into k from release_keys where id = c.key_id;
  if k.removed_at is not null or k.person <> me then
    return jsonb_build_object('allowed', false, 'reason', 'This phone is not set up to release payments for you. Nothing was released.');
  end if;
  select * into r from payment_runs where id = c.run for update;
  select coalesce(array_agg(id order by id), '{}') into inv from invoices where run = c.run;
  if r.status <> 'Draft' or r.total <> c.total or inv <> c.invoices then
    perform write_audit('finance.payment.release', 'Denied', format('%s changed after the Face ID check', c.run));
    return jsonb_build_object('allowed', false, 'reason', format('%s changed after you looked at it. Nothing was released. Look again.', c.run));
  end if;
  out := release_payment_run(c.run);
  if (out ->> 'allowed')::boolean then
    update payment_runs set released_with_key = k.id where id = c.run;
    perform write_audit('finance.payment.release_face_id', 'Allowed', format('%s %s %s', c.run, money_text(c.total), k.device));
    out := out || jsonb_build_object('say', format('Released %s: %s for %s. The invoices are marked paid.', c.run, money_text(c.total),
                                                   _n_words(cardinality(c.invoices), 'invoice', 'invoices')));
  end if;
  return out;
end $$;

grant execute on function release_key_status(), register_release_key(text, text, uuid), remove_release_key(uuid),
  release_challenge(text, uuid), release_proof_input(uuid), release_payment_run_verified(uuid) to authenticated;
revoke execute on function release_key_status(), register_release_key(text, text, uuid), remove_release_key(uuid),
  release_challenge(text, uuid), release_proof_input(uuid), release_payment_run_verified(uuid) from public, anon;
revoke all on function _release_mark_verified(uuid) from public, anon, authenticated;
do $$ begin
  if exists (select 1 from pg_roles where rolname = 'service_role') then
    grant execute on function _release_mark_verified(uuid) to service_role;
  end if;
end $$;

-- ---------------------------------------------------------------- on the to-do list and in the guided steps
-- Draft payment runs the person may release, with nothing holding them.
create or replace function finance_payment_release_todo(p_args jsonb) returns table (key text, title text, detail text, due date, link text)
language sql stable security definer set search_path = public as $$
  select 'Release:' || r.id, 'Release payment run ' || r.id,
         concat_ws(' · ', money_text(r.total), _n_words((select count(*)::int from invoices where run = r.id), 'invoice', 'invoices'),
                   'Made by ' || (select full_name from people where id = r.created_by)),
         r.run_date, '#/business_office/payments'
    from payment_runs r
   where r.org_id = current_org() and r.status = 'Draft' and current_person_id() is not null
     and exists (select 1 from invoices where run = r.id)
     and check_authority(current_person_id(), 'finance.payment.release', dept_for('accounts_payable'), null, _release_creators(r.id)) is null
$$;
revoke all on function finance_payment_release_todo(jsonb) from public, anon, authenticated;
select _register_provider('todo', 'finance.payment_release', 'finance', 'finance_payment_release_todo(jsonb)', 'Payment runs to release');

-- The guided contractor pay step "release" opens the same screen when it is the person's own.
do $do$
declare def text := pg_get_functiondef('_pay_app_step(text)'::regprocedure);
        old_dec text := $s$decide := case when not mine then null$s$;
begin
  if position(old_dec in def) = 0 then raise exception '0251: _pay_app_step is not the function this migration expects'; end if;
  def := replace(def, old_dec, $s$decide := case when not mine then null
                 when code = 'release' then jsonb_build_object('source', 'finance.payment_release', 'key', 'Release:' || run.id,
                        'title', 'Release payment run ' || run.id, 'detail', concat_ws(' · ', money_text(run.total), 'Face ID on your phone'))$s$);
  execute def;
end $do$;
revoke all on function _pay_app_step(text) from public, anon, authenticated;

select _hand_functions_to_app();
