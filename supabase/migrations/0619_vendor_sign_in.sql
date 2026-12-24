-- 0619: a sign-in for vendors (docs/work-orders/2026-12-24-vendors.md).
-- Off until the district turns it on (vendor_portal) and enters its own terms (vendor_terms), the way contractor sign-in works (0462).
-- Purchasing or Accounts Payable invites one person, by email, to one vendor. That person signs in with a code sent to that email, reads the
-- terms, and sees that vendor and nothing else: its orders, its invoices and when each was paid. They can send an invoice, which waits in
-- Accounts Payable's inbox like any other (0250), and ask for a change to what the district has on file. A bank account or a tax number is
-- never typed here: the request asks the district to call the number it already has.
insert into settings (org_id, key, value, basis, category, label, value_type, owner)
select o.id, k, v::jsonb, b, 'Finance', l, t, 'cfo' from organizations o cross join (values
  ('vendor_portal', 'false', 'Off until you turn it on. Vendors you invite can then sign in, to their own orders and invoices only. Have your attorney read the terms first.', 'Let vendors sign in', 'boolean'),
  ('vendor_terms', '""', 'What each invited person reads and accepts before they see anything. Have your attorney write it: who may use the sign-in, what they may send, and how long you keep it.', 'Terms for vendors who sign in', 'text')) z(k, v, b, l, t) on conflict do nothing;
insert into authority_rules (org_id, action, role_min, note) select o.id, x.a, x.r, x.n from organizations o cross join (values
  ('finance.vendor.access', 'Specialist', 'Invite a person to their vendor''s sign-in, or end it'), ('finance.vendor.request', 'Clerk', 'Settle a change a vendor asked for')) x(a, r, n)
 where not exists (select 1 from authority_rules y where y.org_id = o.id and y.action = x.a);

create table vendor_people (
  id uuid primary key default gen_random_uuid(), vendor uuid not null references records(id) deferrable, email text not null check (email = lower(email)), name text not null, auth_user_id uuid, first_in timestamptz, last_in timestamptz, terms_hash text, terms_at timestamptz,
  invited_by uuid references people(id) deferrable, invited_at timestamptz not null default now(), ended_by uuid references people(id) deferrable, ended_at timestamptz);
comment on table vendor_people is 'People outside the district who can sign in for one vendor (0619).';
select _org_table('vendor_people');
create unique index vendor_people_once on vendor_people (org_id, vendor, email) where ended_at is null;
create index vendor_people_account on vendor_people (auth_user_id);
create table vendor_uploads (id bigserial primary key, path text not null, person uuid not null references vendor_people(id) on delete cascade deferrable, at timestamptz not null default now(), filed boolean not null default false);
comment on table vendor_uploads is 'A file a vendor said it is about to send, so storage lets that one in (0619).';
select _org_table('vendor_uploads');
create unique index vendor_uploads_once on vendor_uploads (org_id, path, person);
create table vendor_requests (
  id uuid primary key default gen_random_uuid(), vendor uuid not null references records(id) deferrable, person uuid references vendor_people(id) on delete set null deferrable, kind text not null check (kind in ('Contact or address', 'Bank account', 'W-9', 'A question')), words text not null check (length(words) <= 1000),
  sent_at timestamptz not null default clock_timestamp(), answer text, done boolean, settled_by uuid references people(id) deferrable, settled_at timestamptz);
comment on table vendor_requests is 'What a vendor asked the district to change or answer (0619). Never a bank account or tax number.';
select _org_table('vendor_requests');
create index vendor_requests_open on vendor_requests (org_id, vendor) where settled_at is null;
select _legal_hold_guard_on(t) from unnest(array['vendor_people', 'vendor_uploads', 'vendor_requests']::regclass[]) t;
do $$ declare t text; begin
  foreach t in array array['vendor_people', 'vendor_uploads', 'vendor_requests'] loop
    execute format('create policy finance_reads on %I for select to authenticated using ((select finance_staff()))', t);
    execute format('create policy superintendent_reads on %I for select to authenticated using ((select reads_all()))', t);
  end loop;
end $$;

