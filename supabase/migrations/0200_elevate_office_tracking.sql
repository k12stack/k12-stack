-- 0200 Elevate Stack: what the Educator Effectiveness office sees when it tracks (decision P7, owner's choice
-- 2026-12-10). An evaluation is confidential (Educ. Code 21.355(a)), so the district default is "track_only": the
-- office sees each appraisal's stage and dates, never its visits, evidence, feedback, goals, ratings or the employee's
-- words. A district that wants the office to open appraisals sets elevate_office_reads to "open".
--
-- elevate_evaluation keeps its answer for everyone else. For an office member who may not open the appraisal, it now
-- answers with a tracking view instead of a refusal. Nothing else changes: every other read still asks _elv_role, which
-- gives the office no role while the setting is "track_only".

alter function elevate_evaluation(uuid) rename to _elv_evaluation_full;
revoke all on function _elv_evaluation_full(uuid) from public, anon, authenticated;

create or replace function _elv_tracking(p_id uuid) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('allowed', true, 'role', 'tracker', 'id', e.id,
    'says', 'You track this appraisal: its stage and its dates. What it says (visits, evidence, feedback, goals, ratings, the employee''s answers) is confidential (Educ. Code 21.355(a)) and stays with the employee, the appraiser and the campus leader. The district setting elevate_office_reads decides this.',
    'employee', ep.full_name, 'employee_id', e.employee, 'appraiser', ap.full_name, 'campus', u.name, 'cycle', c.name,
    'framework', jsonb_build_object('short', f.short, 'version', f.version, 'name', f.name), 'rulebook', _elv_rulebook(e.framework),
    'status', e.status, 'scope', e.scope, 'assigned_at', e.created_at, 'summative_shared_at', e.summative_shared_at, 'acknowledged_at', e.acknowledged_at, 'closed_at', e.closed_at,
    'deadlines', _elv_deadlines(e.id),
    'orientation', jsonb_build_object('needed', _elv_needs_orientation(e.id), 'held_on', _elv_orientation(e.id)),
    'second_appraisals', (select coalesce(jsonb_agg(jsonb_build_object('id', s.id, 'scope', s.scope, 'requested_at', s.requested_at, 'late', s.late, 'status', s.status, 'second_appraiser', sp.full_name) order by s.requested_at), '[]')
        from elv_second_appraisals s left join people sp on sp.id = s.second_appraiser where s.evaluation = e.id),
    'releases', (select coalesce(jsonb_agg(jsonb_build_object('basis', r.basis, 'to_name', r.to_name, 'requested_on', r.requested_on, 'released_at', r.released_at) order by r.released_at), '[]')
        from elv_releases r where r.evaluation = e.id),
    'can_release', _elv_can('elevate.records.release') and e.summative_shared_at is not null)
    from elv_evaluations e join people ep on ep.id = e.employee join people ap on ap.id = e.appraiser join elv_cycles c on c.id = e.cycle
    join elv_frameworks f on f.id = e.framework left join org_units u on u.id = e.campus
   where e.id = p_id
$$;
revoke all on function _elv_tracking(uuid) from public, anon, authenticated;

create or replace function elevate_evaluation(p_id uuid) returns jsonb language plpgsql stable security definer set search_path = public as $$
begin
  if _elv_role(p_id) is null and coalesce(_setting('elevate_office_reads') #>> '{}', 'track_only') = 'track_only' and _elv_can('elevate.office.view')
     and exists (select 1 from role_assignments ra where ra.person_id = current_person_id() and ra.department_id = 'educator_effectiveness' and assignment_active(ra))
     and exists (select 1 from elv_evaluations where id = p_id) then
    return _elv_tracking(p_id);
  end if;
  return _elv_evaluation_full(p_id);
end $$;
grant execute on function elevate_evaluation(uuid) to authenticated;

select _hand_functions_to_app();
