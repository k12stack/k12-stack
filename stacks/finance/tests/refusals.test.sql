-- UX-10 Plain-language refusals (0120): every refusal reason in the finance and procurement modules says what happened
-- and what to do next -- at least two sentences -- and none is a bare code.
-- Run: core/tests/run.sh stacks/finance/tests/refusals.test.sql
--
-- The reasons are read from the functions as they stand in the database, so a new refusal written as one terse
-- sentence fails here the day it is added.

create temp table _fns as
  select p.proname::text as fn, p.prosrc as src
    from pg_proc p join pg_namespace n on n.oid = p.pronamespace
   where n.nspname = 'public' and p.prosrc ~ $$(authorize|refuse)\('(finance|procurement)\.$$;
-- Helpers whose text is handed back as a refusal reason.
insert into _fns select p.proname, p.prosrc from pg_proc p join pg_namespace n on n.oid = p.pronamespace
 where n.nspname = 'public' and p.proname in ('journal_unbalanced', 'reconciliation_state', 'period_closed_reason', '_receive_stop', '_doc_missing', 'receipt_form', '_read_lines');

-- Every literal or format() reason, with its placeholders.
create temp table _reasons as
  select fn, m[1] as tmpl from _fns,
         regexp_matches(src, $$(?:refuse\('(?:finance|procurement)[\w.]*',\s*|'(?:reason|error)',\s*)(?:format\()?'((?:[^']|'')*)'$$, 'g') m;
-- These return their reasons bare.
insert into _reasons select 'journal_unbalanced', m[1] from _fns,
  regexp_matches(src, $$(?:return|then)\s+(?:format\()?'([A-Z](?:[^']|'')*)'$$, 'g') m where fn in ('journal_unbalanced', '_receive_stop', '_doc_missing', '_my_draft', '_bill_split', '_stack_of', '_ap_clerk');

create function pg_temp.sentences(t text) returns int language sql immutable as $$
  select (select count(*) from regexp_matches(replace(t, '%s', 'X'), '[.!?](\s|$)', 'g'))::int
       + case when t ~ '%s\s*$' then 1 else 0 end
$$;

select t_ok((select count(*) from _fns) >= 50, format('The check reads the finance and procurement functions (%s of them)', (select count(*) from _fns)));
select t_ok((select count(*) from _reasons) >= 120, format('and finds their refusal reasons (%s)', (select count(*) from _reasons)));

do $$ declare r record; bad int := 0; begin
  for r in select * from _reasons where pg_temp.sentences(tmpl) < 2 loop
    raise notice 'one sentence: % -- %', r.fn, r.tmpl; bad := bad + 1;
  end loop;
  if bad = 0 then raise notice 'ok - Every refusal reason says what happened and what to do next, in at least two sentences';
  else raise exception 'not ok - % refusal reasons are a single sentence', bad; end if;
end $$;

select t_ok(not exists (select 1 from _reasons where tmpl !~ '\s' or tmpl ~ '^[a-z_.]+$'), 'No reason is a bare code');

-- A reason glued together from a key and a status ("PO-12 is Closed.") is not allowed: it reads as a code.
select t_ok(not exists (
  select 1 from _fns, regexp_matches(src, $$(?:refuse\('(?:finance|procurement)[\w.]*',\s*|'reason',\s*)(p_\w+|\w\.\w+)\s*\|\|$$, 'g') m),
  'No reason is built by gluing a status onto a key');

-- Reasons that are not written in place come only from helpers whose wording this test also checks, or are the
-- person's own reason carried into an event.
select t_ok(not exists (
  select 1 from _fns, regexp_matches(src, $$(?:refuse\('(?:finance|procurement)[\w.]*',\s*|'reason',\s*)([^,)]+)$$, 'g') m
   where trim(m[1]) !~ $$^(format\(|'|case\M|first \|\| case)$$
     and trim(m[1]) not in ('shut', 'bad', 'c.note', 'chk ->> ''reason''', 'st ->> ''error''', 'bad ->> ''rule''', 'p_reason', 'trim(p_reason', 'stop', 'form ->> ''duplicate''',
       'r ->> ''reason''',   -- 0605: one of a stack, said as it was said alone
       'why',   -- 0621: what an inbox bill needs a look for (_inbox_look), then "Open it by itself."
       'array_to_string(stopped',   -- 0620: each vendor's request, said as it was said alone
       'r ->> ''error''',   -- 0379: _read_lines, whose wording is read above
       '_board_waiting_words(q')),   -- 0355: where the Board's decision stands, always two sentences
  'Every reason not written in place comes from a helper this test checks');

-- The helpers, run.
select t_ok(pg_temp.sentences(journal_unbalanced('JE-does-not-exist')) >= 2, 'An entry with no lines says what to add');
select t_ok(pg_temp.sentences(reconciliation_state('STMT-none') ->> 'error') >= 2, 'A statement that does not exist says where to look');