create function _vendor_open() returns boolean language sql stable security definer set search_path = public as $$
  select coalesce((_setting('vendor_portal') #>> '{}')::boolean, false) and length(coalesce(_setting('vendor_terms') #>> '{}', '')) >= 40 and exists (select 1 from org_stacks where org_id = current_org() and stack_id = 'finance') $$;
create function _vendor_hash() returns text language sql stable security definer set search_path = public, extensions as $$ select encode(digest(coalesce(_setting('vendor_terms') #>> '{}', ''), 'sha256'), 'hex') $$;
create function _vendor_invite_mail(k vendor_people) returns void language plpgsql security definer set search_path = public as $$
declare d text := _district_display();
begin
  perform _queue_email('vendor_invite', null, k.email, k.name, format('Your sign-in at %s', d), format(E'Hello %s,\n\n%s has opened a sign-in for you, for %s. You can see your orders, send invoices and see when each one was paid.\n\nSign in with this email address. A code comes to it each time. The district will never ask for a bank account by email.', split_part(k.name, ' ', 1), d, (select name from records where id = k.vendor)), _portal_link('vendor'), 'Open the vendor sign-in');
end $$;
create function invite_vendor_person(p_vendor_key text, p_name text, p_email text) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('finance.vendor.access', dept_for('accounts_payable')); em text := lower(trim(coalesce(p_email, ''))); v records; k vendor_people;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if not _vendor_open() then return refuse('finance.vendor.access', 'Vendor sign-in is off. The chief over Finance turns it on in Settings, with your district''s own terms.', p_vendor_key); end if;
  select * into v from records where org_id = current_org() and kind = 'vendor' and key = p_vendor_key;
  if v.id is null then return refuse('finance.vendor.access', 'That vendor is not on file. Purchasing adds it first.', p_vendor_key); end if;
  if length(trim(coalesce(p_name, ''))) < 3 or em !~ '^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$' then return refuse('finance.vendor.access', 'Enter the person''s name and their own email address. A shared address lets anyone who reads it sign in.', p_vendor_key); end if;
  if exists (select 1 from people where org_id = current_org() and lower(email) = em and active) then return refuse('finance.vendor.access', 'That is a district employee''s address. An employee doesn''t sign in as a vendor the district pays.', p_vendor_key); end if;
  if exists (select 1 from vendor_people where org_id = current_org() and vendor = v.id and email = em and ended_at is null) then return refuse('finance.vendor.access', 'That person can already sign in for this vendor. Send the email again if they lost it.', p_vendor_key); end if;
  insert into vendor_people (vendor, email, name, invited_by) values (v.id, em, trim(p_name), current_person_id()) returning * into k;
  perform _vendor_invite_mail(k);
  perform write_audit('finance.vendor.access', 'Allowed', format('%s invited for %s', k.name, v.key));
  return a || jsonb_build_object('id', k.id);
end $$;
create function end_vendor_access(p_id uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('finance.vendor.access', dept_for('accounts_payable')); k vendor_people;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  update vendor_people set ended_at = now(), ended_by = current_person_id() where org_id = current_org() and id = p_id and ended_at is null returning * into k;
  if k.id is null then return refuse('finance.vendor.access', 'That sign-in has already ended. Open the list again.', p_id::text); end if;
  perform write_audit('finance.vendor.access', 'Allowed', format('%s ended', k.name));
  return a;
end $$;
create function resend_vendor_invite(p_id uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('finance.vendor.access', dept_for('accounts_payable')); k vendor_people;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into k from vendor_people where org_id = current_org() and id = p_id and ended_at is null;
  if k.id is null or not _vendor_open() then return refuse('finance.vendor.access', 'That sign-in has ended, or vendor sign-in is off. Nothing was sent.', p_id::text); end if;
  if exists (select 1 from email_outbox where org_id = current_org() and kind = 'vendor_invite' and to_email = k.email and created_at > now() - interval '10 minutes') then return jsonb_build_object('allowed', false, 'reason', 'One just went out. Wait ten minutes.'); end if;
  perform _vendor_invite_mail(k);
  return a;
end $$;
create function settle_vendor_request(p_id uuid, p_done boolean, p_answer text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('finance.vendor.request', dept_for('accounts_payable')); q vendor_requests;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into q from vendor_requests where org_id = current_org() and id = p_id for update;
  if q.id is null or q.settled_at is not null then return refuse('finance.vendor.request', 'That request was answered already. Open the list again.'); end if;
  if length(trim(coalesce(p_answer, ''))) < 2 and (not p_done or q.kind = 'A question') then return refuse('finance.vendor.request', 'Write an answer. The vendor reads it on their own page.'); end if;
  if q.kind = 'Bank account' and p_done and length(trim(coalesce(p_answer, ''))) < 5 then return refuse('finance.vendor.request', 'Say who you called and how you knew it was them, like the number on last year''s contract. A changed bank account is how most payment fraud starts.'); end if;
  if _long_number(p_answer) then return refuse('finance.vendor.request', 'That answer has a long number in it. Leave account and tax numbers out, because the vendor''s page shows your words.'); end if;
  update vendor_requests set done = p_done, answer = nullif(trim(p_answer), ''), settled_by = current_person_id(), settled_at = now() where id = p_id;
  return a;
end $$;

-- ---------------------------------------------------------------- the vendor's side. Every function starts with who is asking.
create function _vendor_for(p_district text, p_vendor uuid default null) returns setof vendor_people language plpgsql security definer set search_path = public as $$
declare o record; anon boolean := coalesce((auth.jwt() ->> 'is_anonymous')::boolean, false);
begin
  if auth.uid() is null then return; end if;
  select * into o from _hire_orgs(p_district) limit 1;
  if o.id is null or (anon and o.kind <> 'sandbox') then return; end if;
  perform set_config('k12.org', o.id::text, true);
  if not _vendor_open() then return; end if;
  -- In a visitor's own private copy of the demo there is no email to sign in with, so they stand in for the first invited person
  if anon then return query select k.* from vendor_people k where k.org_id = o.id and k.ended_at is null and (p_vendor is null or k.vendor = p_vendor) order by k.invited_at, k.name limit 1;
  else return query select k.* from vendor_people k where k.org_id = o.id and k.auth_user_id = auth.uid() and k.ended_at is null and (p_vendor is null or k.vendor = p_vendor) order by k.invited_at; end if;
end $$;
create function _vendor_ready(p_district text, p_vendor uuid) returns vendor_people language plpgsql security definer set search_path = public as $$
declare k vendor_people;
begin
  select * into k from _vendor_for(p_district, p_vendor) limit 1;
  if k.id is null or p_vendor is null or k.terms_hash is distinct from _vendor_hash() then return null; end if;
  return k;
end $$;
create function _vendor_no() returns jsonb language sql immutable set search_path = public as $$ select jsonb_build_object('allowed', false, 'reason', 'This sign-in is not open to you, or your access has ended. Ask the district''s Accounts Payable office.') $$;
create function link_vendor_account(p_district text) returns jsonb language plpgsql security definer set search_path = public as $$
declare o record; em text := lower(coalesce(auth.jwt() ->> 'email', '')); n int;
begin
  if auth.uid() is null or em = '' or coalesce((auth.jwt() ->> 'is_anonymous')::boolean, false) then return jsonb_build_object('allowed', false, 'reason', 'Sign in with your email.'); end if;
  select * into o from _hire_orgs(p_district) limit 1;
  if o.id is null then return jsonb_build_object('allowed', false, 'reason', 'No such district.'); end if;
  perform set_config('k12.org', o.id::text, true);
  -- Never says whether an address is on file
  if auth_user_for_email(em) is distinct from auth.uid() then return jsonb_build_object('allowed', true, 'linked', false); end if;
  update vendor_people k set auth_user_id = auth.uid(), first_in = coalesce(first_in, now()), last_in = now() where k.org_id = o.id and k.email = em and k.auth_user_id is null and k.ended_at is null;
  get diagnostics n = row_count;
  if n > 0 then perform write_audit('finance.vendor.sign_in', 'Allowed', format('%s signed in for the first time or for another vendor', em)); end if;
  return jsonb_build_object('allowed', true, 'linked', n > 0);
end $$;
create function vendor_home(p_district text) returns jsonb language plpgsql security definer set search_path = public as $$
declare k vendor_people; due boolean;
begin
  select * into k from _vendor_for(p_district) limit 1;
  if k.id is null then return jsonb_build_object('found', true, 'vendor', false); end if;
  select bool_or(z.terms_hash is distinct from _vendor_hash()) into due from _vendor_for(p_district) z;   -- one invited for a second vendor reads them for that one too
  return jsonb_build_object('found', true, 'vendor', true, 'name', k.name, 'terms_due', due, 'terms', case when due then _setting('vendor_terms') #>> '{}' end,
    'vendors', (select jsonb_agg(jsonb_build_object('id', z.vendor, 'name', r.name) order by r.name) from _vendor_for(p_district) z join records r on r.id = z.vendor));
end $$;
create function accept_vendor_terms(p_district text) returns jsonb language plpgsql security definer set search_path = public as $$
declare n int; k vendor_people;
begin
  for k in select * from _vendor_for(p_district) loop update vendor_people set terms_hash = _vendor_hash(), terms_at = now() where id = k.id; n := coalesce(n, 0) + 1; end loop;
  if n is null then return _vendor_no(); end if;
  perform write_audit('finance.vendor.terms', 'Allowed', format('%s accepted the terms', k.name));
  return jsonb_build_object('allowed', true);
end $$;
create function vendor_upload_path(p_district text, p_vendor uuid, p_sha256 text, p_ext text) returns text language plpgsql security definer set search_path = public as $$
declare k vendor_people := _vendor_ready(p_district, p_vendor); v text; e text := lower(regexp_replace(coalesce(p_ext, ''), '[^A-Za-z0-9]', '', 'g'));
begin
  if k.id is null or lower(coalesce(p_sha256, '')) !~ '^[0-9a-f]{64}$' or e not in ('pdf', 'png', 'jpg', 'jpeg', 'heic', 'webp') then return null; end if;
  if (select count(*) from vendor_uploads where org_id = current_org() and person = k.id and at > now() - interval '1 day') >= 100 then return null; end if;
  v := current_org()::text || '/' || k.id || '/' || lower(p_sha256) || '.' || e;   -- in the person's own folder (0462)
  insert into vendor_uploads (path, person) values (v, k.id) on conflict (org_id, path, person) do update set at = now();
  return v;
end $$;
create function vendor_file_ok(p_name text, p_write boolean) returns boolean language plpgsql security definer set search_path = public as $$
declare was text := current_setting('k12.org', true); o text := split_part(coalesce(p_name, ''), '/', 1); ok boolean;
begin
  if auth.uid() is null or coalesce((auth.jwt() ->> 'is_anonymous')::boolean, false) or o !~ '^[0-9a-f]{8}-[0-9a-f-]{27}$' then return false; end if;
  perform set_config('k12.org', o, true);
  select exists (select 1 from vendor_people k join vendor_uploads u on u.person = k.id and u.org_id = k.org_id and u.path = p_name where k.org_id = o::uuid and k.auth_user_id = auth.uid() and k.ended_at is null and k.terms_hash = _vendor_hash() and _vendor_open() and (not p_write or u.at > now() - interval '1 hour')) into ok;
  perform set_config('k12.org', coalesce(was, ''), true);
  return coalesce(ok, false);
end $$;
do $$ begin
  if to_regclass('storage.objects') is not null then
    drop policy if exists vendor_documents_insert on storage.objects;
    drop policy if exists vendor_documents_read on storage.objects;
    create policy vendor_documents_insert on storage.objects for insert to authenticated with check (bucket_id = 'district-documents' and public.vendor_file_ok(name, true));
    create policy vendor_documents_read on storage.objects for select to authenticated using (bucket_id = 'district-documents' and public.vendor_file_ok(name, false));
  end if;
end $$;

-- An invoice from a vendor waits in the inbox Accounts Payable already has. It is entered by a person there, with every check it has always had.
alter table invoice_inbox alter column sent_by drop not null;
alter table invoice_inbox add column sent_by_vendor uuid references vendor_people(id) on delete set null deferrable;
comment on column invoice_inbox.sent_by_vendor is 'The vendor''s own person who sent it, in place of an employee (0619).';
create function vendor_send_invoice(p_district text, p_vendor uuid, p_invoice_no text, p_invoice_date date, p_amount numeric, p_po text default null, p_tax numeric default 0, p_sha256 text default null, p_ext text default null, p_title text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare k vendor_people := _vendor_ready(p_district, p_vendor); po purchase_orders; v text; iid text; d uuid; mark text; there boolean := true; nm text; who uuid;
begin
  if k.id is null then return _vendor_no(); end if;
  p_po := nullif(trim(p_po), '');
  if nullif(trim(p_invoice_no), '') is null or length(p_invoice_no) > 40 then return jsonb_build_object('allowed', false, 'reason', 'Add the invoice number, up to 40 letters.'); end if;
  if p_invoice_date is null or p_invoice_date > _gov_today() + 1 or p_invoice_date < _gov_today() - 730 then return jsonb_build_object('allowed', false, 'reason', 'Check the invoice date.'); end if;
  if coalesce(p_amount, 0) <= 0 or p_amount > 99999999 or coalesce(p_tax, 0) < 0 or coalesce(p_tax, 0) >= p_amount then return jsonb_build_object('allowed', false, 'reason', 'Check the invoice total. The district doesn''t pay sales tax, so leave tax at zero.'); end if;
  if p_sha256 is null then return jsonb_build_object('allowed', false, 'reason', 'Attach the invoice itself, as a PDF or a photo.'); end if;
  if p_po is not null then
    select * into po from purchase_orders where org_id = current_org() and id = p_po and vendor = p_vendor;
    if po.id is null then return jsonb_build_object('allowed', false, 'reason', 'That order is not one of yours. Choose it from the list, or leave it empty.'); end if;
    if po.status in ('Closed', 'Cancelled') then return jsonb_build_object('allowed', false, 'reason', 'That order is closed. Ask the district before you bill against it.'); end if;
  end if;
  perform pg_advisory_xact_lock(hashtextextended('vendor_invoice:' || p_vendor::text, 0));   -- two presses at once are taken one after the other
  if exists (select 1 from invoice_inbox where org_id = current_org() and vendor = p_vendor and lower(trim(invoice_no)) = lower(trim(p_invoice_no)) and status <> 'Sent back') or exists (select 1 from invoices where org_id = current_org() and vendor = p_vendor and lower(trim(invoice_no)) = lower(trim(p_invoice_no))) then
    return jsonb_build_object('allowed', false, 'reason', 'The district has that invoice number from you already. Look for it on the list below.'); end if;
  if (select count(*) from invoice_inbox where org_id = current_org() and sent_by_vendor = k.id and sent_at > now() - interval '1 day') >= 50 then return jsonb_build_object('allowed', false, 'reason', 'That is fifty invoices today. Send the rest tomorrow, or call the district.'); end if;
  v := current_org()::text || '/' || k.id || '/' || lower(p_sha256) || '.' || lower(regexp_replace(coalesce(p_ext, ''), '[^A-Za-z0-9]', '', 'g'));
  if not exists (select 1 from vendor_uploads where org_id = current_org() and path = v and person = k.id) then return jsonb_build_object('allowed', false, 'reason', 'The file did not arrive. Try again.'); end if;
  if to_regclass('storage.objects') is not null then execute 'select exists (select 1 from storage.objects where bucket_id = $1 and name = $2)' into there using 'district-documents', v; end if;
  if not there then return jsonb_build_object('allowed', false, 'reason', 'The file did not finish uploading. Try again.'); end if;
  select name into nm from records where id = p_vendor;
  insert into invoice_inbox (vendor, invoice_no, invoice_date, amount, tax, po, sent_by_vendor) values (p_vendor, trim(p_invoice_no), p_invoice_date, round(p_amount, 2), round(coalesce(p_tax, 0), 2), p_po, k.id) returning id into iid;
  mark := encode(sha256(convert_to(k.id || ':' || lower(p_sha256), 'UTF8')), 'hex');   -- the vendor's word for what it holds, kept apart from the district's own files
  insert into documents (title, kind, sha256, storage_path, links) values (left(format('%s invoice %s', nm, trim(p_invoice_no)), 200), 'invoice', mark, v, jsonb_build_array(jsonb_build_object('kind', 'invoice_inbox', 'id', iid)) || case when p_po is null then '[]'::jsonb else jsonb_build_array(jsonb_build_object('kind', 'purchase_order', 'id', p_po)) end)
    on conflict (org_id, sha256) do update set links = documents.links || jsonb_build_array(jsonb_build_object('kind', 'invoice_inbox', 'id', iid)) returning id into d;
  update invoice_inbox set document = d where id = iid;
  update vendor_uploads set filed = true where org_id = current_org() and path = v and person = k.id;
  for who in select a.id from _ap_people() a loop
    perform notify(who, 'finance.invoice_inbox', jsonb_build_object('sender', k.name || ', ' || nm, 'vendor', nm, 'invoice_no', trim(p_invoice_no), 'amount', money_text(p_amount)));
  end loop;
  perform write_audit('finance.invoice.send', 'Allowed', format('%s %s %s, sent by the vendor', iid, nm, trim(p_invoice_no)));
  return jsonb_build_object('allowed', true, 'id', iid, 'say', format('Invoice %s is with Accounts Payable.', trim(p_invoice_no)));
end $$;
create function vendor_ask(p_district text, p_vendor uuid, p_kind text, p_words text) returns jsonb language plpgsql security definer set search_path = public as $$
declare k vendor_people := _vendor_ready(p_district, p_vendor);
begin
  if k.id is null then return _vendor_no(); end if;
  if coalesce(p_kind, '') not in ('Contact or address', 'Bank account', 'W-9', 'A question') then return jsonb_build_object('allowed', false, 'reason', 'Choose what this is about.'); end if;
  if length(trim(coalesce(p_words, ''))) not between 3 and 1000 then return jsonb_build_object('allowed', false, 'reason', 'Say what changed, in under 1,000 letters.'); end if;
  if _long_number(regexp_replace(p_words, '\m[A-Z]{2},? +\d{5}-\d{4}\M', 'zip', 'g')) then   -- a ZIP code with its four extra digits, after a state, is an address return jsonb_build_object('allowed', false, 'reason', 'Leave account and tax numbers out. The district calls you at the number it already has.'); end if;
  if (select count(*) from vendor_requests where org_id = current_org() and vendor = p_vendor and settled_at is null) >= 10 then return jsonb_build_object('allowed', false, 'reason', 'Ten requests are waiting already. The district answers those first.'); end if;
  insert into vendor_requests (vendor, person, kind, words) values (p_vendor, k.id, p_kind, trim(p_words));
  return jsonb_build_object('allowed', true, 'say', case when p_kind in ('Bank account', 'W-9') then 'Sent. Someone will call you at the number the district already has.' else 'Sent.' end);
end $$;

-- What an invoice's status means to the firm waiting for the money
create function _vendor_status(p text) returns text language sql immutable set search_path = public as $$
  select case p when 'Paid' then 'Paid' when 'Ready to pay' then 'Approved, waiting to be paid' when 'Ready for approval' then 'Being approved' when 'Needs second approval' then 'Being approved' when 'Waiting on receiving' then 'Waiting for the school to say it arrived' when 'Voided' then 'Voided' else 'The district has a question about it' end $$;
create function vendor_screen(p_district text, p_vendor uuid, p_tab text default null, p_ref text default null) returns jsonb language plpgsql security definer set search_path = public set jit = off as $$
declare k vendor_people := _vendor_ready(p_district, p_vendor); send jsonb; ords jsonb; j jsonb;
begin
  if k.id is null then return _vendor_no(); end if;
  update vendor_people set last_in = now() where id = k.id and coalesce(last_in, '-infinity') < now() - interval '1 hour';
  select coalesce(jsonb_agg(jsonb_build_object('value', id, 'label', id || ', ' || money_text(amount)) order by issued_at desc), '[]') into ords from purchase_orders where org_id = current_org() and vendor = p_vendor and status not in ('Closed', 'Cancelled');
  send := _gc_a('invoice', 'Send an invoice', 'vendor_send_invoice', jsonb_build_object('p_district', p_district, 'p_vendor', p_vendor), jsonb_build_array(_gc_f('p_invoice_no', 'Invoice number', 'text', true), _gc_f('p_invoice_date', 'Invoice date', 'date', true), _gc_f('p_amount', 'Total', 'number', true, null, '{"as":"number"}'),
    _gc_f('p_po', 'Order it is for', 'choice', false, null, jsonb_build_object('options', ords, 'none', 'No order number'))), '{"kind":"attach","file_label":"The invoice, a PDF or a photo","accept":".pdf,image/*","done":"{say}","style":"primary"}'::jsonb
    || case when coalesce((auth.jwt() ->> 'is_anonymous')::boolean, false) then '{"disabled":"Files are not taken in the demo."}' else '{}' end::jsonb);
  if p_tab = 'Invoices and payments' then
    j := jsonb_build_object('title', 'Invoices and payments', 'intro', 'Every invoice the district has from you, and when each one was paid.', 'actions', jsonb_build_array(send),
      'tiles', (select jsonb_build_array(_gc_tile('Waiting to be paid', _sc_money(coalesce(sum(coalesce(pay_amount, amount)) filter (where status not in ('Paid', 'Voided')), 0))), _gc_tile('Paid this year', _sc_money(coalesce((select sum(p.amount) from payments p where p.org_id = current_org() and p.vendor = p_vendor and p.status = 'Issued' and extract(year from p.paid_on) = extract(year from _gov_today())), 0)))) from invoices where org_id = current_org() and vendor = p_vendor),
      'sections', jsonb_build_array(_gc_sec('Sent, not entered yet', (select jsonb_agg(_gc_row(jsonb_build_object('id', x.id, 'title', 'Invoice ' || x.invoice_no, 'value', _cents(x.amount), 'detail', concat_ws(' · ', _gc_day(x.invoice_date), x.po, 'sent ' || _gc_day((x.sent_at at time zone _tz())::date)), 'status', case when x.status = 'Sent back' then 'Sent back' else 'With Accounts Payable' end, 'tone', 'warn', 'body', case when x.sent_by_vendor is not null then x.reason end)) order by x.sent_at desc)
          from invoice_inbox x where x.org_id = current_org() and x.vendor = p_vendor and (x.status = 'Waiting on Accounts Payable' or (x.status = 'Sent back' and x.decided_at > now() - interval '60 days'))), 'Nothing is waiting to be entered.'),
        _gc_sec('Invoices', (select jsonb_agg(_gc_row(jsonb_build_object('id', q.id, 'title', 'Invoice ' || q.invoice_no, 'value', _cents(coalesce(q.pay_amount, q.amount)), 'detail', concat_ws(' · ', _gc_day(q.invoice_date), q.po, q.paid), 'status', _vendor_status(q.status), 'tone', case when q.status = 'Paid' then 'ok' when _vendor_status(q.status) like 'The district has%' then 'warn' end)) order by q.invoice_date desc, q.id desc)
          from (select i.*, (select string_agg(case when p.method = 'check' then format('check %s, %s', p.number, _gc_day(p.paid_on)) else format('deposit, %s', _gc_day(p.paid_on)) end, '; ' order by p.paid_on) from payments p where p.invoice = i.id and p.status = 'Issued') as paid from invoices i where i.org_id = current_org() and i.vendor = p_vendor order by i.invoice_date desc, i.id desc limit 100) q), 'No invoice yet.')));
  elsif p_tab = 'Your details' then
    j := jsonb_build_object('title', 'Your details', 'intro', 'What the district has on file for you, and anything you have asked it to change.', 'actions', jsonb_build_array(_gc_a('ask', 'Ask for a change', 'vendor_ask', jsonb_build_object('p_district', p_district, 'p_vendor', p_vendor), jsonb_build_array(_gc_f('p_kind', 'What is it about', 'choice', true, null, '{"options":["Contact or address","Bank account","W-9","A question"]}'), _gc_f('p_words', 'Say what changed', 'long', true, null, '{"help":"Never put a bank account or tax number here. For those, the district calls you at the number it already has."}')), '{"done":"{say}","style":"primary"}')),
      'sections', jsonb_build_array(_gc_sec('On file', (select jsonb_build_array(_gc_row(jsonb_build_object('id', 'file', 'title', r.name, 'detail', r.key, 'facts', jsonb_build_array(jsonb_build_array('Paid by', case when f.payment_method = 'ach' then 'Deposit' else 'Check' end), jsonb_build_array('Bank account', case when b.last4 is not null and f.payment_method = 'ach' then 'Ends in ' || b.last4 end), jsonb_build_array('Payment notices go to', f.remittance_email), jsonb_build_array('W-9', case when coalesce(f.w9_on_file, false) then 'On file' else 'Not on file' end)))))
          from records r left join vendor_profiles f on f.vendor = r.id left join vendor_bank_details b on b.vendor = r.id and b.status = 'Verified' and b.superseded_at is null where r.id = p_vendor), null),
        _gc_sec('What you asked', (select jsonb_agg(_gc_row(jsonb_build_object('id', q.id, 'title', q.kind, 'body', q.words, 'detail', 'Sent ' || _gc_day((q.sent_at at time zone _tz())::date), 'status', case when q.settled_at is null then 'Waiting' when q.done then 'Done' else 'Not changed' end, 'tone', case when q.settled_at is null then 'warn' when q.done then 'ok' end, 'facts', jsonb_build_array(jsonb_build_array('Answer', q.answer)))) order by q.sent_at desc) from vendor_requests q where q.org_id = current_org() and q.vendor = p_vendor), 'Nothing yet.')));
  else
    j := jsonb_build_object('title', 'Orders', 'intro', 'Purchase orders the district has sent you. Ship nothing without one.', 'actions', jsonb_build_array(send),
      'sections', jsonb_build_array(_gc_sec('Purchase orders', (select jsonb_agg(_gc_row(jsonb_build_object('id', o.id, 'title', o.id, 'value', _cents(o.amount), 'detail', concat_ws(' · ', _gc_day((o.issued_at at time zone _tz())::date), case when o.blanket then 'open order through ' || coalesce(_gc_day(o.blanket_ends), 'the year') end), 'status', case o.status when 'Issued' then 'Open' when 'Received' then 'Received' else o.status end, 'tone', case when o.status = 'Received' then 'ok' end,
            'facts', jsonb_build_array(jsonb_build_array('Billed so far', _cents(o.billed)), jsonb_build_array('Left on it', case when o.status not in ('Closed', 'Cancelled') then _cents(greatest(o.amount - o.billed, 0)) end)) || coalesce((select jsonb_agg(jsonb_build_array(coalesce(l.description, 'Line ' || l.line_no), concat_ws(' ', trim_scale(l.qty), l.unit, 'at ' || _cents(l.unit_cost), case when l.received_qty > 0 then format('(%s arrived)', trim_scale(l.received_qty)) end)) order by l.line_no, l.id) from _po_lines(o.id) l), '[]'))) order by o.issued_at desc)
          from (select p.*, coalesce((select sum(i.amount - i.tax) from invoices i where i.po = p.id and i.status not in ('Voided', 'Possible duplicate')), 0) as billed from purchase_orders p where p.org_id = current_org() and p.vendor = p_vendor order by p.issued_at desc limit 100) o), 'No order yet.')));
  end if;
  return jsonb_build_object('allowed', true) || j;
end $$;

-- ---------------------------------------------------------------- the district's side, in the inbox and on a screen
create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception '0619: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;
create function _inbox_sender(x invoice_inbox) returns text language sql stable security definer set search_path = public as $$
  select coalesce((select full_name from people where id = x.sent_by), (select k.name || ' at the vendor' from vendor_people k where k.id = x.sent_by_vendor), 'the vendor') $$;
select pg_temp.swap('finance_invoice_inbox_todo(jsonb)', '''Sent by '' || p.full_name', '''Sent by '' || _inbox_sender(x)');
select pg_temp.swap('finance_invoice_inbox_todo(jsonb)', ' join people p on p.id = x.sent_by', '');
select pg_temp.swap('finance_invoice_inbox_todo(jsonb)', 'x.sent_by <> current_person_id()', 'x.sent_by is distinct from current_person_id()');
select pg_temp.swap('finance_invoice_inbox_review(jsonb)', 'coalesce((select full_name from people where id = x.sent_by), ''Unknown'')', '_inbox_sender(x)');
select pg_temp.swap('enter_inbox_invoice(text)', $a$  perform notify(x.sent_by, 'finance.invoice_inbox_answer', jsonb_build_object(
    'vendor', ven.name, 'invoice_no', x.invoice_no, 'status', 'entered as ' || (r ->> 'id') || ', ' || lower(r ->> 'status')));$a$, $a$  if x.sent_by is not null then perform notify(x.sent_by, 'finance.invoice_inbox_answer', jsonb_build_object(
    'vendor', ven.name, 'invoice_no', x.invoice_no, 'status', 'entered as ' || (r ->> 'id') || ', ' || lower(r ->> 'status'))); end if;$a$);
select pg_temp.swap('return_inbox_invoice(text,text)', '  perform notify(x.sent_by, ''finance.invoice_inbox_answer'', jsonb_build_object(''vendor'', ven, ''invoice_no'', x.invoice_no, ''status'', ''sent back''));', '  if x.sent_by is not null then perform notify(x.sent_by, ''finance.invoice_inbox_answer'', jsonb_build_object(''vendor'', ven, ''invoice_no'', x.invoice_no, ''status'', ''sent back'')); end if;');

create function finance_vendor_people_screen(p_args jsonb) returns jsonb language plpgsql stable security definer set search_path = public set jit = off as $$
declare opn boolean := _vendor_open(); may boolean := check_authority(current_person_id(), 'finance.vendor.access', dept_for('accounts_payable')) is null; ans boolean := check_authority(current_person_id(), 'finance.vendor.request', dept_for('accounts_payable')) is null; q text := lower(trim(coalesce(p_args ->> 'q', '')));
begin
  if not coalesce(finance_staff() or reads_all(), false) then return null; end if;
  return jsonb_build_object('intro', 'Who can sign in for each vendor, and what they asked you to change.', 'private', true, 'search', jsonb_build_object('prompt', 'Find a vendor or a person', 'q', p_args ->> 'q'),
    'note', case when not opn then 'Vendor sign-in is off. The chief over Finance turns it on in Settings, with terms your attorney has read.' end,
    'tiles', (select jsonb_build_array(_gc_tile('Vendors with a sign-in', _sc_int(count(distinct vendor))), _gc_tile('Signed in at least once', _sc_int(count(*) filter (where first_in is not null)), null, 'of ' || count(*)), _gc_tile('Requests waiting', _sc_int((select count(*) from vendor_requests where org_id = current_org() and settled_at is null)), case when exists (select 1 from vendor_requests where org_id = current_org() and settled_at is null) then 'warn' end)) from vendor_people where org_id = current_org() and ended_at is null),
    'actions', case when may and opn then jsonb_build_array(_gc_a('invite', 'Invite a person', 'invite_vendor_person', '{}', jsonb_build_array(_gc_f('p_vendor_key', 'Vendor', 'choice', true, null, jsonb_build_object('options', (select coalesce(jsonb_agg(jsonb_build_object('value', key, 'label', name) order by name), '[]') from (select key, name from records where org_id = current_org() and kind = 'vendor' order by name limit 2000) v))), _gc_f('p_name', 'Their name', 'text', true), _gc_f('p_email', 'Their own work email', 'text', true)), '{"intro":"Check the address against a paper you already have, not an email that asked for access.","done":"Invited. The email is on its way.","style":"primary"}')) else '[]'::jsonb end,
    'sections', jsonb_build_array(_gc_sec('Asked for', (select jsonb_agg(_gc_row(jsonb_build_object('id', r.id, 'title', v.name || ': ' || r.kind, 'body', r.words, 'detail', concat_ws(' · ', k.name, _gc_day((r.sent_at at time zone _tz())::date)), 'status', case when r.kind = 'Bank account' then 'Call first' end, 'tone', 'warn',
          'facts', jsonb_build_array(jsonb_build_array('Before you change it', case when r.kind in ('Bank account', 'W-9') then 'Call the number you already have for this vendor, not one in this request.' end)),
          'actions', case when ans then jsonb_build_array(_gc_a('done', 'It is done', 'settle_vendor_request', jsonb_build_object('p_id', r.id, 'p_done', true), jsonb_build_array(_gc_f('p_answer', case when r.kind = 'Bank account' then 'Who you called, and how you knew it was them' else 'What to tell them' end, 'long', r.kind in ('Bank account', 'A question'))), '{"done":"Answered.","style":"primary"}'), _gc_a('no', 'Not changing it', 'settle_vendor_request', jsonb_build_object('p_id', r.id, 'p_done', false), jsonb_build_array(_gc_f('p_answer', 'Why', 'long', true)), '{"done":"Answered."}')) else '[]'::jsonb end)) order by r.sent_at)
        from vendor_requests r join records v on v.id = r.vendor left join vendor_people k on k.id = r.person where r.org_id = current_org() and r.settled_at is null), 'No request is waiting.'),
      _gc_sec('People who can sign in', (select jsonb_agg(_gc_row(jsonb_build_object('id', k.id, 'title', k.vname, 'detail', concat_ws(' · ', k.name, k.email), 'status', case when k.first_in is null then 'Not signed in yet' end, 'value', case when k.last_in is not null then 'Last in ' || _gc_day((k.last_in at time zone _tz())::date) end,
          'actions', case when may then jsonb_build_array(_gc_a('again', 'Send the email again', 'resend_vendor_invite', jsonb_build_object('p_id', k.id), '[]', '{"done":"Sent."}'), _gc_a('end', 'End their access', 'end_vendor_access', jsonb_build_object('p_id', k.id), '[]', '{"style":"destructive","confirm":"End this person''s sign-in now?","done":"Ended."}')) else '[]'::jsonb end)) order by k.vname, k.name)
        from (select z.*, v.name as vname from vendor_people z join records v on v.id = z.vendor where z.org_id = current_org() and z.ended_at is null and (q = '' or lower(v.name || ' ' || z.name || ' ' || z.email) like '%' || q || '%') order by v.name, z.name limit 100) k), 'No one yet.')));
end $$;
create function finance_vendor_people_todo(p_args jsonb) returns table (key text, title text, detail text, due date, link text) language sql stable security definer set search_path = public as $$
  select 'vendor:' || r.id, 'Answer: ' || v.name || ', ' || lower(r.kind), left(r.words, 120), (r.sent_at at time zone _tz())::date + 5, '#/business_office/vendor-sign-ins' from vendor_requests r join records v on v.id = r.vendor
   where r.org_id = current_org() and r.settled_at is null and current_person_id() is not null and person_rank(current_person_id(), dept_for('accounts_payable')) >= 1 $$;
select _register_provider('screen', 'finance.vendor_people', 'finance', 'finance_vendor_people_screen(jsonb)', 'business_office/Vendor sign-ins');
select _register_provider('todo', 'finance.vendor_people', 'finance', 'finance_vendor_people_todo(jsonb)', 'What vendors asked for');
insert into app_menu_screens (stack, screen, needs) values
  ('business_office', 'Vendor sign-ins', array['part:work:accounts_payable', 'part:work:purchasing']::text[]);
select _register_app_screen('business_office', 'Vendor sign-ins', 'Business and Finance', 'Vendor sign-ins', 'person.badge.key', '_app_menu_may(text,text)', 92);
revoke all on function finance_vendor_people_screen(jsonb), finance_vendor_people_todo(jsonb), _vendor_for(text, uuid), _vendor_ready(text, uuid) from public, anon, authenticated;
-- The district's own list of portals gains this one while it is open
do $do$
declare def text := pg_get_functiondef('_district_portals()'::regprocedure); was text := $s$      jsonb_build_object('key', 'bond', 'name', 'Bond dashboard', 'open',$s$;
begin
  if position(was in def) = 0 then raise exception '0619: _district_portals is not the function this migration expects'; end if;
  execute replace(def, was, $s$      jsonb_build_object('key', 'vendor', 'name', 'Vendors', 'open', _vendor_open(),
        'blurb', 'Firms the district buys from: your orders, your invoices, and when each one was paid. Sign in with the email the district invited.'),
$s$ || was);
end $do$;
do $$ declare f text; begin
  foreach f in array array['link_vendor_account(text)', 'vendor_home(text)', 'accept_vendor_terms(text)', 'vendor_screen(text,uuid,text,text)', 'vendor_send_invoice(text,uuid,text,date,numeric,text,numeric,text,text,text)', 'vendor_ask(text,uuid,text,text)', 'vendor_upload_path(text,uuid,text,text)', 'vendor_file_ok(text,boolean)'] loop
    execute format('revoke execute on function %s from public, anon', f); execute format('grant execute on function %s to authenticated', f);
  end loop;
end $$;
select _hand_functions_to_app();
