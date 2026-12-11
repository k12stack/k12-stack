-- 0204 Elevate: students are never named in an evaluation (owner decision, 2026-12-10: "students' names shouldn't be
-- used in any evaluations"). Elevate already stores no student; this makes the rule say itself where people write, and
-- has the feedback check flag text that looks like it names one.
--
--   * _elv_student_name_hint() looks for a capitalized word that follows "student", "child", "boy" and the like, or
--     that comes before "said", "asked", "answered" and similar verbs, and is not a pronoun or a staff member's name.
--     It is a plain test, not a model: it can miss a name and can flag a word that is not one. It advises; it blocks
--     nothing, like the rest of the feedback check (0187).
--   * The feedback check reads the visit's feedback, its evidence and its voice-note transcripts with it.

create or replace function _elv_student_name_hint(p_text text) returns text language plpgsql stable security definer set search_path = public as $$
declare m text[];
  stop constant text[] := array['She', 'He', 'They', 'It', 'We', 'You', 'The', 'This', 'That', 'These', 'Those', 'Then', 'When', 'Teacher', 'Students',
    'Student', 'Everyone', 'Nobody', 'Someone', 'Somebody', 'One', 'Each', 'Several', 'Many', 'Most', 'Some', 'Both', 'Another', 'Others', 'Group',
    'Groups', 'Class', 'Partner', 'Partners', 'All', 'Few', 'Half', 'Table', 'Pair', 'Pairs', 'Observer', 'Appraiser', 'Coach', 'Principal', 'Nobody',
    'Who', 'Which', 'Later', 'Next', 'First', 'Finally', 'After', 'Before', 'During', 'Again', 'Also', 'And', 'But', 'Still', 'Only'];
begin
  if coalesce(p_text, '') = '' then return null; end if;
  for m in select regexp_matches(p_text, '\m(?:[Ss]tudents?|[Cc]hild|[Kk]id|[Bb]oy|[Gg]irl|[Ll]earner|[Ss]cholar)[,:]?\s+([A-Z][a-z]+)', 'g') loop
    if not m[1] = any(stop) and not exists (select 1 from people p where p.full_name ~* ('\m' || m[1] || '\M')) then return m[1]; end if;
  end loop;
  for m in select regexp_matches(p_text, '\m([A-Z][a-z]{2,})\s+(?:said|asked|answered|raised|shared|explained|wrote|read|struggled|solved|called|told|replied|volunteered|argued|guessed)\M', 'g') loop
    if not m[1] = any(stop) and not exists (select 1 from people p where p.full_name ~* ('\m' || m[1] || '\M')) then return m[1]; end if;
  end loop;
  return null;
end $$;
revoke all on function _elv_student_name_hint(text) from public, anon, authenticated;

create or replace function _elv_feedback_notes(p_observation uuid) returns jsonb language sql stable security definer set search_path = public as $$
  select to_jsonb(array_remove(array[
    case when length(coalesce(trim(f.observed), '')) < 20 then 'Say what was observed: what the teacher and the students said and did.' end,
    case when not exists (select 1 from elv_evidence v where v.observation = p_observation and not v.superseded) then 'No evidence is recorded for this visit, so the feedback points at nothing.' end,
    case when exists (select 1 from elv_evidence v where v.observation = p_observation and not v.superseded and not exists (select 1 from elv_evidence_tags t where t.evidence = v.id)) then 'Some evidence is not filed under any dimension.' end,
    case when concat_ws(' ', f.observed, f.shows, f.working, f.improve) ~* '\m(good job|great job|great lesson|nice work|well done|keep up the good work|keep it up|awesome)\M' then 'Some wording is general praise. Name what was done and what it did for students.' end,
    case when length(coalesce(trim(f.improve), '')) >= 10 and length(coalesce(trim(f.support), '')) < 10 then 'Something to improve is named with no action or support beside it.' end,
    case when length(coalesce(trim(f.improve), '')) >= 10 and f.review_on is null and length(coalesce(trim(f.review_plan), '')) < 5 then 'There is no plan for when progress will be looked at.' end,
    case when length(coalesce(trim(f.working), '')) < 10 then 'Nothing is named as working well.' end,
    case when length(coalesce(trim(f.matters), '')) < 10 then 'Why it matters for students is not said.' end,
    (select format('This may name a student ("%s"). Students are never named in an evaluation: write "a student".', h) from (select _elv_student_name_hint(concat_ws(E'\n',
        f.observed, f.shows, f.working, f.improve, f.matters, f.support, f.review_plan,
        (select string_agg(v.body, E'\n') from elv_evidence v where v.observation = p_observation and not v.superseded),
        (select string_agg(x.transcript, E'\n') from elv_visit_files x where x.observation = p_observation and x.transcript is not null))) h) z where h is not null)], null))
    from (select 1) one left join elv_feedback f on f.observation = p_observation
$$;
revoke all on function _elv_feedback_notes(uuid) from public, anon, authenticated;

select _hand_functions_to_app();
