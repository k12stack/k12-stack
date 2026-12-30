-- 0875: one applicant on the phone, for the hiring manager, the interview panel and Human Resources (rivals audit, December 2026: most of hiring
--       was missing on the phone). It reads what the website's applicant window reads, and its steps are the website's own functions: rate, move on,
--       schedule an interview and mark it, score it, ask for a reference or write down a phone check, and add a note.
-- Who sees what is hiring_access, as on the website: a panel member sees the application, the interview and their own scores, and no references;
-- the affidavit is Human Resources' alone and is only named here. Offers, hires, letters and postings stay on the website.
-- A candidate's file is named only to someone who may see that application; the store checks again (can_read_candidate_file, 0047).
-- Space: no table and no timed job. Checks: stacks/people/tests/applicants_on_the_phone.test.sql.
create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> 1 then raise exception '0875: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;
-- My hiring says which application each interview is for, so the phone can open it
select pg_temp.swap('hr_app_my_hiring()', $x$'id', i.id, 'starts_at'$x$, $x$'id', i.id, 'application', i.application, 'starts_at'$x$);

create function hr_app_application_file(p_id uuid, p_path text) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare f jsonb;
begin
  if current_person_id() is null or hiring_access(p_id) is null then return jsonb_build_object('allowed', false, 'reason', 'You don''t have this application.'); end if;
  select x into f from applications a, jsonb_array_elements(coalesce(a.files, '[]')) x where a.id = p_id and x ->> 'path' = p_path limit 1;
  if f is null or p_path like 'demo/%' then return jsonb_build_object('allowed', false, 'reason', 'That file isn''t with this application.'); end if;
  return jsonb_build_object('allowed', true, 'bucket', 'candidate-files', 'path', p_path, 'title', coalesce(nullif(f ->> 'kind', ''), 'Paper'));
end $$;

