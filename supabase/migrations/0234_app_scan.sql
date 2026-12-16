-- The iPhone app's scanner (2026-12-16): a technician points the camera at an equipment tag (a QR code, a barcode,
-- or the printed tag number) or at the maker's plate, and the app shows that piece of equipment, where it is, and
-- its recent work orders, with a button to start a new one (create_work_order, which already takes the asset).
--
-- Only Facilities assets in the caller's own district are found, by their tag (the asset's key) or by the serial
-- number on the plate. Anyone on staff may look one up: work orders are already readable by all staff
-- (work_order_card, 0227), and nothing here is private. A lookup reads only, so it writes no audit line.
create or replace function asset_by_code(p_code text) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); code text := nullif(btrim(coalesce(p_code, '')), ''); a records; d asset_details;
begin
  if me is null or coalesce(current_level(), 6) not between 1 and 5 then
    return jsonb_build_object('allowed', false, 'reason', 'Sign in with your own staff account to look up equipment.');
  end if;
  if code is null or length(code) > 120 then
    return jsonb_build_object('allowed', true, 'found', false);
  end if;
  select r.* into a
    from records r left join asset_details x on x.asset = r.id
   where r.kind = 'asset' and r.org_id = current_org()
     and (lower(r.key) = lower(code) or lower(btrim(x.serial)) = lower(code))
   order by (lower(r.key) = lower(code)) desc, r.key
   limit 1;
  if not found then
    return jsonb_build_object('allowed', true, 'found', false, 'code', code);
  end if;
  select * into d from asset_details where asset = a.id;
  return jsonb_build_object('allowed', true, 'found', true,
    'asset', jsonb_build_object('key', a.key, 'name', a.name, 'category', d.category, 'make', d.make, 'model', d.model,
                                'serial', d.serial, 'last_pm', d.last_pm, 'next_pm', d.next_pm),
    'campus', (select jsonb_build_object('key', l.key, 'name', l.name,
                        'lat', (l.data ->> 'lat')::numeric, 'lng', (l.data ->> 'lng')::numeric,
                        'address', nullif(btrim(coalesce(l.data ->> 'address', '')), ''))
                 from records l where l.id = d.location),
    'open', (select count(*) from work_orders w where w.asset = a.id and w.status <> 'Completed'),
    'history', (select coalesce(jsonb_agg(jsonb_build_object('id', h.id, 'title', h.title, 'status', h.status,
                                                             'opened', h.created_at, 'completed', h.completed_at)
                                          order by h.created_at desc), '[]')
                  from (select * from work_orders w where w.asset = a.id order by w.created_at desc limit 10) h));
end $$;
grant execute on function asset_by_code(text) to authenticated;
revoke execute on function asset_by_code(text) from public, anon;

select _hand_functions_to_app();
