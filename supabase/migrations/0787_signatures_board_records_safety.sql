-- 0787: small corrections in signatures, the Board's pages and records.
--   signatures  an envelope that ran out says how many people signed. It said "No one signed" even when some had (0331).
--   board       an agenda section with more than 26 items goes on AA, AB, AC. It printed the next signs in the character table (0167).
--               The public Board meetings page answers in the shape the iPhone app draws, so the app has the page too.
--   records     "Messages sent to the public" is named for what it holds: messages to staff and families (0364). What a person
--               reads about a legal hold says what the hold does here: it stops a deletion, not a change. The hold itself is
--               untouched (0070), and people are still told to leave the records as they are.
-- Functions, one notice's words and any envelope already closed with the wrong words: no table, no column, no timed job.
-- Checks: core/tests/signatures.test.sql, stacks/governance/tests/agenda_letters.test.sql, records_desk_demo.test.sql.
create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> 1 then raise exception '0787: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

-- ================================================================== Signatures
-- "2 of 3 people signed before the link expired." Only signers count: a person who gets a copy signs nothing.
create or replace function _sig_expired_words(p_envelope uuid) returns text
language sql stable set search_path = public as $$
  select case when count(*) filter (where status = 'Signed') = 0 then 'No one signed before the link expired.'
              else format('%s of %s %s signed before the link expired.', count(*) filter (where status = 'Signed'), count(*), case when count(*) = 1 then 'person' else 'people' end) end
    from sig_recipients where envelope = p_envelope and role = 'Signer'
$$;
revoke all on function _sig_expired_words(uuid) from public, anon, authenticated;

select pg_temp.swap('_sig_sweep()', $a$close_reason = 'No one signed before the link expired.' where$a$, $b$close_reason = _sig_expired_words(e.id) where$b$);

update sig_envelopes e set close_reason = _sig_expired_words(e.id)
 where e.status = 'Expired' and e.close_reason = 'No one signed before the link expired.'
   and exists (select 1 from sig_recipients r where r.envelope = e.id and r.role = 'Signer' and r.status = 'Signed');

-- ================================================================== The Board
-- A to Z, then AA, AB and on, as a spreadsheet's columns go.
create or replace function _agenda_letter(p_n int) returns text
language plpgsql immutable set search_path = public as $$
declare n int := p_n; s text := '';
begin
  while n > 0 loop
    s := chr(65 + (n - 1) % 26) || s;
    n := (n - 1) / 26;
  end loop;
  return s;
end $$;
revoke all on function _agenda_letter(int) from public, anon, authenticated;

select pg_temp.swap('_gov_agenda_text(uuid)', 'chr(64 + (rn::int))', '_agenda_letter(rn::int)');

