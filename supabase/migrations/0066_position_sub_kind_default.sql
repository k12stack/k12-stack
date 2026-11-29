-- 0066: a new position gets a sub type from its title, the same way 0062 filled in the positions that already existed.
-- Without this, positions added later (by HR, by bulk import or by the demo seed) had no sub type, so absences in them
-- never posted a sub job. HR can still set or clear the sub type by hand; a value someone set is never replaced.
create or replace function _position_sub_kind(p_title text) returns text language sql immutable set search_path to 'public' as $$
  select case
    when p_title ~* 'special education' then 'Special education teacher'
    when p_title ~* 'teacher' then 'Teacher'
    when p_title ~* 'aide|paraprofessional' then 'Instructional aide'
    when p_title ~* 'custodian' then 'Custodian'
    when p_title ~* 'cafeteria|nutrition|cook' then 'Cafeteria'
    when p_title ~* 'secretary|clerk|assistant|registrar|receptionist' then 'Office'
    when p_title ~* 'nurse' then 'Nurse'
    when p_title ~* 'bus|driver' then 'Bus driver'
  end
$$;

create or replace function _positions_sub_kind() returns trigger language plpgsql set search_path to 'public' as $$
begin
  if tg_op = 'INSERT' and new.sub_kind is null then new.sub_kind := _position_sub_kind(new.title); end if;
  return new;
end $$;
drop trigger if exists positions_sub_kind on positions;
create trigger positions_sub_kind before insert on positions for each row execute function _positions_sub_kind();

update positions set sub_kind = _position_sub_kind(title) where sub_kind is null and _position_sub_kind(title) is not null;

select _hand_functions_to_app();
