-- 0808: a sub job reaches every substitute who can take it, not only the favorites (rivals audit, December 2026).
-- Before    The five minute job (0064) listed the districts as k12_app, which sees none before one is chosen, so it did nothing. A job with
--           a favorite went to the favorites and stopped there, and a job nobody took never became Unfilled.
-- Now       When the favorites have had their time, the job goes to everyone else who can take it (_sub_why_not: active, cleared, takes that
--           kind of job, not kept away by the campus, not already booked), in groups with a wait between them. Human Resources sets both. The
--           next group goes early when everyone who was asked has passed. It stops when someone accepts. A job that starts today goes to
--           everyone at once. Nobody is told twice about the same opening, and nothing goes out in the district's quiet hours.
-- Reopened  When a booked substitute cancels, or the office releases them, the ones who were told "taken" hear that it is open again.
-- Also      A notice in the app and on the phone beside the email, for a substitute who signs in to K12 Stack: a job is open, you have it,
--           it was cancelled. Texts are as they were: the path is there and no provider is set.
-- Space: a timestamp and a yes or no on sub_jobs, three settings for each district, one row in the bell for each offer. No new table and no new timed job:
-- the one that is there looks only at districts with a job due for its next group.
-- Checks: stacks/people/tests/sub_offers_everyone.test.sql.
create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> 1 then raise exception '0808: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

insert into settings (org_id, key, value, basis, category, label, description, value_type, owner, min_value, max_value)
select o.id, s.k, s.v::jsonb, s.b, 'Leave and substitutes', s.l, s.d, s.t, 'department:human_resources', s.lo, s.hi from organizations o cross join (values
  ('subs_group_size', '10', 'District practice. No law sets the number.', 'Subs told at a time', 'After the favorites, an open job goes to this many subs at a time, first those who have worked at the campus. 0 tells everyone at once. A job that starts today always goes to everyone at once.', 'number', 0::numeric, 500::numeric),
  ('subs_group_minutes', '15', 'District practice. No law sets the number.', 'Minutes before the next group of subs', 'How long one group has before the next is told. The next group goes early when everyone in this one has passed.', 'number', 5, 240),
  ('subs_notices_on', 'true', 'District practice. The email goes either way.', 'Tell subs in the app and on their phone', 'A notice beside the email when a job is open, when they have it, and when it is cancelled. Only for subs who sign in to K12 Stack.', 'boolean', null, null)
) as s(k, v, b, l, d, t, lo, hi) on conflict do nothing;

insert into notification_topics (topic, module, label, required, default_channels, subject, body, link) values
  ('people.sub_offer', 'employee', 'A sub job is open for you', false, '{inapp}', 'Sub job: {job}, {day}', '{place}, {when}. The first substitute to accept gets it.', '#/campus/sub-jobs'),
  ('people.sub_change', 'employee', 'A sub job you have was booked or cancelled', false, '{inapp}', '{what}: {job}, {day}', '{place}, {when}. {next}', '#/campus/sub-jobs')
on conflict (topic) do nothing;

alter table sub_jobs add column next_offers_at timestamptz,          -- when the timer looks at an open job again; null means now
  add column all_told boolean not null default false;             -- every substitute who can take it has been told
comment on column sub_jobs.next_offers_at is 'When the next group of substitutes is told about this open job (0808).';