create function hr_app_application(p_screen text, p_ref text default null, p_q text default null) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); id_ uuid; ap applications; j job_postings; acc text; s jsonb; open_ boolean; staff jsonb; acts jsonb := '[]'; secs jsonb := '[]'; tz text := _tz(); place text; reach boolean;
begin
  if coalesce(p_ref, '') ~ '^[0-9a-f-]{36}$' then id_ := p_ref::uuid; end if;
  acc := case when me is not null and id_ is not null then coalesce(hiring_access(id_), case when reads_all() then 'reads' end) end;
  if acc is null then return jsonb_build_object('allowed', false, 'reason', 'That application isn''t yours to see. Human Resources sends applicants to the hiring manager.'); end if;
  select * into ap from applications where id = id_; select * into j from job_postings where id = ap.posting;
  s := coalesce(ap.snapshot, '{}'); open_ := ap.status not in ('Hired', 'Not selected', 'Withdrawn'); reach := acc in ('hr', 'manager');
  select _hire_strip(name) into place from records where id = j.campus;

  if open_ and reach then
    select jsonb_agg(jsonb_build_object('value', p.id, 'label', _hire_strip(p.full_name) || coalesce(', ' || nullif(p.title, ''), '')) order by p.full_name) into staff
      from people p where p.active and p.level between 1 and 5 and p.id is distinct from ap.person;
    acts := jsonb_build_array(
      _gc_a('interview', 'Schedule an interview', 'schedule_interview', jsonb_build_object('p_application', ap.id, 'p_location', null, 'p_link', null, 'p_panel', '[]'::jsonb), jsonb_build_array(
        _gc_f('p_starts', 'Date and time', 'datetime', true, null, '{"as":"iso"}'), _gc_f('p_minutes', 'Minutes', 'number', true, '30', '{"as":"int"}'),
        _gc_f('p_mode', 'Format', 'choice', true, 'In person', '{"options":["In person","Video","Phone"]}'),
        _gc_f('p_location', 'Where', 'text', true, case when place is not null then place || ', main office' end, '{"when":{"field":"p_mode","is":"In person"}}'),
        _gc_f('p_link', 'The video meeting''s link', 'url', true, null, '{"when":{"field":"p_mode","is":"Video"},"help":"It starts with https://"}'),
        _gc_f('one', 'Interviewer', 'choice', true, coalesce(j.hiring_manager, me)::text, jsonb_build_object('arg', 'p_panel', 'as', 'add', 'options', staff)),
        _gc_f('two', 'Second interviewer', 'choice', false, null, jsonb_build_object('arg', 'p_panel', 'as', 'add', 'none', 'No one', 'options', staff)),
        _gc_f('three', 'Third interviewer', 'choice', false, null, jsonb_build_object('arg', 'p_panel', 'as', 'add', 'none', 'No one', 'options', staff))),
        jsonb_build_object('submit', 'Schedule it', 'style', 'primary', 'done', 'Scheduled. Each interviewer has a task, and the candidate sees the time.', 'intro', format('Every candidate for this job is asked the same %s from the posting''s interview guide.',
          case when jsonb_array_length(coalesce(j.interview_guide, '[]')) = 0 then 'questions' else _n_words(jsonb_array_length(j.interview_guide), 'question', 'questions') end))),
      _gc_a('move', 'Move to the next step', 'move_application', jsonb_build_object('p_id', ap.id, 'p_note', null), jsonb_build_array(
        _gc_f('p_status', 'Move to', 'choice', true, null, jsonb_build_object('options', (select jsonb_agg(x order by o) from unnest(case when acc = 'hr' then array['HR screening', 'Manager review', 'Interview', 'References', 'Recommended'] else array['Interview', 'References', 'Recommended'] end) with ordinality u(x, o) where x <> ap.status))),
        _gc_f('p_note', 'Note for the record', 'long')), jsonb_build_object('submit', 'Move', 'done', 'Moved.')),
      _gc_a('rate', case when acc = 'hr' then 'Screen' else 'Rate' end, 'screen_application', jsonb_build_object('p_id', ap.id, 'p_meets', null), case when acc = 'hr' then jsonb_build_array(
          _gc_f('p_meets', 'Meets the posted minimum qualifications', 'yesno', false, case ap.meets_minimum when true then 'Yes' when false then 'No' end, '{"as":"bool"}')) else '[]'::jsonb end || jsonb_build_array(
        _gc_f('p_rating', 'Rating, 5 is best', 'choice', acc <> 'hr', ap.rating::text, '{"as":"int","none":"No rating","options":["5","4","3","2","1"]}'), _gc_f('p_note', 'Note', 'long')), jsonb_build_object('submit', 'Save', 'done', 'Saved.')),
      _gc_a('close', 'Not selected', 'move_application', jsonb_build_object('p_id', ap.id, 'p_status', 'Not selected'), jsonb_build_array(_gc_f('p_note', 'Why', 'long', true, null, '{"help":"For the record. The candidate doesn''t see this."}')),
        jsonb_build_object('submit', 'Close the application', 'style', 'destructive', 'done', 'Closed. Send the candidate the letter from the website.')));
  end if;
  if acc <> 'reads' then acts := acts || jsonb_build_array(_gc_a('note', 'Add a note', 'add_application_note', jsonb_build_object('p_id', ap.id), jsonb_build_array(_gc_f('p_body', 'Note', 'long', true, null, '{"help":"The candidate doesn''t see notes."}')), '{"submit":"Add it","done":"Added."}')); end if;

  secs := secs || jsonb_build_array(_gc_sec('Interviews', (select jsonb_agg(_gc_row(jsonb_build_object('id', i.id, 'title', to_char(i.starts_at at time zone tz, 'FMDay, FMMon FMDD, FMHH12:MI AM'), 'status', i.status,
      'tone', case i.status when 'Completed' then 'ok' when 'Scheduled' then 'warn' else 'bad' end, 'detail', concat_ws(' · ', i.mode, i.location, i.minutes || ' minutes'),
      'link', case when i.link ~ '^https://' then i.link end, 'link_label', 'Join the video meeting',
      'facts', jsonb_build_array(jsonb_build_array('Panel', (select string_agg(_hire_strip(p.full_name), ', ' order by p.full_name) from people p where p.id = any (i.panel))),
        jsonb_build_array('Average score', case when reach or acc = 'reads' then (select round(avg(x.total), 1)::text || ' of 5' from interview_scores x where x.interview = i.id) end)),
      -- the panel sees its own scores only, so nobody is led by another's (as the website's own rule)
      'lines', (select jsonb_agg(_gc_strip(jsonb_build_object('title', _hire_strip(p.full_name), 'value', x.total::text, 'detail', concat_ws('. ', x.recommendation, x.comments))) order by p.full_name) from interview_scores x join people p on p.id = x.panelist
                 where x.interview = i.id and (reach or acc = 'reads' or x.panelist = me)),
      'actions', case when me = any (i.panel) and i.status in ('Scheduled', 'Completed') then (select jsonb_build_array(_gc_a('score', case when mine.id is null then 'Score this interview' else 'Change my scores' end, 'score_interview', jsonb_build_object('p_interview', i.id, 'p_scores', '{}'::jsonb),
            (select jsonb_agg(_gc_f('q' || (g.o - 1), g.q ->> 'q', 'choice', true, mine.scores ->> (g.o - 1)::text, jsonb_build_object('arg', 'p_scores.' || (g.o - 1), 'options', '["5","4","3","2","1"]'::jsonb)) order by g.o)
               from jsonb_array_elements(case when jsonb_array_length(coalesce(i.questions, '[]')) = 0 then '[{"q":"Overall"}]' else i.questions end) with ordinality g(q, o))
            || jsonb_build_array(_gc_f('p_recommendation', 'Recommendation', 'choice', true, mine.recommendation, '{"options":["Strongly recommend","Recommend","Do not recommend"]}'), _gc_f('p_comments', 'Comments', 'long', false, mine.comments)),
            jsonb_build_object('submit', 'Submit scores', 'style', 'primary', 'done', 'Scores saved. Your average: {average}.', 'intro', '5 is outstanding, 1 is poor. Score on what you heard, not on the résumé.')))
          from (select 1) one left join interview_scores mine on mine.interview = i.id and mine.panelist = me) else '[]'::jsonb end
        || case when reach and i.status = 'Scheduled' then jsonb_build_array(_gc_a('held', 'Mark completed', 'update_interview', jsonb_build_object('p_id', i.id, 'p_status', 'Completed'), '[]', '{"done":"Marked completed."}'),
            _gc_a('missed', 'They didn''t come', 'update_interview', jsonb_build_object('p_id', i.id, 'p_status', 'No show'), '[]', '{"confirm":"Mark this interview as a no show?","submit":"Mark it","done":"Marked."}'),
            _gc_a('cancel', 'Cancel it', 'update_interview', jsonb_build_object('p_id', i.id, 'p_status', 'Cancelled'), '[]', '{"confirm":"Cancel this interview? The candidate is told.","submit":"Cancel the interview","style":"destructive","done":"Cancelled."}')) else '[]'::jsonb end)) order by i.starts_at)
    from interviews i where i.application = ap.id), 'None scheduled.'));

  if reach or acc = 'reads' then
    secs := secs || jsonb_build_array(_gc_sec('References', (select jsonb_agg(_gc_row(jsonb_build_object('id', r.id, 'title', r.name, 'status', r.status, 'tone', case r.status when 'Received' then 'ok' when 'Requested' then 'warn' when 'Not requested' then null else 'bad' end,
        'detail', concat_ws(', ', r.title, r.organization), 'facts', jsonb_build_array(jsonb_build_array('How they know each other', r.relationship), jsonb_build_array('Supervisor', case when r.supervisor then 'Yes' end), jsonb_build_array('Email', r.email), jsonb_build_array('Phone', r.phone),
          jsonb_build_array('Rating', r.rating || ' of 5'), jsonb_build_array('Asked about misconduct with a student or minor', r.responses ->> 'misconduct'), jsonb_build_array('What they said', r.notes)),
        'lines', (select jsonb_agg(jsonb_build_object('title', k, 'detail', v) order by k) from jsonb_each_text(coalesce(r.responses, '{}')) z(k, v) where k not in ('by_phone', 'rating', 'misconduct') and nullif(v, '') is not null),
        'actions', case when open_ and reach and r.status <> 'Received' then jsonb_build_array(
          _gc_a('ask', case when r.status = 'Requested' then 'Ask again' else 'Ask for the reference' end, 'request_reference', jsonb_build_object('p_id', r.id), '[]', jsonb_build_object('style', 'primary', 'submit', 'Ask them',
            'confirm', format('%s gets an email with a form. It works once, without an account.', r.name), 'done', 'Asked. {email_error}', 'disabled', case when coalesce(r.email, '') = '' then 'No email on file. Call them, then write down what they said.' end)),
          _gc_a('called', 'Record a phone check', 'record_reference', jsonb_build_object('p_id', r.id), jsonb_build_array(_gc_f('p_status', 'Result', 'choice', true, null, '{"options":["Received","Declined","Unable to reach"]}'),
            _gc_f('p_rating', 'Rating, 5 is best', 'choice', false, null, '{"as":"int","none":"No rating","options":["5","4","3","2","1"]}'),
            _gc_f('p_misconduct', 'Asked: was the candidate ever investigated for, or found to have engaged in, misconduct involving a student or minor?', 'choice', true, null, '{"options":["No","Yes","I don''t know"]}'),
            _gc_f('p_notes', 'What they said', 'long')), '{"submit":"Save","done":"Recorded."}')) end)) order by r.name) from application_references r where r.application = ap.id), 'None listed.',
      case when open_ and reach then jsonb_build_object('actions', jsonb_build_array(_gc_a('ref', 'Add a reference', 'add_reference', jsonb_build_object('p_application', ap.id), jsonb_build_array(_gc_f('name', 'Name', 'text', true, null, '{"arg":"p.name"}'), _gc_f('title', 'Title', 'text', false, null, '{"arg":"p.title"}'),
        _gc_f('organization', 'Organization', 'text', false, null, '{"arg":"p.organization"}'), _gc_f('relationship', 'How they know each other', 'text', false, null, '{"arg":"p.relationship"}'), _gc_f('email', 'Email', 'email', false, null, '{"arg":"p.email"}'), _gc_f('phone', 'Phone', 'text', false, null, '{"arg":"p.phone"}'),
        _gc_f('supervisor', 'A supervisor of theirs', 'yesno', false, 'No', '{"arg":"p.supervisor","as":"bool"}')), '{"submit":"Add","done":"Added."}'))) else '{}'::jsonb end));
  end if;

  secs := secs || jsonb_build_array(
    _gc_sec('The application', jsonb_build_array(
      _gc_row(jsonb_build_object('id', 'who', 'title', 'Candidate', 'detail', s ->> 'headline', 'facts', jsonb_build_array(jsonb_build_array('Email', s ->> 'email'), jsonb_build_array('Phone', s ->> 'phone'), jsonb_build_array('City', nullif(concat_ws(', ', s ->> 'city', s ->> 'state'), '')),
        jsonb_build_array('Certification', s ->> 'certifications'), jsonb_build_array('Experience', (s ->> 'years_experience') || ' years'), jsonb_build_array('Current employee', case when ap.internal then 'Yes' end)))))
      || coalesce((select jsonb_agg(_gc_row(jsonb_build_object('id', 'job' || o, 'title', coalesce(nullif(x ->> 'title', ''), 'Work'), 'detail', concat_ws(', ', nullif(x ->> 'employer', ''), concat_ws(' to ', nullif(x ->> 'from', ''), coalesce(nullif(x ->> 'to', ''), 'now'))),
          'facts', jsonb_build_array(jsonb_build_array('What they did', x ->> 'duties'), jsonb_build_array('Why they left', x ->> 'reason_left')))) order by o) from jsonb_array_elements(case when jsonb_typeof(s -> 'experience') = 'array' then s -> 'experience' else '[]' end) with ordinality e(x, o)), '[]')
      || coalesce((select jsonb_agg(_gc_row(jsonb_build_object('id', 'school' || o, 'title', coalesce(nullif(concat_ws(', ', nullif(x ->> 'degree', ''), nullif(x ->> 'field', '')), ''), 'School'), 'detail', concat_ws(', ', nullif(x ->> 'school', ''), nullif(x ->> 'year', '')))) order by o)
          from jsonb_array_elements(case when jsonb_typeof(s -> 'education') = 'array' then s -> 'education' else '[]' end) with ordinality e(x, o)), '[]')
      || case when nullif(trim(ap.letter), '') is not null then jsonb_build_array(_gc_row(jsonb_build_object('id', 'letter', 'title', 'Letter of intent', 'body', ap.letter))) else '[]'::jsonb end
      || case when jsonb_array_length(coalesce(j.questions, '[]')) > 0 then jsonb_build_array(_gc_row(jsonb_build_object('id', 'answers', 'title', 'Screening answers', 'status', case when ap.knockout then 'One missed the posted requirement' end, 'tone', 'warn',
          'facts', (select jsonb_agg(jsonb_build_array(q ->> 'q', ap.answers ->> (q ->> 'id')) order by o) from jsonb_array_elements(j.questions) with ordinality z(q, o))))) else '[]'::jsonb end),
    _gc_sec('Files', (select jsonb_agg(_gc_row(jsonb_build_object('id', 'file' || o, 'title', coalesce(nullif(x ->> 'kind', ''), 'Paper'), 'detail', x ->> 'name' || case when x ->> 'path' like 'demo/%' then '. A sample name, with no file behind it' else '' end,
        'actions', case when x ->> 'path' not like 'demo/%' and acc <> 'reads' then jsonb_build_array(_gc_a('open', 'Open it', 'hr_app_application_file', jsonb_build_object('p_id', ap.id, 'p_path', x ->> 'path'), '[]', '{"kind":"paper","done":"Opened."}')) end)) order by o)
      from jsonb_array_elements(coalesce(ap.files, '[]')) with ordinality e(x, o)), 'None.'),
    _gc_sec('Record', (select jsonb_agg(_gc_row(jsonb_build_object('id', e.id, 'title', e.kind, 'value', _gc_day((e.entered_at at time zone tz)::date), 'detail', concat_ws(' · ', (select _hire_strip(full_name) from people where id = e.entered_by), case when e.visible_to_candidate then 'the candidate sees this' end), 'body', e.body)) order by e.entered_at desc)
      from application_events e where e.application = ap.id and (reach or acc = 'reads' or e.kind <> 'Reference')), 'Nothing yet.'));

  return jsonb_build_object('allowed', true, 'private', true, 'ref', ap.id, 'title', _hire_strip(s ->> 'full_name'), 'intro', concat_ws(' · ', j.title, place, ap.app_no), 'tiles', jsonb_build_array(
      jsonb_build_object('label', 'Status', 'value', ap.status), jsonb_build_object('label', 'Minimum qualifications', 'value', case ap.meets_minimum when true then 'Meets' when false then 'Does not meet' else 'Not checked yet' end, 'tone', case ap.meets_minimum when true then 'ok' when false then 'bad' end),
      jsonb_build_object('label', 'Rating', 'value', coalesce(ap.rating || ' of 5', 'None yet'))) || case when reach or acc = 'reads' then jsonb_build_array(jsonb_build_object('label', 'References received', 'value',
      (select count(*) filter (where status = 'Received') || ' of ' || count(*) from application_references where application = ap.id))) else '[]'::jsonb end,
    'actions', acts, 'sections', secs) || case when acc = 'hr' and exists (select 1 from application_affidavits f where f.application = ap.id and f.reviewed_at is null)
      then jsonb_build_object('note', 'The pre-employment affidavit waits for Human Resources'' review. It is read and reviewed on the website.') else '{}'::jsonb end;
end $$;
revoke all on function hr_app_application(text, text, text), hr_app_application_file(uuid, text) from public, anon, authenticated;
grant execute on function hr_app_application(text, text, text), hr_app_application_file(uuid, text) to authenticated;
select _hand_functions_to_app();
