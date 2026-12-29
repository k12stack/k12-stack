-- 0824 Photos on a tech ticket.
--
-- A cracked screen or an error on a projector is quicker to show than to write. A ticket takes photos the way a work order
-- has since 0235, by the same path: the same private bucket (work-order-photos), one folder per district and per ticket,
-- <org>/<ticket>/<sha256>.<ext>, the picture made smaller on the device first, and nothing on the way that says where or
-- when it was taken.
--
--   * Who may see: whoever may open the ticket (_it_ticket_visible), and nobody else. A work order's photos are open to
--     staff, but a ticket is between the person who sent it and Technology, so its photos are too.
--   * Who may add: the person who sent it, and Technology, until it is resolved.
--   * Six to a ticket, 10 MB at the most (the bucket's own limit); one made on a phone or in the browser is under 1 MB.
--
--   it_ticket_photo_path(p_id, p_sha256, p_ext)            where the device puts a photo; the server names the folder
--   add_it_ticket_photo(p_id, p_path, p_sha256, p_bytes)   records a photo stored there
--   it_ticket_photos(p_id)                                 the photos on a ticket, newest first

create table if not exists it_ticket_photos (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null default current_org() references organizations(id) on delete cascade,
  ticket text not null references it_tickets(id) on delete cascade,
  path text not null,
  sha256 text not null check (sha256 ~ '^[0-9a-f]{64}$'),
  bytes bigint not null check (bytes between 1 and 10485760),
  added_by uuid not null references people(id),
  added_at timestamptz not null default now(),
  unique (org_id, path)
);
select _org_table('it_ticket_photos');
select _legal_hold_guard_on('it_ticket_photos');
create index if not exists it_ticket_photos_ticket on it_ticket_photos (ticket);
revoke select on it_ticket_photos from authenticated;

create or replace function _it_photos_most() returns int language sql immutable set search_path = public as $$ select 6 $$;

-- True when the caller may add a photo to this ticket.
create or replace function _it_photo_may_add(t it_tickets) returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce(t.org_id = current_org() and current_person_id() is not null and coalesce(current_level(), 6) between 1 and 5
     and t.status not in ('Resolved', 'Closed')
     and (coalesce(t.requester_person = current_person_id(), false) or coalesce(t.created_by = current_person_id(), false)
          or coalesce(t.assigned_to = current_person_id(), false) or _it_side(current_person_id())), false)
$$;

-- The ticket a storage path names, if the caller may see it (p_write false) or add to it (p_write true).
create or replace function it_ticket_photo_access(p_name text, p_write boolean) returns boolean
language plpgsql stable security definer set search_path = public as $$
declare parts text[] := string_to_array(coalesce(p_name, ''), '/'); t it_tickets;
begin
  if array_length(parts, 1) is distinct from 3 or parts[1] is distinct from current_org()::text or parts[3] !~ '^[0-9a-f]{64}\.(jpg|heic|png)$' then return false; end if;
  select * into t from it_tickets where id = parts[2] and org_id = current_org();
  if t.id is null or current_person_id() is null then return false; end if;
  return case when p_write then _it_photo_may_add(t) else coalesce(_it_ticket_visible(t, current_person_id()), false) end;
end $$;

drop policy if exists it_ticket_photos_insert on storage.objects;
drop policy if exists it_ticket_photos_read on storage.objects;
create policy it_ticket_photos_insert on storage.objects for insert to authenticated
  with check (bucket_id = 'work-order-photos' and (select public.it_ticket_photo_access(name, true)));
create policy it_ticket_photos_read on storage.objects for select to authenticated
  using (bucket_id = 'work-order-photos' and (select public.it_ticket_photo_access(name, false)));

-- Why this photo can't go on this ticket, or null. One set of words for both steps.
create or replace function _it_photo_problem(t it_tickets, p_id text, p_sha256 text) returns text
language sql stable security definer set search_path = public as $$
  select case
    when t.id is null or not coalesce(_it_ticket_visible(t, current_person_id()), false) then 'No ticket ' || coalesce(p_id, '') || ' that you can see.'
    when not _it_photo_may_add(t) then 'Photos are added by whoever sent the ticket or by Technology, before it is resolved.'
    when lower(coalesce(p_sha256, '')) !~ '^[0-9a-f]{64}$' then 'That is not a photo the ticket can keep.'
    when (select count(*) from it_ticket_photos p where p.ticket = t.id) >= _it_photos_most()
         and not exists (select 1 from it_ticket_photos p where p.ticket = t.id and p.sha256 = lower(p_sha256))
      then t.id || ' already has ' || _it_photos_most() || ' photos.' end
$$;

create or replace function it_ticket_photo_path(p_id text, p_sha256 text, p_ext text default 'jpg') returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare t it_tickets; ext text := lower(coalesce(nullif(trim(p_ext), ''), 'jpg')); why text;
begin
  select * into t from it_tickets where id = p_id and org_id = current_org();
  why := coalesce(_it_photo_problem(t, p_id, p_sha256), case when ext not in ('jpg', 'heic', 'png') then 'That is not a photo the ticket can keep.' end);
  if why is not null then return jsonb_build_object('allowed', false, 'reason', why); end if;
  return jsonb_build_object('allowed', true, 'bucket', 'work-order-photos', 'path', t.org_id::text || '/' || t.id || '/' || lower(p_sha256) || '.' || ext);
end $$;

create or replace function add_it_ticket_photo(p_id text, p_path text, p_sha256 text, p_bytes bigint) returns jsonb
language plpgsql security definer set search_path = public as $$
declare t it_tickets; sha text := lower(coalesce(p_sha256, '')); new_id uuid; why text;
begin
  select * into t from it_tickets where id = p_id and org_id = current_org() for update;
  why := coalesce(_it_photo_problem(t, p_id, p_sha256),
    case when coalesce(p_path, '') !~ ('^' || t.org_id || '/' || t.id || '/' || sha || '\.(jpg|heic|png)$') then 'The photo was not stored where this ticket keeps its photos.'
         when coalesce(p_bytes, 0) not between 1 and 10485760 then 'A photo can be up to 10 MB.' end);
  if why is not null then return refuse('technology.ticket.photo', why, p_id); end if;
  select id into new_id from it_ticket_photos where path = p_path;
  if new_id is not null then return jsonb_build_object('allowed', true, 'id', new_id, 'already', true); end if;
  insert into it_ticket_photos (ticket, path, sha256, bytes, added_by) values (t.id, p_path, sha, p_bytes, current_person_id()) returning id into new_id;
  perform write_audit('technology.ticket.photo', 'Allowed', t.id);
  return jsonb_build_object('allowed', true, 'id', new_id);
end $$;

create or replace function it_ticket_photos(p_id text) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare t it_tickets;
begin
  select * into t from it_tickets where id = p_id and org_id = current_org();
  if t.id is null or current_person_id() is null or not coalesce(_it_ticket_visible(t, current_person_id()), false) then
    return jsonb_build_object('allowed', false, 'reason', 'No ticket ' || coalesce(p_id, '') || ' that you can see.');
  end if;
  return jsonb_build_object('allowed', true, 'may_add', _it_photo_may_add(t), 'most', _it_photos_most(),
    'photos', (select coalesce(jsonb_agg(jsonb_build_object('path', p.path, 'at', p.added_at, 'mine', p.added_by = current_person_id()) order by p.added_at desc), '[]')
                 from it_ticket_photos p where p.ticket = t.id));
end $$;

revoke all on function _it_photos_most(), _it_photo_may_add(it_tickets), _it_photo_problem(it_tickets, text, text), it_ticket_photo_access(text, boolean),
  it_ticket_photo_path(text, text, text), add_it_ticket_photo(text, text, text, bigint), it_ticket_photos(text) from public, anon, authenticated;
grant execute on function it_ticket_photo_access(text, boolean), it_ticket_photo_path(text, text, text), add_it_ticket_photo(text, text, text, bigint),
  it_ticket_photos(text) to authenticated;

select _hand_functions_to_app();