-- A notice to a substitute who has a sign-in, beside the email. Says which ways it went.
create function _sub_notice(p_sub uuid, p_topic text, p_data jsonb, p_at timestamptz default now()) returns text[] language plpgsql security definer set search_path = public as $$
declare used text[];
begin
  if not coalesce((_setting('subs_notices_on') #>> '{}')::boolean, true) then return '{}'; end if;
  if (select auth_user_id from people where id = p_sub) is null and exists (select 1 from organizations where id = current_org() and kind = 'district') then return '{}'; end if;
  select coalesce(array_agg(x), '{}') into used from jsonb_array_elements_text(notify(p_sub, p_topic, p_data) -> 'channels') x;
  if 'push' = any (used) and p_at > now() then   -- the phone keeps the district's quiet hours for substitutes too
    update push_outbox o set next_try_at = p_at from push_subscriptions s where s.id = o.subscription and s.person = p_sub and o.topic = p_topic and o.status = 'Queued' and o.next_try_at < p_at;
  end if;
  return array_remove(array[case when 'inapp' = any (used) then 'App' end, case when 'push' = any (used) then 'Phone' end], null);
end $$;

-- The favorites while they have first look, then everyone else a group at a time. How many were told this time.
create or replace function _sub_dispatch(p_job uuid) returns integer language plpgsql security definer set search_path = public as $$
declare j sub_jobs; n int := 0; s uuid; today date := (now() at time zone _tz())::date; size_ int; at_ timestamptz;
  qs time := coalesce(_setting('subs_quiet_start') #>> '{}', '21:00')::time; qe time := coalesce(_setting('subs_quiet_end') #>> '{}', '05:30')::time;
begin
  select * into j from sub_jobs where id = p_job for update;
  if j.id is null or j.status <> 'Open' or j.ends < today then return 0; end if;
  if j.stage = 'Favorites' and j.favorites_until > now() then
    for s in select distinct f.sub from sub_favorites f where f.owner_person = j.absent_person or f.campus = j.campus loop
      if _sub_why_not(j, s) is null and _sub_offer(j, s, 'Favorites') is not null then n := n + 1; end if;
    end loop;
    update sub_jobs set next_offers_at = _after_quiet(qs, qe, j.favorites_until) where id = j.id;
    return n;
  end if;
  if j.stage = 'Favorites' then update sub_jobs set stage = 'Everyone' where id = j.id; j.stage := 'Everyone'; end if;
  size_ := case when j.starts <= today then 0 else coalesce(setting_num('subs_group_size'), 10)::int end;
  -- those who know the campus first; after that the order changes from job to job, so nobody is always last
  for s in select p.person from sub_profiles p
            where p.status = 'Active' and j.kind = any (p.kinds) and not exists (select 1 from sub_offers o where o.job = j.id and o.sub = p.person)
            order by (select count(*) from sub_jobs x where x.assigned_sub = p.person and x.campus = j.campus and x.status = 'Filled' and x.ends < today) desc, md5(j.id::text || p.person::text) loop
    if _sub_why_not(j, s) is null and _sub_offer(j, s, 'Everyone') is not null then n := n + 1; end if;
    exit when size_ > 0 and n >= size_;
  end loop;
  -- everyone who can take it has it: look again in an hour, for someone who became free or was just cleared
  j.all_told := size_ = 0 or n < size_;
  at_ := case when j.all_told then now() + interval '1 hour' else _sub_send_at(j) + make_interval(mins => coalesce(setting_num('subs_group_minutes'), 15)::int) end;
  update sub_jobs set next_offers_at = _after_quiet(qs, qe, at_), all_told = j.all_told where id = j.id;
  return n;
end $$;

-- Its first statement marks what nobody took, and the loop is only the jobs whose time has come
do $do$ begin
  perform pg_temp.swap('sub_sweep()', $x$where status = 'Open' and ends >= lt::date loop$x$, $x$where status = 'Open' and ends >= lt::date and coalesce(next_offers_at, now()) <= now() order by starts, start_time loop$x$);
  -- everyone in the last group has passed: the next one doesn't wait
  perform pg_temp.swap('sub_offer_respond(text,text)', $x$responded_at = coalesce(responded_at, now()) where id = off.id;
$x$, $x$responded_at = coalesce(responded_at, now()) where id = off.id;
    update sub_jobs set next_offers_at = _after_quiet(coalesce(_setting('subs_quiet_start') #>> '{}', '21:00')::time, coalesce(_setting('subs_quiet_end') #>> '{}', '05:30')::time)
     where id = off.job and status = 'Open' and stage = 'Everyone' and next_offers_at > now() and not exists (select 1 from sub_offers o where o.job = off.job and o.response is null);
$x$);
  perform pg_temp.swap('_sub_offer(sub_jobs,uuid,text)', $x$  insert into sub_offers (job, sub,$x$,
    $x$  ch := ch || _sub_notice(p_sub, 'people.sub_offer', jsonb_build_object('job', j.title, 'day', to_char(j.starts, 'Dy Mon FMDD'), 'place', _place(j.campus), 'when', _sub_when(j)), at_);
  insert into sub_offers (job, sub,$x$);
  -- open again: whoever was told it was taken is told, with a link that works
  perform pg_temp.swap('sub_drop(uuid,text)', $x$delete from sub_offers where job = j.id and sub = me;$x$, $x$delete from sub_offers where job = j.id and (sub = me or response = 'Taken');$x$);
  perform pg_temp.swap('campus_job_action(uuid,text,text)', $x$delete from sub_offers where job = j.id and sub = j.assigned_sub;$x$, $x$delete from sub_offers where job = j.id and (sub = j.assigned_sub or response = 'Taken');$x$);
  -- the office can tell more people now, also while the favorites still have first look
  perform pg_temp.swap('campus_job_action(uuid,text,text)', $x$    n := _sub_dispatch(j.id);
$x$, $x$    n := _sub_dispatch(j.id);
    if n = 0 and j.status = 'Open' and j.stage = 'Favorites' and j.favorites_until > now() then
      update sub_jobs set favorites_until = now() where id = j.id;
      n := _sub_dispatch(j.id);
    end if;
$x$);
  perform pg_temp.swap('_sub_tell_filled(uuid)', $x$  if a.email is not null then$x$,
    $x$  perform _sub_notice(j.assigned_sub, 'people.sub_change', jsonb_build_object('what', 'You have the job', 'job', j.title, 'day', to_char(j.starts, 'Dy Mon FMDD'), 'place', _place(j.campus), 'when', _sub_when(j), 'next', 'Check in at the front office.'));
  if a.email is not null then$x$);
  perform pg_temp.swap('_sub_cancel(uuid,text,text)', $x$    if s.phone is not null and s.sms_ok then$x$,
    $x$    perform _sub_notice(j.assigned_sub, 'people.sub_change', jsonb_build_object('what', 'Job cancelled', 'job', j.title, 'day', to_char(j.starts, 'Dy Mon FMDD'), 'place', _place(j.campus), 'when', _sub_when(j), 'next', 'You don''t need to come in.'));
    if s.phone is not null and s.sms_ok then$x$);
  -- the office sees when the next group goes
  perform pg_temp.swap('_campus_fill_board_body(date,date)', $x$'favorites_until', j.favorites_until, $x$, $x$'favorites_until', j.favorites_until,
        'all_told', j.status = 'Open' and j.all_told, 'next_group', case when j.status = 'Open' and j.stage = 'Everyone' and not j.all_told and j.next_offers_at > now() then
          to_char(j.next_offers_at at time zone _tz(), case when (j.next_offers_at at time zone _tz())::date = (now() at time zone _tz())::date then 'FMHH12:MI AM' else 'FMDay "at" FMHH12:MI AM' end) end, $x$);
  -- no provider sends texts today, so nobody is promised one
  perform pg_temp.swap('hire_applicant(uuid,date,text,text,text,text,text[],boolean)', 'job offers come by text and email.', 'job offers come by email, and to your phone if you turn on phone notices.');
end $do$;
update import_kinds set description = replace(description, 'gets job offers by text and email.', 'gets job offers by email, and by a phone notice if they turn those on.') where kind = 'substitutes';

-- The list of districts is read as whoever runs the job (the database's own timer), as in 0680; each district's work runs as k12_app inside it.
create or replace function sub_sweep_all() returns integer language plpgsql security invoker set search_path = public as $$
declare o uuid; n int := 0;
begin
  for o in select g.id from organizations g where g.status = 'Active' and not (g.kind = 'demo' and exists (select 1 from organizations where shared)) and (g.expires_at is null or g.expires_at > now())
      and exists (select 1 from sub_jobs j where j.org_id = g.id and j.status = 'Open' and (coalesce(j.next_offers_at, now()) <= now() or j.starts <= current_date)) loop
    perform set_config('k12.org', o::text, true);
    begin n := n + sub_sweep(); exception when others then raise warning 'sub jobs for %: %', o, sqlerrm; end;
  end loop;
  perform set_config('k12.org', '', true);
  return n;
end $$;

revoke all on function sub_sweep_all(), sub_sweep(), _sub_dispatch(uuid), _sub_notice(uuid, text, jsonb, timestamptz) from public, anon, authenticated;
select _hand_functions_to_app();