-- The Board meetings page for the phone: the same answer as public_board, as rows the app draws. Only what a person published,
-- the Board approved, or the district filed as online is in it (0171).
create or replace function _gov_portal_board(p_district text, p_ref text) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare b jsonb := public_board(p_district); m jsonb; ms jsonb;
begin
  if not coalesce((b ->> 'found')::boolean, false) then return null; end if;
  if not coalesce((b ->> 'open')::boolean, false) then
    return jsonb_build_object('title', 'Board meetings', 'intro', 'The district hasn''t chosen where to publish Board agendas and minutes. Ask its Board office.', 'sections', '[]'::jsonb);
  end if;
  if b ->> 'mode' = 'link' then
    return jsonb_build_object('title', 'Board meetings', 'intro', 'The district keeps its agendas, minutes and recordings on its own website.',
      'sections', jsonb_build_array(_gc_sec('On the district''s website', jsonb_build_array(_gc_row(jsonb_build_object('id', 'site', 'title', 'Board page', 'link', b ->> 'url', 'link_label', 'Go to the Board page'))))));
  end if;
  ms := coalesce(b -> 'meetings', '[]');
  if p_ref is not null then
    select x into m from jsonb_array_elements(ms) x where x ->> 'id' = p_ref;
    if m is null then return null; end if;
    return jsonb_build_object('title', _gc_day((m ->> 'date')::date) || ', ' || (m ->> 'kind') || ' meeting',
      'intro', concat_ws(' · ', to_char((m ->> 'time')::time, 'FMHH12:MI AM'), m ->> 'place'),
      'sections', jsonb_build_array(
          _gc_sec('Agenda, version ' || (m -> 'agenda' ->> 'version'), '[]', null, jsonb_build_object('text', m -> 'agenda' ->> 'body')),
          case when m -> 'minutes' ->> 'body' is null then _gc_sec('Minutes', '[]', 'Minutes are posted after the Board approves them.')
               else _gc_sec('Minutes, approved ' || _gc_day((m -> 'minutes' ->> 'approved_at')::date), '[]', null, jsonb_build_object('text', m -> 'minutes' ->> 'body')) end)
        || coalesce((select jsonb_build_array(_gc_sec('Recordings', jsonb_agg(_gc_row(jsonb_build_object('id', 'r' || n, 'title', r ->> 'title', 'detail', r ->> 'kind', 'link', r ->> 'url', 'link_label', 'Open the recording')) order by n)))
                       from jsonb_array_elements(m -> 'recordings') with ordinality z(r, n) having count(*) > 0), '[]'));
  end if;
  return jsonb_build_object('title', 'Board meetings',
    'intro', 'Agendas as the district published them, minutes once the Board has approved them, and recordings once the district has put them online.',
    'sections', case when jsonb_array_length(ms) = 0 then '[]'::jsonb else jsonb_build_array(_gc_sec('Meetings', (select jsonb_agg(_gc_row(jsonb_build_object('id', x ->> 'id',
        'title', _gc_day((x ->> 'date')::date) || ', ' || (x ->> 'kind') || ' meeting', 'detail', concat_ws(' · ', to_char((x ->> 'time')::time, 'FMHH12:MI AM'), x ->> 'place'),
        'status', case when x -> 'minutes' ->> 'body' is not null then 'Minutes posted' end, 'tone', 'ok', 'open', jsonb_build_object('screen', 'Board meetings', 'ref', x ->> 'id'))) order by n) from jsonb_array_elements(ms) with ordinality y(x, n)))) end,
    'empty', case when jsonb_array_length(ms) = 0 then 'No agenda has been published yet.' end);
end $$;
revoke all on function _gov_portal_board(text, text) from public, anon, authenticated;

select pg_temp.swap('public_board_screen(text,text,text,text)', $a$case p_screen when 'Policies'$a$, $b$case p_screen when 'Board meetings' then _gov_portal_board(p_district, ref) when 'Policies'$b$);

-- ================================================================== Records and legal holds
select pg_temp.swap('_record_kinds()', 'Messages sent to the public', 'Messages to staff and families');

select pg_temp.swap('_gov_desk_holds(text)', $a$Records you keep that may not be changed or destroyed (Local Gov''t Code §202.002).$a$,
  $b$Records you keep that may not be destroyed while the hold stands (Local Gov''t Code §202.002). K12 Stack stops a held record here from being deleted. It doesn''t stop a change, so leave each one as it is.$b$);
select pg_temp.swap('_gov_desk_holds(text)', $a$here or in any stack (Local Gov''t Code §202.002). Ending one destroys nothing.$a$,
  $b$here or in any stack (Local Gov''t Code §202.002). A hold stops a deletion, not a change, so tell the people who keep the records to leave them as they are. Ending one destroys nothing.$b$);
select pg_temp.swap('governance_todo(jsonb)', 'Records you keep may not be changed or destroyed', 'Keep these records as they are until the hold ends');
update notification_topics set body = 'Some records you keep may not be thrown away or deleted until the hold ends, and are to be left as they are. Open it to see which, and say you have read it.'
 where topic = 'governance.hold_notice';

select _hand_functions_to_app();
