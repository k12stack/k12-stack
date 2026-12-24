-- 0611: Today is the district's day.
-- The database kept its clock on UTC, so from 6 PM to midnight in Texas (7 PM in summer) "today" was already tomorrow: a payment
-- released at 7 PM carried tomorrow's date, on the last evening of a month or a year it fell in the next one, and an absence
-- or an expense entered that evening was refused or misdated. About 360 functions and 25 column defaults read the clock this way.
-- The clock itself moves to Central time, once, for the website, the phone, the server functions and the nightly jobs. A time on
-- file is the same moment as before; only the day it is read as changes. A connection already open keeps the old clock until
-- it is renewed, which the service does within half an hour.
-- Where a function already asks for the district's own time zone (a setting, for a district on Mountain time), it still does.
do $$ begin
  execute format('alter database %I set timezone to %L', current_database(), 'America/Chicago');
end $$;
set timezone to 'America/Chicago';

-- A load that is undone compares each row with a mark made when it was loaded, and a time is part of the mark. Both keep UTC, so
-- a load made before today can still be undone.
alter function _load_change() set timezone = 'UTC';
do $$ declare f regprocedure; begin
  for f in select p.oid::regprocedure from pg_proc p where p.pronamespace = 'public'::regnamespace and p.proname = 'undo_load' loop
    execute format('alter function %s set timezone = %L', f, 'UTC'); end loop;
end $$;

select _hand_functions_to_app();
