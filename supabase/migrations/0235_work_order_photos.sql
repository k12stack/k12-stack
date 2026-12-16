-- 0235 Photos on a work order (docs/work-orders/2026-12-16-app-offline-watch-photos.md).
--
-- A requester or technician adds a photo of the problem: a leak, a broken closer, an equipment plate. The iPhone
-- app lets a person share a photo from Photos straight into a new work order, or add one to a work order they
-- are working. Photos are records of the work order (Tex. Loc. Gov't Code §201.003 treats any medium alike), so
-- they follow its retention and legal holds.
--
--   * A private bucket, work-order-photos, one folder per district and per work order: <org>/<work order>/<sha256>.<ext>.
--   * Who may add: whoever opened the work order, its assignee, or a Facilities manager, while it is not completed.
--   * Who may see: district staff, the same people who may open the work order card (work_order_card, 0227).
--   * Nothing is removed from the phone: a photo can't be deleted while it is part of the record.
--
--   work_order_photo_path(p_id, p_sha256, p_ext)   where the phone puts a photo; the server names the folder
--   add_work_order_photo(p_id, p_path, p_sha256, p_bytes)   records a photo the phone stored there
--   work_order_photos(p_id)                        the photos on a work order, newest first

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('work-order-photos', 'work-order-photos', false, 10485760, array['image/jpeg', 'image/heic', 'image/png'])
on conflict (id) do nothing;

create table if not exists work_order_photos (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null default current_org() references organizations(id) on delete cascade,
  work_order text not null references work_orders(id),
  path text not null,
  sha256 text not null check (sha256 ~ '^[0-9a-f]{64}$'),
  bytes bigint not null check (bytes between 1 and 10485760),
  added_by uuid not null references people(id),
  added_at timestamptz not null default now(),
  unique (org_id, path)
);
select _org_table('work_order_photos');
select _legal_hold_guard_on('work_order_photos');
create index if not exists work_order_photos_work_order on work_order_photos (work_order);
revoke select on work_order_photos from authenticated;

-- The most photos on one work order, so a stuck share can't fill the bucket.
create or replace function _wo_photos_most() returns int language sql immutable set search_path = public as $$ select 12 $$;

-- True when the caller may add a photo to this work order.
create or replace function _wo_photo_may_add(w work_orders) returns boolean
language sql stable security definer set search_path = public as $$
  -- Never NULL: an unassigned work order must refuse, not slip through `if not ...`.
  select coalesce(current_person_id() is not null and coalesce(current_level(), 6) between 1 and 5
     and w.status is distinct from 'Completed'
     and (w.created_by is not distinct from current_person_id() and w.created_by is not null
          or w.assigned_to is not distinct from current_person_id() and w.assigned_to is not null
          or coalesce(_facilities_manager(current_person_id()), false)), false)
$$;

-- The work order a storage path names, if the caller may read it (p_write false) or add to it (p_write true).
create or replace function work_order_photo_access(p_name text, p_write boolean) returns boolean
language plpgsql stable security definer set search_path = public as $$
declare parts text[] := string_to_array(coalesce(p_name, ''), '/'); w work_orders;
begin
  if array_length(parts, 1) <> 3 or parts[1] <> current_org()::text or parts[3] !~ '^[0-9a-f]{64}\.(jpg|heic|png)$' then return false; end if;
  select * into w from work_orders where id = parts[2];
  if w.id is null or current_person_id() is null then return false; end if;
  if p_write then return _wo_photo_may_add(w); end if;
  return coalesce(current_level(), 6) between 1 and 5;
end $$;
grant execute on function work_order_photo_access(text, boolean) to authenticated;
revoke execute on function work_order_photo_access(text, boolean) from public, anon;

drop policy if exists work_order_photos_insert on storage.objects;
drop policy if exists work_order_photos_read on storage.objects;
create policy work_order_photos_insert on storage.objects for insert to authenticated
  with check (bucket_id = 'work-order-photos' and (select public.work_order_photo_access(name, true)));
create policy work_order_photos_read on storage.objects for select to authenticated
  using (bucket_id = 'work-order-photos' and (select public.work_order_photo_access(name, false)));

-- Where the phone puts a photo. The server names the folder; the phone never chooses the district.
create or replace function work_order_photo_path(p_id text, p_sha256 text, p_ext text default 'jpg') returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare w work_orders; ext text := lower(coalesce(nullif(trim(p_ext), ''), 'jpg'));
begin
  select * into w from work_orders where id = p_id;
  if w.id is null then return jsonb_build_object('allowed', false, 'reason', 'No work order ' || coalesce(p_id, '') || '.'); end if;
  if not _wo_photo_may_add(w) then
    return jsonb_build_object('allowed', false, 'reason',
      'Photos are added by whoever opened the work order, its technician or a Facilities manager, before it is completed.');
  end if;
  if lower(coalesce(p_sha256, '')) !~ '^[0-9a-f]{64}$' or ext not in ('jpg', 'heic', 'png') then
    return jsonb_build_object('allowed', false, 'reason', 'That is not a photo the work order can keep.');
  end if;
  if (select count(*) from work_order_photos where work_order = w.id) >= _wo_photos_most() then
    return jsonb_build_object('allowed', false, 'reason', w.id || ' already has ' || _wo_photos_most() || ' photos.');
  end if;
  return jsonb_build_object('allowed', true, 'bucket', 'work-order-photos',
                            'path', current_org()::text || '/' || w.id || '/' || lower(p_sha256) || '.' || ext);
end $$;

create or replace function add_work_order_photo(p_id text, p_path text, p_sha256 text, p_bytes bigint) returns jsonb
language plpgsql security definer set search_path = public as $$
declare w work_orders; sha text := lower(coalesce(p_sha256, '')); new_id uuid;
begin
  select * into w from work_orders where id = p_id for update;
  if w.id is null then return refuse('facilities.work_order.photo', 'No work order ' || coalesce(p_id, '') || '.', p_id); end if;
  if not _wo_photo_may_add(w) then
    return refuse('facilities.work_order.photo',
      'Photos are added by whoever opened the work order, its technician or a Facilities manager, before it is completed.', p_id);
  end if;
  if sha !~ '^[0-9a-f]{64}$'
     or coalesce(p_path, '') not in (current_org()::text || '/' || w.id || '/' || sha || '.jpg',
                                     current_org()::text || '/' || w.id || '/' || sha || '.heic',
                                     current_org()::text || '/' || w.id || '/' || sha || '.png') then
    return refuse('facilities.work_order.photo', 'The photo was not stored where this work order keeps its photos.', p_id);
  end if;
  if coalesce(p_bytes, 0) not between 1 and 10485760 then
    return refuse('facilities.work_order.photo', 'A photo can be up to 10 MB.', p_id);
  end if;
  if exists (select 1 from work_order_photos where path = p_path) then
    return jsonb_build_object('allowed', true, 'id', (select id from work_order_photos where path = p_path), 'already', true);
  end if;
  if (select count(*) from work_order_photos where work_order = w.id) >= _wo_photos_most() then
    return refuse('facilities.work_order.photo', w.id || ' already has ' || _wo_photos_most() || ' photos.', p_id);
  end if;
  insert into work_order_photos (work_order, path, sha256, bytes, added_by)
  values (w.id, p_path, sha, p_bytes, current_person_id()) returning id into new_id;
  perform write_audit('facilities.work_order.photo', 'Allowed', w.id);
  return jsonb_build_object('allowed', true, 'id', new_id);
end $$;

create or replace function work_order_photos(p_id text) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare w work_orders;
begin
  if current_person_id() is null or coalesce(current_level(), 6) = 6 then
    return jsonb_build_object('allowed', false, 'reason', 'Sign in with your own staff account to see work orders.');
  end if;
  select * into w from work_orders where id = p_id;
  if w.id is null then return jsonb_build_object('allowed', false, 'reason', 'No work order ' || coalesce(p_id, '') || '.'); end if;
  return jsonb_build_object('allowed', true, 'may_add', _wo_photo_may_add(w), 'most', _wo_photos_most(),
    'photos', (select coalesce(jsonb_agg(jsonb_build_object('path', p.path, 'at', p.added_at,
                                                           'mine', p.added_by = current_person_id()) order by p.added_at desc), '[]')
                 from work_order_photos p where p.work_order = w.id));
end $$;

grant execute on function work_order_photo_path(text, text, text), add_work_order_photo(text, text, text, bigint),
  work_order_photos(text) to authenticated;
revoke execute on function work_order_photo_path(text, text, text), add_work_order_photo(text, text, text, bigint),
  work_order_photos(text) from public, anon;
revoke all on function _wo_photo_may_add(work_orders), _wo_photos_most() from public, anon, authenticated;

select _hand_functions_to_app();
