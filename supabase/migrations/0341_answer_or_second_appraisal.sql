-- 0341: the title of one step in an appraisal starts with what the person can do. It read "Window to answer, or ask for
-- a second appraisal of, the formal observation of 2026-12-04", and the first person to answer our question on GitHub
-- (discussion 277) had to read it twice. It is now "Answer or ask for a second appraisal: formal observation, Dec 4".
-- The website and the iPhone app both show this text as the server sends it. Wording only: the dates, the rule and who
-- may do what stay as they are (0191).
create or replace function pg_temp._word_patch(p_fn regprocedure, p_from text, p_to text) returns void language plpgsql as $$
declare d text := pg_get_functiondef(p_fn);
begin
  if position(p_from in d) = 0 then raise exception 'The text to change was not found in %', p_fn; end if;
  execute replace(d, p_from, p_to);
end $$;

select pg_temp._word_patch('_elv_deadlines(uuid)',
  $x$format('Window to answer, or ask for a second appraisal of, the %s of %s', lower(o.kind), o.started_at::date)$x$,
  $x$format('Answer or ask for a second appraisal: %s, %s', lower(o.kind), to_char(o.started_at::date, 'FMMon FMDD'))$x$);
select pg_temp._word_patch('_elv_deadlines(uuid)',
  $x$'Window to answer, or ask for a second appraisal of, the summative'$x$,
  $x$'Answer or ask for a second appraisal: summative appraisal'$x$);

select _hand_functions_to_app();
