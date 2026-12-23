-- 0481: sealed bids sent electronically (the gap plan of 2026-12-22, merge 4). OFF for every district until it turns the setting
-- on with its own terms: whether and how a district may take bids this way is for the district's attorney, and nothing here says.
--
-- How a bid stays sealed
--   * What a firm sends (amount, note, files) goes to bid_sealed and bid_sealed_files. No role can read those tables, no
--     function returns them to staff, and the district backup leaves them out, with who sent one (bid_envelopes). The audit log
--     says nothing about a sealed bid until the opening. Until then staff are not told how many came in, from whom or for how much.
--   * The server's clock decides what is late, never the firm's. A late bid is refused; the try is kept in bid_late and
--     reaches the audit log at the opening, since who tried late also says who had not bid.
--   * Two people open them, within half an hour of each other, after the deadline. Only then do amounts and names move to
--     bid_opened and on to solicitation_responses (0131), under the reading rules those already have (0223).
--   * A cancelled procurement's bids are never opened.
-- What it is not: a person who runs the database itself can read any table in it. docs/security.md says who that is.

insert into settings (org_id, key, value, basis, category, label, value_type, owner)
select o.id, k, v::jsonb, b, 'Finance', l, t, 'department:purchasing' from organizations o cross join (values
  ('electronic_bids', 'false', 'Off until you turn it on. Have your attorney confirm that the district may take sealed bids this way, and under which board policy, first.', 'Take sealed bids electronically', 'boolean'),
  ('bidder_terms', '""', 'What each firm reads and accepts before it can get a bid package. Have your attorney write it: how a bid is signed, when it counts as received, and what happens if the site is down.', 'Terms for firms that send bids', 'text')) z(k, v, b, l, t) on conflict do nothing;
insert into authority_rules (org_id, action, role_min, note) select o.id, x.a, x.r, x.n from organizations o cross join (values
  ('procurement.bids.post', 'Manager', 'Purchasing: put a bid package online, add an addendum, move the deadline'),
  ('procurement.bids.open', 'Specialist', 'Purchasing: open sealed bids after the deadline. Two people, never one')) x(a, r, n)
 where not exists (select 1 from authority_rules r where r.org_id = o.id and r.action = x.a);

create table bid_postings (
  solicitation text not null, summary text not null check (length(trim(summary)) >= 10), send text not null check (length(trim(send)) >= 10), amount_asked boolean not null default true, questions_until timestamptz,
  posted_by uuid references people(id) deferrable, posted_at timestamptz not null default now(), opening_by uuid references people(id) deferrable, opening_at timestamptz, opened_by uuid references people(id) deferrable, opened_at timestamptz,
  check (opened_by is null or opened_by <> opening_by)
);
select _org_table('bid_postings');
alter table bid_postings add primary key (org_id, solicitation), add foreign key (org_id, solicitation) references solicitations (org_id, id);
create table bid_files (id uuid primary key default gen_random_uuid(), solicitation text not null, kind text not null check (kind in ('Package', 'Addendum')), title text not null, document uuid not null references documents(id), added_by uuid references people(id) deferrable, added_at timestamptz not null default now());
select _org_table('bid_files');
alter table bid_files add foreign key (org_id, solicitation) references bid_postings (org_id, solicitation);
create table bid_firms (
  id uuid primary key default gen_random_uuid(), firm text not null, contact text not null, email text not null check (email = lower(email)), phone text, auth_user_id uuid, terms_hash text, terms_at timestamptz, vendor uuid references records(id) deferrable, vendor_by uuid references people(id) deferrable, created_at timestamptz not null default now()
);
select _org_table('bid_firms');
alter table bid_firms add constraint bid_firms_once unique (org_id, email);
create unique index bid_firms_one_sign_in on bid_firms (org_id, auth_user_id);
-- Who took which file, and when. A firm here hears about every addendum
create table bid_downloads (solicitation text not null, firm uuid not null references bid_firms(id) on delete cascade, file uuid not null references bid_files(id) on delete cascade, at timestamptz not null default now());
select _org_table('bid_downloads');
alter table bid_downloads add primary key (org_id, firm, file);
create table bid_questions (id uuid primary key default gen_random_uuid(), solicitation text not null, firm uuid not null references bid_firms(id) on delete cascade, question text not null, asked_at timestamptz not null default now(), answer text, answered_by uuid references people(id) deferrable, answered_at timestamptz);
select _org_table('bid_questions');
alter table bid_questions add foreign key (org_id, solicitation) references bid_postings (org_id, solicitation);
create table bid_envelopes (
  id uuid primary key default gen_random_uuid(), solicitation text not null, firm uuid not null references bid_firms(id) on delete cascade, status text not null default 'Draft' check (status in ('Draft', 'Sealed', 'Withdrawn', 'Opened', 'Never opened')),
  started_at timestamptz not null default now(), sent_at timestamptz, receipt text, withdrawn_at timestamptz
);
select _org_table('bid_envelopes');
alter table bid_envelopes add foreign key (org_id, solicitation) references bid_postings (org_id, solicitation);
create unique index bid_envelopes_once on bid_envelopes (org_id, solicitation, firm) where status in ('Draft', 'Sealed', 'Opened');
create table bid_sealed (envelope uuid primary key references bid_envelopes(id) on delete cascade, amount numeric(14,2) check (amount >= 0), note text, signer text not null);
select _org_table('bid_sealed');
create table bid_sealed_files (envelope uuid not null references bid_envelopes(id) on delete cascade, path text not null, title text not null, at timestamptz not null default now(), primary key (envelope, path));
select _org_table('bid_sealed_files');
-- The record of an opening: what each firm sent, from the moment two people opened it. This one is in the district's backup
create table bid_opened (id uuid primary key default gen_random_uuid(), envelope uuid not null, solicitation text not null, firm uuid not null references bid_firms(id), amount numeric(14,2), note text, signer text not null, files jsonb not null default '[]', receipt text not null, sent_at timestamptz not null, opened_at timestamptz not null default now());
select _org_table('bid_opened');
alter table bid_opened add unique (org_id, envelope);
alter table bid_opened add foreign key (org_id, solicitation) references bid_postings (org_id, solicitation);
create table bid_uploads (path text not null, firm uuid not null references bid_firms(id) on delete cascade, solicitation text not null, at timestamptz not null default now());
select _org_table('bid_uploads');
alter table bid_uploads add primary key (org_id, path, firm);
-- Who tried something after the deadline. Said in the audit log only at the opening
create table bid_late (id uuid primary key default gen_random_uuid(), solicitation text not null, firm uuid not null references bid_firms(id) on delete cascade, doing text not null, at timestamptz not null default now());
select _org_table('bid_late');
select _legal_hold_guard_on(t) from unnest(array['bid_late', 'bid_postings', 'bid_files', 'bid_firms', 'bid_downloads', 'bid_questions', 'bid_envelopes', 'bid_sealed', 'bid_sealed_files', 'bid_opened', 'bid_uploads']::regclass[]) t;
-- No read policy on any of them: the screens below say what each person may see, and when.

-- A backup is a copy somebody can open. What is sealed stays out of it, and so does who sent it (bid_envelopes)
do $do$
declare def text := pg_get_functiondef('_backup_excluded()'::regprocedure); was text := $s$'backup_events', 'district_copies']$s$;
begin
  if position(was in def) = 0 then raise exception '0481: _backup_excluded is not the function this migration expects'; end if;
  execute replace(def, was, $s$'backup_events', 'district_copies', 'bid_envelopes', 'bid_sealed', 'bid_sealed_files', 'bid_uploads', 'bid_late']$s$);
end $do$;

