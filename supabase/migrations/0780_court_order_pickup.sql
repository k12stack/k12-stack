-- 0780: a court order reaches the lists that say who may pick a child up.
-- The reunification roster (0268) and a bus rider's record (0246) listed every adult whose pickup box is ticked and never looked
-- at court orders, so a parent an order bars could be read out as allowed. The parent's bus card (0243) already looked. Now the
-- two lists look too:
--   not allowed  a reviewed order in force denies this adult pickup, possession or contact
--   ask first    an order names this adult and is not yet reviewed, is unclear, sets limits, or starts on a later day
-- Neither is on the list of adults a child may go with. An order still changes nothing by itself: the box stays as the campus set
-- it, and the parent's other rights are untouched (0073). For counsel: whether an order nobody has reviewed should hold a pickup.
-- Functions and one small index: no table, no column, no row, no timed job. Checks: core/tests/court_order_pickup.test.sql.
create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> 1 then raise exception '0780: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

-- What court orders say about one adult picking one student up on a day: 'not allowed', 'ask first', or nothing.
create or replace function _pickup_hold(p_student uuid, p_guardian uuid, p_day date) returns text
language sql stable security definer set search_path = public as $$
  select case when bool_or(x.firm) then 'not allowed' when count(*) > 0 then 'ask first' end from (
    select o.review_status not in ('uploaded', 'under_review', 'ambiguous') and e.effect = 'deny' and coalesce(o.effective_date, p_day) <= p_day as firm
      from court_orders o join court_order_effects e on e.court_order = o.id
     where o.student = p_student and e.guardian = p_guardian and o.review_status <> 'superseded'
       and (o.expiration_date is null or o.expiration_date >= p_day)
       and ((e.permission in ('physical_possession', 'authorized_pickup')
             and (e.effect in ('deny', 'limit', 'unclear') or o.review_status in ('uploaded', 'under_review', 'ambiguous')))
            or (e.permission = 'contact_restrictions' and e.effect <> 'no_change'))) x
$$;

-- The adults of one student in the three lists a person at a release table or a bus office reads.
create or replace function _pickup_lists(p_student uuid, p_day date) returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'pickup_adults', coalesce(jsonb_agg(q.name order by q.name) filter (where q.hold is null), '[]'),
    'pickup_ask_first', coalesce(jsonb_agg(q.name order by q.name) filter (where q.hold = 'ask first'), '[]'),
    'pickup_not_allowed', coalesce(jsonb_agg(q.name order by q.name) filter (where q.hold = 'not allowed'), '[]'))
  from (select g.full_name as name, sg.pickup, _pickup_hold(p_student, sg.guardian, p_day) as hold
          from student_guardians sg join guardians g on g.id = sg.guardian where sg.student = p_student and sg.active) q
  -- an adult barred by an order is named even with the box unticked: that is the person to look out for
  where q.pickup or q.hold = 'not allowed'
$$;
revoke all on function _pickup_hold(uuid, uuid, date), _pickup_lists(uuid, date) from public, anon, authenticated;

create or replace function _share_safety_reunification(p_args jsonb) returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('student', s.id, 'name', s.first_name || ' ' || s.last_name, 'grade', s.grade, 'campus', s.campus)
                            || _pickup_lists(s.id, current_date) order by s.last_name, s.first_name), '[]')
    from students s where s.status = 'enrolled' and s.campus = (p_args ->> 'campus')::uuid
$$;

do $do$ begin
  perform pg_temp.swap('_share_transport_riders(jsonb)', $x$           'pickup_adults', (select coalesce(jsonb_agg(g.full_name), '[]') from student_guardians sg join guardians g on g.id = sg.guardian
                              where sg.student = s.id and sg.active and sg.pickup),
$x$, '');
  perform pg_temp.swap('_share_transport_riders(jsonb)', $x$where sg.student = s.id and sg.active and sg.is_primary limit 1))), '[]')$x$,
    $x$where sg.student = s.id and sg.active and sg.is_primary limit 1)) || _pickup_lists(s.id, current_date)), '[]')$x$);
  perform pg_temp.swap('tr_rider_reveal(uuid,text)', $x$'pickup_adults', coalesce(one -> 'pickup_adults', '[]'),$x$,
    $x$'pickup_adults', coalesce(one -> 'pickup_adults', '[]'), 'pickup_ask_first', coalesce(one -> 'pickup_ask_first', '[]'),
    'pickup_not_allowed', coalesce(one -> 'pickup_not_allowed', '[]'),$x$);
  -- and no reason typed at the table releases a child to an adult an order bars
  perform pg_temp.swap('ss_release_student(uuid,uuid,text,boolean,text)', $x$  if not exists (select 1 from jsonb_array_elements_text(row_ -> 'pickup_adults') g$x$,
    $x$  if exists (select 1 from jsonb_array_elements_text(row_ -> 'pickup_not_allowed') g where lower(g) = lower(trim(p_released_to))) then
    return refuse('safety.reunification.release', 'A court order on file says this adult may not pick the student up. Keep the student with staff and call the campus administrator.'); end if;
  if exists (select 1 from jsonb_array_elements_text(row_ -> 'pickup_ask_first') g where lower(g) = lower(trim(p_released_to)))
     and length(trim(coalesce(p_reason, ''))) < 10 then
    return refuse('safety.reunification.release', 'Ask the campus administrator before releasing the student to this adult, then say who cleared it.'); end if;
  if not exists (select 1 from jsonb_array_elements_text(row_ -> 'pickup_adults') g$x$);
end $do$;
create index if not exists court_order_effects_guardian on court_order_effects (guardian); -- a campus roster asks once for each adult
select _hand_functions_to_app();