-- ---------------------------------------------------------------- small pieces
create function _bids_on() returns boolean language sql stable security definer set search_path = public as $$
  select coalesce((_setting('electronic_bids') #>> '{}')::boolean, false) and length(coalesce(_setting('bidder_terms') #>> '{}', '')) >= 40 and exists (select 1 from org_stacks where org_id = current_org() and stack_id = 'procurement') $$;
create function _bids_hash() returns text language sql stable security definer set search_path = public, extensions as $$ select encode(digest(coalesce(_setting('bidder_terms') #>> '{}', ''), 'sha256'), 'hex') $$;
-- Online and not opened: its bids are sealed, its deadline moves one way, and nothing is typed in for it
create function _bids_sealed(p_id text) returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from bid_postings p join solicitations s on s.org_id = p.org_id and s.id = p.solicitation where p.org_id = current_org() and p.solicitation = p_id and p.opened_at is null and s.status = 'Open') $$;
create function _bid_live(p_id text) returns boolean language sql stable security definer set search_path = public as $$
  select _bids_sealed(p_id) and exists (select 1 from solicitations where org_id = current_org() and id = p_id and due_at > now()) $$;
-- Where a bid's file is read from: a bucket of its own. The demo's made-up files ship with the website
create function _bid_path(p text) returns text language sql immutable set search_path = public as $$ select case when p like 'sample/%' then p else 'sealed-bids/' || p end $$;
create function _bid_mail(p_id text, p_subject text, p_body text) returns int language plpgsql security definer set search_path = public as $$
declare f record; n int := 0;
begin
  for f in select distinct b.email, b.contact from bid_firms b where b.org_id = current_org() and exists (select 1 from bid_downloads d where d.firm = b.id and d.solicitation = p_id) loop
    perform _queue_email('bid_notice', null, f.email, f.contact, p_subject, format(E'Hello %s,\n\n%s', split_part(f.contact, ' ', 1), p_body), _portal_link('bids'), 'Open the bid page'); n := n + 1;
  end loop;
  return n;
end $$;

-- ---------------------------------------------------------------- what Purchasing does
create function post_bid(p_solicitation text, p_summary text, p_send text, p_due_at timestamptz default null, p_questions_until timestamptz default null, p_amount_asked boolean default true) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('procurement.bids.post', dept_for('purchasing')); s solicitations; b bid_postings; due timestamptz;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if not _bids_on() then return refuse('procurement.bids.post', 'Electronic bids are off. Turn them on in Settings, with your district''s own terms.', p_solicitation); end if;
  select * into s from solicitations where org_id = current_org() and id = p_solicitation for update;
  if s.id is null or s.status <> 'Open' then return refuse('procurement.bids.post', 'That procurement is not open. Open it on Procurement, then put it out for bid here.', p_solicitation); end if;
  select * into b from bid_postings where org_id = current_org() and solicitation = p_solicitation;
  if b.solicitation is null and exists (select 1 from solicitation_responses where org_id = current_org() and solicitation = p_solicitation) then return refuse('procurement.bids.post', 'It already has responses typed in. Bids sent here have to be the only ones read before the opening.', p_solicitation); end if;
  due := case when b.solicitation is null then coalesce(p_due_at, s.due_at) else s.due_at end;
  if due is null or due <= now() then return refuse('procurement.bids.post', 'That deadline has passed or is missing. Set one that is still ahead.', p_solicitation); end if;
  if length(trim(coalesce(p_summary, ''))) < 10 or length(trim(coalesce(p_send, ''))) < 10 then return refuse('procurement.bids.post', 'The package has no description. Say what is being bought, and what each firm has to send.', p_solicitation); end if;
  if p_questions_until is not null and p_questions_until >= due then return refuse('procurement.bids.post', 'Questions have to stop before the deadline. Choose an earlier last day for them.', p_solicitation); end if;
  insert into bid_postings (solicitation, summary, send, amount_asked, questions_until, posted_by) values (p_solicitation, trim(p_summary), trim(p_send), coalesce(p_amount_asked, true), p_questions_until, current_person_id())
    on conflict (org_id, solicitation) do update set summary = excluded.summary, send = excluded.send, amount_asked = excluded.amount_asked, questions_until = excluded.questions_until;
  update solicitations set due_at = due where org_id = current_org() and id = p_solicitation;
  if b.solicitation is null then perform _publish('procurement.bids.posted', jsonb_build_object('solicitation', p_solicitation, 'due', due), null); end if;
  perform write_audit('procurement.bids.post', 'Allowed', format('%s %s, due %s', p_solicitation, case when b.solicitation is null then 'put online' else 'changed' end, _gc_when(due)));
  return a || jsonb_build_object('id', p_solicitation);
end $$;
create function add_bid_file(p_solicitation text, p_document uuid, p_title text) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('procurement.bids.post', dept_for('purchasing')); k text; n int := 0; s solicitations;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if not _bid_live(p_solicitation) then return refuse('procurement.bids.post', 'The deadline has passed, or it is not online. Nothing in the package changes after the deadline.', p_solicitation); end if;
  if length(trim(coalesce(p_title, ''))) < 3 or not exists (select 1 from documents where org_id = current_org() and id = p_document and storage_path is not null) then return refuse('procurement.bids.post', 'The file or its name is missing. Choose the file and name it.', p_solicitation); end if;
  select * into s from solicitations where org_id = current_org() and id = p_solicitation;
  -- Once a firm has the package, anything more is an addendum: every firm that has it hears, and has to get it before it bids
  k := case when exists (select 1 from bid_downloads where org_id = current_org() and solicitation = p_solicitation) then 'Addendum' else 'Package' end;
  insert into bid_files (solicitation, kind, title, document, added_by) values (p_solicitation, k, trim(p_title), p_document, current_person_id());
  if k = 'Addendum' then n := _bid_mail(p_solicitation, 'Addendum: ' || s.title, format(E'%s added an addendum to %s: %s.\n\nRead it before you send your bid. If you already sent one, withdraw it and send it again if the addendum changes it. Bids are due %s.', _district_display(), s.title, trim(p_title), _gc_when(s.due_at))); end if;
  perform write_audit('procurement.bids.post', 'Allowed', format('%s: %s "%s"%s', p_solicitation, lower(k), trim(p_title), case when n > 0 then format(', %s told', _n_words(n, 'firm', 'firms')) else '' end));
  return a || jsonb_build_object('kind', k, 'told', n);
end $$;
create function answer_bid_question(p_id uuid, p_answer text) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('procurement.solicitation.manage', dept_for('purchasing')); q bid_questions; s solicitations;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into q from bid_questions where org_id = current_org() and id = p_id;
  if q.id is null or not _bid_live(q.solicitation) then return refuse('procurement.solicitation.manage', 'The deadline has passed, or that question is gone. Look at the package again to see what is still waiting.', p_id::text); end if;
  if q.answer is not null then return refuse('procurement.solicitation.manage', 'It is answered. Firms have read it, so put a change in an addendum.', p_id::text); end if;
  if length(trim(coalesce(p_answer, ''))) < 2 then return refuse('procurement.solicitation.manage', 'The answer is empty. Write it, and every firm that has the package reads it.', p_id::text); end if;
  update bid_questions set answer = trim(p_answer), answered_by = current_person_id(), answered_at = now() where id = p_id;
  select * into s from solicitations where org_id = current_org() and id = q.solicitation;
  perform _bid_mail(s.id, 'A question was answered: ' || s.title, format(E'%s answered a question about %s. Every firm sees the same question and answer, and no firm is named.', _district_display(), s.title));
  perform write_audit('procurement.solicitation.manage', 'Allowed', format('%s: a bidder''s question answered for every firm', s.id));
  return a;
end $$;
create function move_bid_deadline(p_solicitation text, p_due_at timestamptz, p_why text) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('procurement.bids.post', dept_for('purchasing')); s solicitations; n int;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into s from solicitations where org_id = current_org() and id = p_solicitation for update;
  if not _bid_live(p_solicitation) then return refuse('procurement.bids.post', 'The deadline has passed, or it is not online. Nothing in the package changes after the deadline.', p_solicitation); end if;
  if p_due_at is null or p_due_at <= s.due_at then return refuse('procurement.bids.post', 'A deadline only moves later. Choose a time after the one it has.', p_solicitation); end if;
  if length(trim(coalesce(p_why, ''))) < 5 then return refuse('procurement.bids.post', 'Say why. Every firm that has the package reads it.', p_solicitation); end if;
  update solicitations set due_at = p_due_at where org_id = current_org() and id = p_solicitation;
  n := _bid_mail(p_solicitation, 'New deadline: ' || s.title, format(E'%s moved the deadline for %s to %s.\n\n%s\n\nA bid you already sent still stands.', _district_display(), s.title, _gc_when(p_due_at), trim(p_why)));
  perform write_audit('procurement.bids.post', 'Allowed', format('%s deadline moved from %s to %s: %s', p_solicitation, _gc_when(s.due_at), _gc_when(p_due_at), trim(p_why)));
  return a || jsonb_build_object('told', n);
end $$;
create function start_bid_opening(p_solicitation text) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('procurement.bids.open', dept_for('purchasing')); s solicitations; b bid_postings;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into b from bid_postings where org_id = current_org() and solicitation = p_solicitation for update;
  select * into s from solicitations where org_id = current_org() and id = p_solicitation;
  if not _bids_sealed(p_solicitation) then return refuse('procurement.bids.open', 'There is nothing sealed to open. Bids show here once a firm sends one.', p_solicitation); end if;
  if s.due_at > now() then return refuse('procurement.bids.open', format('Bids stay sealed until %s. Come back then with a second person.', _gc_when(s.due_at)), p_solicitation); end if;
  update bid_postings set opening_by = current_person_id(), opening_at = now() where org_id = current_org() and solicitation = p_solicitation;
  perform write_audit('procurement.bids.open', 'Allowed', format('%s: first person ready to open', p_solicitation));
  return a;
end $$;
create function _bid_response(p_envelope uuid) returns boolean language plpgsql security definer set search_path = public as $$
declare e bid_opened; v uuid;
begin
  select * into e from bid_opened where org_id = current_org() and envelope = p_envelope; select vendor into v from bid_firms where id = e.firm;
  if e.envelope is null or v is null then return false; end if;
  insert into solicitation_responses (solicitation, vendor, amount, received_at, note, entered_by) values (e.solicitation, v, e.amount, e.sent_at, concat_ws('. ', 'Sent electronically, receipt ' || e.receipt, e.note), current_person_id()) on conflict (org_id, solicitation, vendor) do nothing;
  return true;
end $$;
create function open_bids(p_solicitation text) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('procurement.bids.open', dept_for('purchasing')); s solicitations; b bid_postings; e record; n int := 0; un int := 0;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into b from bid_postings where org_id = current_org() and solicitation = p_solicitation for update;
  select * into s from solicitations where org_id = current_org() and id = p_solicitation;
  if not _bids_sealed(p_solicitation) then return refuse('procurement.bids.open', 'There is nothing sealed to open. Bids show here once a firm sends one.', p_solicitation); end if;
  if s.due_at > now() then return refuse('procurement.bids.open', format('Bids stay sealed until %s. Come back then with a second person.', _gc_when(s.due_at)), p_solicitation); end if;
  if b.opening_by is null or b.opening_at < now() - interval '30 minutes' then return refuse('procurement.bids.open', 'Two people open bids together. The first one starts it, and the second opens them within half an hour.', p_solicitation); end if;
  if b.opening_by = current_person_id() then return refuse('procurement.bids.open', 'You started the opening, so someone else opens them. Ask a second person who may open bids to press it.', p_solicitation); end if;
  for e in select x.*, z.amount, z.note, z.signer from bid_envelopes x join bid_sealed z on z.envelope = x.id where x.org_id = current_org() and x.solicitation = p_solicitation and x.status = 'Sealed' order by x.sent_at loop
    update bid_envelopes set status = 'Opened' where id = e.id;
    insert into bid_opened (envelope, solicitation, firm, amount, note, signer, receipt, sent_at, files) values (e.id, p_solicitation, e.firm, e.amount, e.note, e.signer, e.receipt, e.sent_at, (select coalesce(jsonb_agg(jsonb_build_object('title', f.title, 'path', f.path) order by f.at), '[]') from bid_sealed_files f where f.envelope = e.id));
    perform write_audit('procurement.bids.open', 'Allowed', format('%s: receipt %s, which came in %s, opened', p_solicitation, e.receipt, _gc_when(e.sent_at)));
    if not _bid_response(e.id) then un := un + 1; end if;
    n := n + 1;
  end loop;
  for e in select l.*, f.firm as name from bid_late l join bid_firms f on f.id = l.firm where l.org_id = current_org() and l.solicitation = p_solicitation order by l.at loop
    perform write_audit('procurement.bidder.late', 'Denied', format('%s: %s tried to %s after the deadline, at %s', p_solicitation, e.name, e.doing, _gc_when(e.at)));
  end loop;
  update bid_postings set opened_by = current_person_id(), opened_at = now() where org_id = current_org() and solicitation = p_solicitation;
  update solicitations set opened_at = now() where org_id = current_org() and id = p_solicitation;
  perform _publish('procurement.bids.opened', jsonb_build_object('solicitation', p_solicitation, 'bids', n), null);
  perform write_audit('procurement.bids.open', 'Allowed', format('%s: %s opened, started by %s; %s withdrawn before the deadline', p_solicitation, _n_words(n, 'bid', 'bids'), _site_name(b.opening_by, null), (select count(*) from bid_envelopes where org_id = current_org() and solicitation = p_solicitation and status = 'Withdrawn')));
  return a || jsonb_build_object('opened', n, 'unmatched', un);
end $$;
create function match_bid_firm(p_firm uuid, p_vendor_key text) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('procurement.solicitation.manage', dept_for('purchasing')); v uuid; e record; n int := 0; typed text;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  -- A firm is a name only once its bid is open
  if not exists (select 1 from bid_opened where org_id = current_org() and firm = p_firm) then return refuse('procurement.solicitation.manage', 'That firm has no opened bid. Open the bids first.', p_firm::text); end if;
  if (select vendor from bid_firms where org_id = current_org() and id = p_firm) is not null then return refuse('procurement.solicitation.manage', 'That firm is already matched. Its bid is on the procurement under that vendor.', p_firm::text); end if;
  select id into v from records where org_id = current_org() and kind = 'vendor' and key = p_vendor_key;
  if v is null then return refuse('procurement.solicitation.manage', 'Choose a vendor. Add the firm on Vendors first if it is new.', p_vendor_key); end if;
  if exists (select 1 from bid_firms where org_id = current_org() and vendor = v and id <> p_firm) then return refuse('procurement.solicitation.manage', 'Another firm here is already matched to that vendor. Check which one is right.', p_vendor_key); end if;
  -- a bid someone typed in for that vendor never takes the place of the one the firm sent
  select x.solicitation into typed from bid_opened x join solicitation_responses r on r.org_id = x.org_id and r.solicitation = x.solicitation and r.vendor = v where x.org_id = current_org() and x.firm = p_firm limit 1;
  if typed is not null then return refuse('procurement.solicitation.manage', format('%s already has a bid typed in for that vendor. Check which vendor this firm is.', typed), p_vendor_key); end if;
  update bid_firms set vendor = v, vendor_by = current_person_id() where org_id = current_org() and id = p_firm;
  for e in select x.envelope from bid_opened x join solicitations s on s.org_id = x.org_id and s.id = x.solicitation where x.org_id = current_org() and x.firm = p_firm and s.status = 'Open' loop perform _bid_response(e.envelope); n := n + 1; end loop;
  perform write_audit('procurement.solicitation.manage', 'Allowed', format('Bidder matched to vendor %s; %s added to procurements', p_vendor_key, _n_words(n, 'bid', 'bids')));
  return a || jsonb_build_object('added', n);
end $$;

-- The older steps know about a procurement that is online: no typed-in response before the opening, no quiet change of the
-- deadline, and a cancelled one's bids are never opened
do $do$
declare def text; was text;
begin
  def := pg_get_functiondef('record_solicitation_response(text,text,numeric,timestamptz,text)'::regprocedure); was := $s$  select id into v from records where kind = 'vendor' and key = p_vendor_key;$s$;
  if position(was in def) = 0 then raise exception '0481: record_solicitation_response is not the function this migration expects'; end if;
  execute replace(def, was, $s$  if _bids_sealed(p_id) then return refuse('procurement.solicitation.manage', 'Its bids are sealed. Type in a paper bid after the opening.', p_id); end if;
$s$ || was || $s$
  if exists (select 1 from bid_opened o join bid_firms f on f.id = o.firm where o.org_id = current_org() and o.solicitation = p_id and f.vendor = v) then return refuse('procurement.solicitation.manage', 'That vendor sent its bid electronically. What it sent does not change.', p_id); end if;$s$);
  def := pg_get_functiondef('save_solicitation_timeline(text,date,date,timestamptz,timestamptz)'::regprocedure); was := $s$  update solicitations set first_notice_on = p_first_notice_on,$s$;
  if position(was in def) = 0 then raise exception '0481: save_solicitation_timeline is not the function this migration expects'; end if;
  execute replace(def, was, $s$  if _bids_sealed(p_id) and (p_due_at is distinct from s.due_at or p_opened_at is distinct from s.opened_at) then return refuse('procurement.solicitation.manage', 'Its bids are sealed. Move the deadline, or open the bids, on Sealed bids.', p_id); end if;
$s$ || was);
  def := pg_get_functiondef('cancel_solicitation(text,text)'::regprocedure); was := $s$  update requisitions set solicitation = null where id = s.requisition$s$;
  if position(was in def) = 0 then raise exception '0481: cancel_solicitation is not the function this migration expects'; end if;
  execute replace(def, was, $s$  if exists (select 1 from bid_postings where org_id = current_org() and solicitation = p_id and opened_at is null) then
    update bid_envelopes set status = 'Never opened' where org_id = current_org() and solicitation = p_id and status in ('Draft', 'Sealed');
    perform _bid_mail(p_id, 'Cancelled: ' || s.title, format(E'%s cancelled %s. A bid you sent was never opened, and never will be.', _district_display(), s.title));
  end if;
$s$ || was);
end $do$;

-- ---------------------------------------------------------------- the firm's side, from the district's portal
create function _bidder(p_district text) returns bid_firms language plpgsql security definer set search_path = public as $$
declare o record; b bid_firms; anon boolean := coalesce((auth.jwt() ->> 'is_anonymous')::boolean, false);
begin
  if auth.uid() is null then return null; end if;
  select * into o from _hire_orgs(p_district) limit 1;
  if o.id is null or (anon and o.kind <> 'sandbox') then return null; end if;
  perform set_config('k12.org', o.id::text, true);
  if not _bids_on() then return null; end if;
  if anon then select * into b from bid_firms where org_id = o.id order by created_at, firm limit 1;
  else select * into b from bid_firms where org_id = o.id and auth_user_id = auth.uid(); end if;
  return b;
end $$;
create function _bidder_ready(p_district text) returns bid_firms language plpgsql security definer set search_path = public as $$
declare b bid_firms := _bidder(p_district);
begin
  if b.id is null or b.terms_hash is distinct from _bids_hash() then return null; end if;
  return b;
end $$;
create function _bidder_no() returns jsonb language sql immutable set search_path = public as $$ select jsonb_build_object('allowed', false, 'reason', 'Sign in and accept the district''s terms first.') $$;
-- What anyone may see without signing in: what is out for bid, and until when
create function public_bids(p_district text) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare o record;
begin
  select * into o from _hire_orgs(p_district) limit 1;
  if o.id is null then return jsonb_build_object('found', false); end if;
  perform set_config('k12.org', o.id::text, true);
  if not _bids_on() then return jsonb_build_object('found', true, 'open', false); end if;
  return jsonb_build_object('found', true, 'open', true, 'bids', (select coalesce(jsonb_agg(jsonb_build_object('id', s.id, 'title', s.title, 'method', s.method, 'due', _gc_when(s.due_at), 'summary', p.summary) order by s.due_at), '[]') from bid_postings p join solicitations s on s.org_id = p.org_id and s.id = p.solicitation where p.org_id = o.id and s.status = 'Open' and s.due_at > now()));
end $$;
create function bidder_home(p_district text) returns jsonb language plpgsql security definer set search_path = public as $$
declare b bid_firms := _bidder(p_district); h text := _bids_hash();
begin
  if not _bids_on() then return jsonb_build_object('found', true, 'open', false); end if;
  return jsonb_build_object('found', true, 'open', true, 'bidder', b.id is not null, 'firm', b.firm, 'contact', b.contact, 'terms_due', b.terms_hash is distinct from h, 'terms', case when b.terms_hash is distinct from h then _setting('bidder_terms') #>> '{}' end);
end $$;
create function register_bidder(p_district text, p_firm text, p_contact text, p_phone text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare o record; em text := lower(coalesce(auth.jwt() ->> 'email', '')); b bid_firms;
begin
  if auth.uid() is null or em = '' or coalesce((auth.jwt() ->> 'is_anonymous')::boolean, false) then return jsonb_build_object('allowed', false, 'reason', 'Sign in with your email.'); end if;
  b := _bidder(p_district); select * into o from _hire_orgs(p_district) limit 1;
  if o.id is null or not _bids_on() then return jsonb_build_object('allowed', false, 'reason', 'This district does not take bids here.'); end if;
  if auth_user_for_email(em) is distinct from auth.uid() then return jsonb_build_object('allowed', false, 'reason', 'Confirm your email first.'); end if;
  if exists (select 1 from people where org_id = o.id and lower(email) = em and active) then return jsonb_build_object('allowed', false, 'reason', 'That is a district employee''s address. An employee cannot bid here.'); end if;
  if length(trim(coalesce(p_firm, ''))) < 2 or length(trim(coalesce(p_contact, ''))) < 3 then return jsonb_build_object('allowed', false, 'reason', 'Enter your firm''s legal name and your own name.'); end if;
  -- One email, one firm. A name change after a bid would change who sent it
  if b.id is not null and exists (select 1 from bid_envelopes where firm = b.id and status in ('Sealed', 'Opened')) and trim(p_firm) <> b.firm then return jsonb_build_object('allowed', false, 'reason', 'Your firm has a bid here, so its name stays. Ask Purchasing.'); end if;
  -- One sign-in, one firm, whatever becomes of the email: the same person comes back to the same firm, and a sign-in made again for a confirmed email takes over its firm
  if b.id is not null and exists (select 1 from bid_firms where org_id = o.id and email = em and id <> b.id) then return jsonb_build_object('allowed', false, 'reason', 'Another firm here is registered with that email. Ask Purchasing.'); end if;
  if b.id is null then select * into b from bid_firms where org_id = o.id and email = em; end if;
  if b.id is null then insert into bid_firms (firm, contact, email, phone, auth_user_id) values (left(trim(p_firm), 200), left(trim(p_contact), 120), em, nullif(left(trim(p_phone), 40), ''), auth.uid());
  else update bid_firms set firm = case when exists (select 1 from bid_envelopes where firm = b.id and status in ('Sealed', 'Opened')) then firm else left(trim(p_firm), 200) end, contact = left(trim(p_contact), 120), phone = nullif(left(trim(p_phone), 40), ''), email = em, auth_user_id = auth.uid() where id = b.id; end if;
  perform write_audit('procurement.bidder.register', 'Allowed', format('%s registered to bid', left(trim(p_firm), 200)));
  return jsonb_build_object('allowed', true);
end $$;
create function accept_bidder_terms(p_district text) returns jsonb language plpgsql security definer set search_path = public as $$
declare b bid_firms := _bidder(p_district);
begin
  if b.id is null then return _bidder_no(); end if;
  update bid_firms set terms_hash = _bids_hash(), terms_at = now() where id = b.id;
  perform write_audit('procurement.bidder.terms', 'Allowed', format('%s, for %s, accepted the terms', b.contact, b.firm));
  return jsonb_build_object('allowed', true);
end $$;
create function _bid_missing(p_id text, p_firm uuid) returns int language sql stable security definer set search_path = public as $$
  select count(*)::int from bid_files f where f.org_id = current_org() and f.solicitation = p_id and not exists (select 1 from bid_downloads d where d.file = f.id and d.firm = p_firm) $$;
create function bidder_get_files(p_district text, p_id text) returns jsonb language plpgsql security definer set search_path = public as $$
declare b bid_firms := _bidder_ready(p_district); n int;
begin
  if b.id is null then return _bidder_no(); end if;
  if not exists (select 1 from bid_postings p join solicitations s on s.org_id = p.org_id and s.id = p.solicitation where p.org_id = current_org() and p.solicitation = p_id and s.status <> 'Cancelled') then return jsonb_build_object('allowed', false, 'reason', 'That is not out for bid.'); end if;
  insert into bid_downloads (solicitation, firm, file) select p_id, b.id, f.id from bid_files f where f.org_id = current_org() and f.solicitation = p_id on conflict do nothing;
  get diagnostics n = row_count;
  if n > 0 then perform write_audit('procurement.bidder.files', 'Allowed', format('%s: %s took %s', p_id, b.firm, _n_words(n, 'file', 'files'))); end if;
  return jsonb_build_object('allowed', true, 'files', n);
end $$;
create function bidder_ask(p_district text, p_id text, p_question text) returns jsonb language plpgsql security definer set search_path = public as $$
declare b bid_firms := _bidder_ready(p_district); p bid_postings;
begin
  if b.id is null then return _bidder_no(); end if;
  select * into p from bid_postings where org_id = current_org() and solicitation = p_id;
  if not _bid_live(p_id) or coalesce(p.questions_until, 'infinity') <= now() then return jsonb_build_object('allowed', false, 'reason', 'The time for questions has passed.'); end if;
  if length(trim(coalesce(p_question, ''))) < 5 then return jsonb_build_object('allowed', false, 'reason', 'Write your question.'); end if;
  if (select count(*) from bid_questions where org_id = current_org() and firm = b.id and asked_at > now() - interval '1 day') >= 30 then return jsonb_build_object('allowed', false, 'reason', 'That is thirty questions today. Put the rest in one tomorrow.'); end if;
  insert into bid_questions (solicitation, firm, question) values (p_id, b.id, left(trim(p_question), 4000));
  return jsonb_build_object('allowed', true);
end $$;
-- The one place that says whether a bid may still change, by the server's clock
create function _bid_gate(p_id text, p_firm bid_firms, p_doing text) returns text language plpgsql security definer set search_path = public as $$
declare s solicitations;
begin
  if p_firm.id is null then return _bidder_no() ->> 'reason'; end if;
  select * into s from solicitations where org_id = current_org() and id = p_id;
  if s.id is null or not _bids_sealed(p_id) then return 'That is not out for bid.'; end if;
  if s.due_at <= now() then
    insert into bid_late (solicitation, firm, doing) values (p_id, p_firm.id, p_doing);
    return format('Bids were due %s by the district''s clock. A late bid is not taken.', _gc_when(s.due_at));
  end if;
  -- Only a firm on record as having the package has a bid, so nothing said about those firms says who is bidding
  if not exists (select 1 from bid_downloads where org_id = current_org() and solicitation = p_id and firm = p_firm.id) then return 'You have not taken the bid package yet. Get it and read it first.'; end if;
  return null;
end $$;
create function _bid_draft(p_id text, p_firm uuid) returns uuid language plpgsql security definer set search_path = public as $$
declare e uuid;
begin
  select id into e from bid_envelopes where org_id = current_org() and solicitation = p_id and firm = p_firm and status = 'Draft';
  if e is null then insert into bid_envelopes (solicitation, firm) values (p_id, p_firm) returning id into e; end if;
  return e;
end $$;
create function _bid_is_sealed(p_id text, p_firm uuid) returns boolean language sql stable security definer set search_path = public as $$ select exists (select 1 from bid_envelopes where org_id = current_org() and solicitation = p_id and firm = p_firm and status = 'Sealed') $$;
create function bidder_upload_path(p_district text, p_id text, p_sha256 text, p_ext text) returns text language plpgsql security definer set search_path = public as $$
declare b bid_firms := _bidder_ready(p_district); v text; e text := lower(regexp_replace(coalesce(p_ext, ''), '[^A-Za-z0-9]', '', 'g'));
begin
  if _bid_gate(p_id, b, 'send a file') is not null or _bid_is_sealed(p_id, b.id) or lower(coalesce(p_sha256, '')) !~ '^[0-9a-f]{64}$' or e not in ('pdf', 'xlsx', 'docx', 'png', 'jpg', 'jpeg') then return null; end if;
  if (select count(*) from bid_uploads where org_id = current_org() and firm = b.id and at > now() - interval '1 day') >= 100 then return null; end if;
  -- Under the firm's own folder, so the same file from two firms is two files and neither can tell
  v := current_org()::text || '/' || b.id || '/' || lower(p_sha256) || '.' || e;
  insert into bid_uploads (path, firm, solicitation) values (v, b.id, p_id) on conflict (org_id, path, firm) do update set at = now(), solicitation = excluded.solicitation;
  return v;
end $$;
create function bidder_add_file(p_district text, p_id text, p_sha256 text, p_ext text, p_title text, p_caption text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare b bid_firms := _bidder_ready(p_district); no text := _bid_gate(p_id, b, 'add a file'); v text; there boolean := true;
begin
  if no is not null then return jsonb_build_object('allowed', false, 'reason', no); end if;
  if _bid_is_sealed(p_id, b.id) then return jsonb_build_object('allowed', false, 'reason', 'Your bid is sealed. Withdraw it to change it.'); end if;
  v := current_org()::text || '/' || b.id || '/' || lower(coalesce(p_sha256, '')) || '.' || lower(regexp_replace(coalesce(p_ext, ''), '[^A-Za-z0-9]', '', 'g'));
  if not exists (select 1 from bid_uploads where org_id = current_org() and path = v and firm = b.id) then return jsonb_build_object('allowed', false, 'reason', 'The file did not arrive. Try again.'); end if;
  if to_regclass('storage.objects') is not null then execute 'select exists (select 1 from storage.objects where bucket_id = $1 and name = $2)' into there using 'sealed-bids', v; end if;
  if not there then return jsonb_build_object('allowed', false, 'reason', 'The file did not finish uploading. Try again.'); end if;
  insert into bid_sealed_files (envelope, path, title) values (_bid_draft(p_id, b.id), v, left(coalesce(nullif(trim(p_caption), ''), nullif(trim(p_title), ''), 'A file'), 200)) on conflict (envelope, path) do update set title = excluded.title;
  return jsonb_build_object('allowed', true);
end $$;
create function bidder_remove_file(p_district text, p_id text, p_path text) returns jsonb language plpgsql security definer set search_path = public as $$
declare b bid_firms := _bidder_ready(p_district); no text := _bid_gate(p_id, b, 'take out a file');
begin
  if no is not null then return jsonb_build_object('allowed', false, 'reason', no); end if;
  delete from bid_sealed_files f using bid_envelopes e where e.id = f.envelope and e.org_id = current_org() and e.solicitation = p_id and e.firm = b.id and e.status = 'Draft' and f.path = p_path;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'Your bid is sealed, or that file is gone.'); end if;
  return jsonb_build_object('allowed', true);
end $$;
create function send_sealed_bid(p_district text, p_id text, p_signer text, p_amount numeric default null, p_note text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare b bid_firms := _bidder_ready(p_district); no text := _bid_gate(p_id, b, 'send a bid'); p bid_postings; e uuid; r text; s solicitations;
begin
  if no is not null then return jsonb_build_object('allowed', false, 'reason', no); end if;
  if _bid_is_sealed(p_id, b.id) then return jsonb_build_object('allowed', false, 'reason', 'Your bid is already sealed. Withdraw it to change it.'); end if;
  select * into p from bid_postings where org_id = current_org() and solicitation = p_id; select * into s from solicitations where org_id = current_org() and id = p_id;
  if _bid_missing(p_id, b.id) > 0 then return jsonb_build_object('allowed', false, 'reason', 'There are files you have not taken yet. Get them and read them first.'); end if;
  if p_amount > 99999999999 then return jsonb_build_object('allowed', false, 'reason', 'That is not an amount. Enter it in dollars.'); end if;
  if p.amount_asked and coalesce(p_amount, 0) <= 0 then return jsonb_build_object('allowed', false, 'reason', 'Enter the amount of your bid.'); end if;
  if length(trim(coalesce(p_signer, ''))) < 3 then return jsonb_build_object('allowed', false, 'reason', 'Enter the name of the person who may bind your firm.'); end if;
  e := _bid_draft(p_id, b.id);
  if not p.amount_asked and not exists (select 1 from bid_sealed_files where envelope = e) then return jsonb_build_object('allowed', false, 'reason', 'Add your proposal first.'); end if;
  r := upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 10));
  insert into bid_sealed (envelope, amount, note, signer) values (e, p_amount, nullif(left(trim(p_note), 4000), ''), left(trim(p_signer), 200)) on conflict (envelope) do update set amount = excluded.amount, note = excluded.note, signer = excluded.signer;
  update bid_envelopes set status = 'Sealed', sent_at = now(), receipt = r where id = e;
  -- No receipt goes out by email: the district's own record of what it sent would say who bid. The page keeps it.
  -- Nor does the audit log hear of it yet: the opening writes each receipt and when it came in
  return jsonb_build_object('allowed', true, 'receipt', r);
end $$;
create function withdraw_sealed_bid(p_district text, p_id text) returns jsonb language plpgsql security definer set search_path = public as $$
declare b bid_firms := _bidder_ready(p_district); no text := _bid_gate(p_id, b, 'withdraw a bid'); e bid_envelopes; n uuid;
begin
  if no is not null then return jsonb_build_object('allowed', false, 'reason', no); end if;
  select * into e from bid_envelopes where org_id = current_org() and solicitation = p_id and firm = b.id and status = 'Sealed' for update;
  if e.id is null then return jsonb_build_object('allowed', false, 'reason', 'You have no sealed bid here.'); end if;
  update bid_envelopes set status = 'Withdrawn', withdrawn_at = now() where id = e.id;
  -- The files carry over to a new draft, so a change does not mean starting again. The amount does not
  n := _bid_draft(p_id, b.id);
  insert into bid_sealed_files (envelope, path, title, at) select n, path, title, at from bid_sealed_files where envelope = e.id;
  return jsonb_build_object('allowed', true);
end $$;

create function bidder_screen(p_district text, p_tab text default null, p_ref text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare b bid_firms := _bidder_ready(p_district); me jsonb; p bid_postings; s solicitations; e bid_envelopes; r jsonb; live boolean; miss int; have boolean; fs jsonb;
begin
  if b.id is null then return _bidder_no(); end if;
  if p_ref is not null then
    select * into p from bid_postings where org_id = current_org() and solicitation = p_ref; select * into s from solicitations where org_id = current_org() and id = p_ref;
    if p.solicitation is null then return jsonb_build_object('allowed', false, 'reason', 'That is not out for bid.'); end if;
    me := jsonb_build_object('p_district', p_district, 'p_id', p_ref); live := _bid_live(p_ref); miss := _bid_missing(p_ref, b.id);
    select exists (select 1 from bid_downloads where org_id = current_org() and firm = b.id and solicitation = p_ref) into have;
    select * into e from bid_envelopes where org_id = current_org() and solicitation = p_ref and firm = b.id order by status in ('Draft', 'Sealed', 'Opened') desc, started_at desc limit 1;
    select jsonb_agg(_gc_row(jsonb_build_object('id', f.path, 'title', f.title, 'detail', 'Added ' || _gc_when(f.at), 'files', jsonb_build_array(jsonb_build_object('title', 'Open it', 'path', _bid_path(f.path))),
      'actions', case when live and e.status = 'Draft' then jsonb_build_array(_gc_a('out', 'Take it out', 'bidder_remove_file', me || jsonb_build_object('p_path', f.path), '[]', '{"done":"Taken out."}')) end)) order by f.at) into fs from bid_sealed_files f where f.envelope = e.id;
    r := jsonb_build_object('title', s.title, 'intro', p.summary, 'note', case when s.status = 'Cancelled' then 'The district cancelled this.' || case when p.opened_at is null then ' Your bid was never opened.' else '' end when not live then 'The deadline has passed. Nothing more can be sent.' when have and miss > 0 then 'There is an addendum you have not taken. Get it before you send your bid.' end,
      'tiles', jsonb_build_array(_gc_tile('Bids due', _gc_when(s.due_at), case when live then null else 'warn' end, 'By the district''s clock. It is now ' || _gc_when(now())), _gc_tile('Questions until', coalesce(_gc_when(p.questions_until), 'The deadline')),
        _gc_tile('Your bid', case coalesce(e.status, '') when 'Sealed' then 'Sealed' when 'Draft' then 'Not sent yet' when 'Opened' then 'Opened' when 'Never opened' then 'Never opened' when 'Withdrawn' then 'Withdrawn' else 'Not started' end, case e.status when 'Sealed' then 'ok' when 'Opened' then 'ok' when 'Draft' then 'warn' end, case when e.status in ('Sealed', 'Opened') then 'Receipt ' || e.receipt end)),
      'actions', case when live and (miss > 0) then jsonb_build_array(_gc_a('get', case when have then 'Get the addendum' else 'Get the bid package' end, 'bidder_get_files', me, '[]', jsonb_build_object('done', 'The files are below.', 'style', 'primary', 'confirm', case when not have then 'Get the package? The district records that your firm has it, and you hear about every addendum.' end))) else '[]'::jsonb end
        || case when live and have and miss = 0 and coalesce(e.status, '') <> 'Sealed' then jsonb_build_array(_gc_a('send', 'Seal and send your bid', 'send_sealed_bid', me, case when p.amount_asked then jsonb_build_array(_gc_f('p_amount', 'Amount of your bid', 'number', true, null, '{"as":"number"}')) else '[]'::jsonb end || jsonb_build_array(_gc_f('p_signer', 'Person who may bind your firm', 'text', true, b.contact), _gc_f('p_note', 'Note', 'long')),
             '{"done":"Sealed. Your receipt number is {receipt}.","style":"primary","confirm":"Seal and send it? No one at the district can read it before the opening. You can withdraw it until the deadline."}')) else '[]'::jsonb end,
      'sections', jsonb_build_array(
        jsonb_build_object('title', 'What to send', 'text', p.send, 'rows', '[]'::jsonb),
        _gc_sec('Your bid', fs, case when e.status = 'Sealed' then 'No files. Your amount is sealed.' when have then 'Add each file here, then seal and send.' else 'Get the bid package first.' end, jsonb_build_object('actions', case when live and have and coalesce(e.status, '') <> 'Sealed' then jsonb_build_array(_gc_a('file', 'Add a file', 'bidder_add_file', me, jsonb_build_array(_gc_f('p_caption', 'What it is', 'text')), '{"kind":"attach","accept":".pdf,.xlsx,.docx,.png,.jpg,.jpeg","done":"Added. It is not sent until you seal your bid."}'))
           when live and e.status = 'Sealed' then jsonb_build_array(_gc_a('back', 'Withdraw it', 'withdraw_sealed_bid', me, '[]', '{"confirm":"Withdraw your bid? It stops counting right now. Your files stay here, and you can send it again before the deadline.","done":"Withdrawn. Nothing is sent until you seal it again.","style":"destructive"}')) end)),
        _gc_sec('Files from the district', (select jsonb_agg(_gc_row(jsonb_build_object('id', f.id, 'title', f.title, 'detail', f.kind || ' · ' || _gc_when(f.added_at), 'status', case when z.at is null then 'Not taken yet' end, 'tone', 'warn', 'files', case when z.at is not null then jsonb_build_array(jsonb_build_object('title', 'Open it', 'path', d.storage_path)) end)) order by f.added_at) from bid_files f join documents d on d.id = f.document left join bid_downloads z on z.file = f.id and z.firm = b.id where f.org_id = current_org() and f.solicitation = p_ref), 'None yet.'),
        _gc_sec('Questions and answers', (select jsonb_agg(_gc_row(jsonb_build_object('id', q.id, 'title', q.question, 'detail', case when q.firm = b.id then 'Your question' end, 'body', q.answer, 'status', case when q.answer is null then 'Waiting for the district' else 'Answered' end, 'tone', case when q.answer is null then 'warn' else 'ok' end)) order by q.asked_at) from bid_questions q where q.org_id = current_org() and q.solicitation = p_ref and (q.answer is not null or q.firm = b.id)), 'None yet.',
          jsonb_build_object('footer', 'Every firm sees every answer. No firm is named.', 'actions', case when live and coalesce(p.questions_until, 'infinity') > now() then jsonb_build_array(_gc_a('ask', 'Ask a question', 'bidder_ask', me, jsonb_build_array(_gc_f('p_question', 'Question', 'long', true)), '{"done":"Sent to Purchasing."}')) end))));
  elsif p_tab = 'My bids' then
    r := jsonb_build_object('sections', jsonb_build_array(_gc_sec('My bids', (select jsonb_agg(_gc_row(jsonb_build_object('id', x.id, 'title', z.title, 'detail', concat_ws(' · ', x.solicitation, case when x.sent_at is not null then 'Sent ' || _gc_when(x.sent_at) else 'Due ' || _gc_when(z.due_at) end, 'Receipt ' || x.receipt), 'status', case x.status when 'Draft' then 'Not sent yet' else x.status end, 'tone', case when x.status in ('Sealed', 'Opened') then 'ok' when x.status = 'Draft' then 'warn' end, 'open', jsonb_build_object('ref', x.solicitation))) order by x.started_at desc) from bid_envelopes x join solicitations z on z.org_id = x.org_id and z.id = x.solicitation where x.org_id = current_org() and x.firm = b.id and not (x.status = 'Withdrawn' and exists (select 1 from bid_envelopes y where y.org_id = x.org_id and y.solicitation = x.solicitation and y.firm = x.firm and y.status in ('Draft', 'Sealed', 'Opened')))), 'Your firm has not sent a bid here.')));
  else
    r := jsonb_build_object('intro', format('What %s is buying. Open one to get its package, ask a question or send a sealed bid.', _district_display()), 'sections', jsonb_build_array(_gc_sec('Out for bid', (select jsonb_agg(_gc_row(jsonb_build_object('id', z.id, 'title', z.title, 'detail', concat_ws(' · ', z.id, z.method, 'Due ' || _gc_when(z.due_at)), 'status', case (select x.status from bid_envelopes x where x.org_id = z.org_id and x.solicitation = z.id and x.firm = b.id and x.status in ('Draft', 'Sealed')) when 'Sealed' then 'Your bid is sealed' when 'Draft' then 'Not sent yet' end, 'tone', 'ok', 'open', jsonb_build_object('ref', z.id))) order by z.due_at) from bid_postings q join solicitations z on z.org_id = q.org_id and z.id = q.solicitation where q.org_id = current_org() and z.status = 'Open' and z.due_at > now()), 'Nothing is out for bid right now.')));
  end if;
  return jsonb_build_object('allowed', true, 'tab', coalesce(p_tab, 'Out for bid'), 'ref', p_ref) || jsonb_build_object('tiles', '[]'::jsonb, 'actions', '[]'::jsonb, 'sections', '[]'::jsonb) || r;
end $$;

-- ---------------------------------------------------------------- Purchasing's screen, on the website and to read on the phone
create function procurement_bids_screen(p_args jsonb) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare ref text := p_args ->> 'ref'; s solicitations; p bid_postings; due boolean; n int; st jsonb;
begin
  if not (solicitation_purchasing() or reads_all()) then return null; end if;
  if ref is not null then
    select * into p from bid_postings where org_id = current_org() and solicitation = ref; select * into s from solicitations where org_id = current_org() and id = ref;
    if p.solicitation is null then return null; end if;
    due := s.due_at <= now(); select count(*) into n from bid_opened where org_id = current_org() and solicitation = ref;
    return jsonb_build_object('title', s.title, 'intro', p.summary, 'note', case when s.status = 'Cancelled' then case when p.opened_at is null then 'Cancelled. Its bids were never opened, and never will be.' else 'Cancelled after the bids were opened.' end when p.opened_at is null and due then 'The deadline has passed. Two people open the bids together.' when p.opened_at is null then 'Nobody can read a bid, or see who sent one or how many came in, before the opening.' end,
      'tiles', jsonb_build_array(_gc_tile('Bids due', _gc_when(s.due_at)), _gc_tile('Firms with the package', (select count(distinct firm) from bid_downloads where org_id = current_org() and solicitation = ref)::text),
        _gc_tile('Bids', case when p.opened_at is not null then n::text else 'Sealed' end, null, case when p.opened_at is not null then 'Opened ' || _gc_when(p.opened_at) else 'The count shows at the opening' end)),
      'actions', case when s.status <> 'Open' or p.opened_at is not null then '[]'::jsonb when due then
          case when p.opening_at is null or p.opening_at < now() - interval '30 minutes' or p.opening_by = current_person_id() then jsonb_build_array(_gc_a('start', 'Start the opening', 'start_bid_opening', jsonb_build_object('p_solicitation', ref), '[]', '{"done":"Started. A second person opens them within half an hour.","style":"primary","confirm":"Start the opening? Someone else in Purchasing has half an hour to open the bids."}'))
               else jsonb_build_array(_gc_a('open', 'Open the bids', 'open_bids', jsonb_build_object('p_solicitation', ref), '[]', jsonb_build_object('done', 'Opened.', 'style', 'primary', 'confirm', format('Open them with %s? This happens once and cannot be undone.', coalesce(_site_name(p.opening_by, null), 'the first person'))))) end
        else jsonb_build_array(
          _gc_a('file', case when exists (select 1 from bid_downloads where org_id = current_org() and solicitation = ref) then 'Add an addendum' else 'Add a file to the package' end, 'add_bid_file', jsonb_build_object('p_solicitation', ref), jsonb_build_array(_gc_f('p_title', 'What it is', 'text', true)), '{"kind":"attach","document_kind":"bid_package","done":"Added.","style":"primary"}'),
          _gc_a('later', 'Move the deadline', 'move_bid_deadline', jsonb_build_object('p_solicitation', ref), jsonb_build_array(_gc_f('p_due_at', 'New deadline', 'datetime', true, null, '{"as":"iso"}'), _gc_f('p_why', 'Why it moves. Every firm reads this', 'long', true)), '{"done":"Moved. Every firm that has the package was told."}'),
          _gc_a('edit', 'Change what it says', 'post_bid', jsonb_build_object('p_solicitation', ref), jsonb_build_array(_gc_f('p_summary', 'What is being bought', 'long', true, p.summary), _gc_f('p_send', 'What each firm sends', 'long', true, p.send), _gc_f('p_amount_asked', 'Ask for one total amount?', 'yesno', false, case when p.amount_asked then 'Yes' else 'No' end, '{"as":"bool"}'), _gc_f('p_questions_until', 'Questions until', 'datetime', false, to_char(p.questions_until at time zone _tz(), 'YYYY-MM-DD"T"HH24:MI'), '{"as":"iso"}')), '{"done":"Saved."}')) end,
      'sections', case when p.opened_at is not null then jsonb_build_array(_gc_sec('Bids, lowest first', (select jsonb_agg(_gc_row(jsonb_build_object('id', e.envelope, 'title', f.firm, 'detail', concat_ws(' · ', 'Signed by ' || e.signer, 'Sent ' || _gc_when(e.sent_at)), 'value', money_text(e.amount), 'status', case when f.vendor is null then 'Match to a vendor' end, 'tone', 'warn', 'body', e.note, 'facts', jsonb_build_array(jsonb_build_array('Receipt', e.receipt), jsonb_build_array('Contact', concat_ws(', ', f.contact, f.email, f.phone)), jsonb_build_array('Vendor', (select v.name from records v where v.id = f.vendor))),
            'files', (select jsonb_agg(jsonb_build_object('title', x ->> 'title', 'path', _bid_path(x ->> 'path'))) from jsonb_array_elements(e.files) x), 'actions', case when f.vendor is null then jsonb_build_array(_gc_a('match', 'Match to a vendor', 'match_bid_firm', jsonb_build_object('p_firm', f.id), jsonb_build_array(_gc_f('p_vendor_key', 'Vendor', 'choice', true, null, jsonb_build_object('options', (select jsonb_agg(jsonb_build_object('value', v.key, 'label', v.name) order by v.name) from records v where v.org_id = current_org() and v.kind = 'vendor')))), '{"done":"Matched. The bid is on the procurement."}')) end)) order by e.amount nulls last, f.firm) from bid_opened e join bid_firms f on f.id = e.firm where e.org_id = current_org() and e.solicitation = ref), 'No bids came in.', jsonb_build_object('footer', 'The lowest amount is not always the award. Score and award on Procurements.')))
          else '[]'::jsonb end || jsonb_build_array(
        jsonb_build_object('title', 'What each firm sends', 'text', p.send, 'rows', '[]'::jsonb),
        _gc_sec('Questions', (select jsonb_agg(_gc_row(jsonb_build_object('id', q.id, 'title', q.question, 'detail', 'Asked ' || _gc_when(q.asked_at), 'body', q.answer, 'status', case when q.answer is null then 'Needs an answer' else 'Answered' end, 'tone', case when q.answer is null then 'warn' else 'ok' end, 'actions', case when q.answer is null and not due and s.status = 'Open' then jsonb_build_array(_gc_a('say', 'Answer it', 'answer_bid_question', jsonb_build_object('p_id', q.id), jsonb_build_array(_gc_f('p_answer', 'Answer. Every firm reads it', 'long', true)), '{"done":"Answered for every firm.","style":"primary"}')) end)) order by q.answer is not null, q.asked_at) from bid_questions q where q.org_id = current_org() and q.solicitation = ref), 'None yet.', '{"footer":"The firm that asked is not shown."}'),
        _gc_sec('Files', (select jsonb_agg(_gc_row(jsonb_build_object('id', f.id, 'title', f.title, 'detail', concat_ws(' · ', f.kind, _gc_when(f.added_at), 'Taken by ' || _n_words((select count(*) from bid_downloads d where d.file = f.id), 'firm', 'firms')), 'files', jsonb_build_array(jsonb_build_object('title', 'Open it', 'path', d.storage_path)))) order by f.added_at) from bid_files f join documents d on d.id = f.document where f.org_id = current_org() and f.solicitation = ref), 'Add the package. Firms cannot bid without one.')));
  end if;
  select jsonb_agg(jsonb_build_object('value', z.id, 'label', z.id || ' ' || z.title) order by z.created_at desc) into st from solicitations z where z.org_id = current_org() and z.status = 'Open' and not exists (select 1 from bid_postings q where q.org_id = z.org_id and q.solicitation = z.id) and not exists (select 1 from solicitation_responses r where r.org_id = z.org_id and r.solicitation = z.id);
  return jsonb_build_object('intro', 'Bid packages firms get online, and the bids they send back. A bid stays sealed until two people open it after the deadline.',
    'note', case when not _bids_on() then 'Electronic bids are off. Have your attorney confirm the rules for sealed bids and write the terms, then turn them on in Settings.' end,
    'actions', case when _bids_on() and st is not null then jsonb_build_array(_gc_a('post', 'Put a procurement online', 'post_bid', '{}', jsonb_build_array(_gc_f('p_solicitation', 'Procurement', 'choice', true, null, jsonb_build_object('options', st)), _gc_f('p_summary', 'What is being bought', 'long', true), _gc_f('p_send', 'What each firm sends', 'long', true), _gc_f('p_due_at', 'Bids are due', 'datetime', true, null, '{"as":"iso"}'), _gc_f('p_questions_until', 'Questions until', 'datetime', false, null, '{"as":"iso"}'), _gc_f('p_amount_asked', 'Ask for one total amount?', 'yesno', false, 'Yes', '{"as":"bool"}')), '{"done":"It is online. Add the package next.","style":"primary","intro":"This does not take the place of a newspaper notice."}')) else '[]'::jsonb end,
    'sections', jsonb_build_array(
      _gc_sec('Ready to open', (select jsonb_agg(_gc_row(jsonb_build_object('id', z.id, 'title', z.title, 'detail', concat_ws(' · ', z.id, 'Was due ' || _gc_when(z.due_at)), 'status', case when q.opening_at > now() - interval '30 minutes' then 'Waiting for the second person' else 'Sealed' end, 'tone', 'warn', 'open', jsonb_build_object('ref', z.id))) order by z.due_at) from bid_postings q join solicitations z on z.org_id = q.org_id and z.id = q.solicitation where q.org_id = current_org() and q.opened_at is null and z.status = 'Open' and z.due_at <= now()), 'Nothing is waiting to be opened.'),
      _gc_sec('Out for bid', (select jsonb_agg(_gc_row(jsonb_build_object('id', z.id, 'title', z.title, 'detail', concat_ws(' · ', z.id, 'Due ' || _gc_when(z.due_at)), 'status', case when exists (select 1 from bid_questions x where x.org_id = z.org_id and x.solicitation = z.id and x.answer is null) then 'A question needs an answer' end, 'tone', 'warn', 'open', jsonb_build_object('ref', z.id))) order by z.due_at) from bid_postings q join solicitations z on z.org_id = q.org_id and z.id = q.solicitation where q.org_id = current_org() and z.status = 'Open' and z.due_at > now()), 'Nothing is out for bid.'),
      _gc_sec('Opened', (select jsonb_agg(_gc_row(jsonb_build_object('id', z.id, 'title', z.title, 'detail', concat_ws(' · ', z.id, 'Opened ' || _gc_when(q.opened_at)), 'value', _n_words((select count(*) from bid_opened e where e.org_id = z.org_id and e.solicitation = z.id), 'bid', 'bids'), 'status', case z.status when 'Open' then 'Not awarded yet' else z.status end, 'open', jsonb_build_object('ref', z.id))) order by q.opened_at desc) from bid_postings q join solicitations z on z.org_id = q.org_id and z.id = q.solicitation where q.org_id = current_org() and q.opened_at is not null), 'None yet.')));
end $$;
select _register_provider('screen', 'procurement.bids', 'procurement', 'procurement_bids_screen(jsonb)', 'business_office/Sealed bids');
create function procurement_bids_todo(p_args jsonb) returns table (key text, title text, detail text, due date, link text) language sql stable security definer set search_path = public as $$
  select 'bidopen:' || z.id, 'Open the bids for ' || z.title, 'Two people open them together, on the website', (z.due_at at time zone _tz())::date, '#/business_office/sealed-bids?ref=' || z.id from bid_postings q join solicitations z on z.org_id = q.org_id and z.id = q.solicitation where q.org_id = current_org() and q.opened_at is null and z.status = 'Open' and z.due_at <= now() and solicitation_purchasing()
  union all select 'bidask:' || x.id, 'Answer a question about ' || z.title, left(x.question, 160), (least(z.due_at, x.asked_at + interval '2 days') at time zone _tz())::date, '#/business_office/sealed-bids?ref=' || z.id from bid_questions x join solicitations z on z.org_id = x.org_id and z.id = x.solicitation where x.org_id = current_org() and x.answer is null and z.status = 'Open' and z.due_at > now() and solicitation_purchasing() $$;
select _register_provider('todo', 'procurement.bids', 'procurement', 'procurement_bids_todo(jsonb)', 'Sealed bids');
insert into app_menu_screens (stack, screen, needs) values
  ('business_office', 'Sealed bids', array['part:work:purchasing']::text[]);
select _register_app_screen('business_office', 'Sealed bids', 'Business and Finance', 'Sealed bids', 'envelope.badge.shield.half.filled', '_app_menu_may(text,text)', 28);

-- ---------------------------------------------------------------- the files themselves
do $$ begin
  if to_regclass('storage.buckets') is not null then
    insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types) values ('sealed-bids', 'sealed-bids', false, 26214400,
      array['application/pdf', 'image/png', 'image/jpeg', 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet', 'application/vnd.openxmlformats-officedocument.wordprocessingml.document']) on conflict (id) do nothing;
  end if;
end $$;
-- Storage asks for every read and write. A firm reaches its own files, and a package file it has taken. Staff reach a bid's file
-- only once it is on an opened bid
create function bid_file_ok(p_name text, p_write boolean) returns boolean language plpgsql security definer set search_path = public as $$
declare was text := current_setting('k12.org', true); o text := split_part(coalesce(p_name, ''), '/', 1); ok boolean;
begin
  if auth.uid() is null or coalesce((auth.jwt() ->> 'is_anonymous')::boolean, false) or o !~ '^[0-9a-f]{8}-[0-9a-f-]{27}$' then return false; end if;
  perform set_config('k12.org', o, true);
  select exists (select 1 from bid_firms f join bid_uploads u on u.org_id = f.org_id and u.firm = f.id where f.org_id = o::uuid and f.auth_user_id = auth.uid() and f.terms_hash = _bids_hash() and _bids_on() and u.path = p_name and (not p_write or (u.at > now() - interval '1 hour' and _bid_live(u.solicitation)))) into ok;
  perform set_config('k12.org', coalesce(was, ''), true);
  if not ok and not p_write and o = current_org()::text then
    select exists (select 1 from bid_opened e where e.org_id = current_org() and e.files @> jsonb_build_array(jsonb_build_object('path', p_name)) and (reads_all() or solicitation_read(e.solicitation, 'responses'))) into ok;
  end if;
  return coalesce(ok, false);
end $$;
create function bid_package_ok(p_name text) returns boolean language plpgsql security definer set search_path = public as $$
declare was text := current_setting('k12.org', true); o text := split_part(coalesce(p_name, ''), '/', 1); ok boolean;
begin
  if auth.uid() is null or coalesce((auth.jwt() ->> 'is_anonymous')::boolean, false) or o !~ '^[0-9a-f]{8}-[0-9a-f-]{27}$' then return false; end if;
  perform set_config('k12.org', o, true);
  select exists (select 1 from bid_firms f join bid_downloads d on d.org_id = f.org_id and d.firm = f.id join bid_files x on x.id = d.file join documents y on y.id = x.document where f.org_id = o::uuid and f.auth_user_id = auth.uid() and _bids_on() and y.storage_path = p_name) into ok;
  perform set_config('k12.org', coalesce(was, ''), true);
  return coalesce(ok, false);
end $$;
do $$ begin
  if to_regclass('storage.objects') is not null then
    drop policy if exists sealed_bids_insert on storage.objects; drop policy if exists sealed_bids_read on storage.objects; drop policy if exists bid_package_read on storage.objects;
    create policy sealed_bids_insert on storage.objects for insert to authenticated with check (bucket_id = 'sealed-bids' and public.bid_file_ok(name, true));
    create policy sealed_bids_read on storage.objects for select to authenticated using (bucket_id = 'sealed-bids' and public.bid_file_ok(name, false));
    create policy bid_package_read on storage.objects for select to authenticated using (bucket_id = 'district-documents' and public.bid_package_ok(name));
  end if;
end $$;

do $do$
declare def text := pg_get_functiondef('_district_portals()'::regprocedure); was text := $s$      jsonb_build_object('key', 'bond', 'name', 'Bond dashboard', 'open',$s$;
begin
  if position(was in def) = 0 then raise exception '0481: _district_portals is not the function this migration expects'; end if;
  execute replace(def, was, $s$      jsonb_build_object('key', 'bids', 'name', 'Bids', 'open', _bids_on(),
        'blurb', 'Firms: see what the district is buying, get the package, ask a question and send a sealed bid.'),
$s$ || was);
end $do$;

do $$ declare f text; begin
  foreach f in array array['bidder_home(text)', 'register_bidder(text,text,text,text)', 'accept_bidder_terms(text)', 'bidder_screen(text,text,text)', 'bidder_get_files(text,text)', 'bidder_ask(text,text,text)', 'bidder_upload_path(text,text,text,text)', 'bidder_add_file(text,text,text,text,text,text)', 'bidder_remove_file(text,text,text)', 'send_sealed_bid(text,text,text,numeric,text)', 'withdraw_sealed_bid(text,text)', 'bid_file_ok(text,boolean)', 'bid_package_ok(text)',
    'post_bid(text,text,text,timestamptz,timestamptz,boolean)', 'add_bid_file(text,uuid,text)', 'answer_bid_question(uuid,text)', 'move_bid_deadline(text,timestamptz,text)', 'start_bid_opening(text)', 'open_bids(text)', 'match_bid_firm(uuid,text)'] loop
    execute format('revoke execute on function %s from public, anon', f); execute format('grant execute on function %s to authenticated', f);
  end loop;
end $$;
revoke execute on function public_bids(text) from public; grant execute on function public_bids(text) to anon, authenticated;
revoke execute on function _bid_path(text), _bids_on(), _bids_hash(), _bids_sealed(text), _bid_live(text), _bid_mail(text, text, text), _bid_response(uuid), _bidder(text), _bidder_ready(text), _bidder_no(), _bid_missing(text, uuid), _bid_gate(text, bid_firms, text), _bid_draft(text, uuid), _bid_is_sealed(text, uuid), procurement_bids_todo(jsonb) from public, anon, authenticated;
select _hand_functions_to_app();
