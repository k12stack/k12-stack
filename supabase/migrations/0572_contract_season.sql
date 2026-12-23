-- 0572: Contract season (gap review rank 25). Once a year: each supervisor says who to renew, Human Resources reviews, the
-- Board acts, contracts go out in one step and come back signed, and notices are tracked against the day the district entered.
-- Employees resign on a form that Human Resources accepts, which starts the leaving steps that are already there (0350).
-- UNVERIFIED, LEGAL REVIEW REQUIRED: the last day to give notice of nonrenewal, the last day to resign without consent, who
-- must be notified and how, and whether a typed name signs an employment contract. The State's code could not be opened when
-- this was written, so the days are entered by the district, signing here is off until it is turned on, and the words of each
-- contract are the district's own.
insert into settings (org_id, key, value, basis, category, label, description, value_type, owner)
select o.id, 'hr_contracts_signed_here', 'false', 'Off until your attorney agrees that a typed name, sent while signed in, can sign an employment contract. Until then record each signed paper contract.', 'Human Resources', 'Employees sign their contract in K12 Stack', 'When this is on, each person reads their contract, types their name and signs. The words, the time and a fingerprint of the words are kept. It is under My job, so the Employee Stack has to be on.', 'boolean', 'department:human_resources' from organizations o on conflict do nothing;
insert into authority_rules (org_id, action, role_min, note) select o.id, x.a, x.r, x.n from organizations o cross join (values
  ('people.contract_season.run', 'Manager', 'Open a contract season, enter its days, record the Board''s action, send contracts and record notices'),
  ('people.contract_season.review', 'Manager', 'Agree with a supervisor''s recommendation; never your own contract or your own recommendation')) x(a, r, n)
 where not exists (select 1 from authority_rules y where y.org_id = o.id and y.action = x.a);

create table contract_seasons (
  id uuid primary key default gen_random_uuid(), school_year text not null check (school_year ~ '^\d{4}-\d{4}$'), recommend_by date, notice_by date, sign_by date, resign_free_until date, words jsonb not null default '{}',
  status text not null default 'Open' check (status in ('Open', 'Closed')), opened_by uuid references people(id) deferrable, opened_at timestamptz not null default now()
);
select _org_table('contract_seasons');
create unique index contract_seasons_year on contract_seasons (org_id, school_year);
create table contract_choices (
  id uuid primary key default gen_random_uuid(), season uuid not null references contract_seasons(id) on delete cascade deferrable, person uuid not null references people(id) on delete cascade deferrable, old_type text not null, old_ends date, supervisor uuid references people(id) deferrable, place text,
  choice text check (choice in ('Renew', 'Do not renew')), new_type text check (new_type in ('Probationary', 'Term', 'Continuing', 'Non-Chapter 21')), starts date, ends date, reason text, chosen_by uuid references people(id) deferrable, chosen_at timestamptz,
  reviewed_by uuid references people(id) deferrable, reviewed_at timestamptz, board_date date, board_action text, words text, sent_at timestamptz, signed_at timestamptz, signed_how text check (signed_how in ('in K12 Stack', 'on paper')), signed_name text, signed_sha256 text,
  declined_at timestamptz, declined_why text, notice_on date, notice_how text, notice_by uuid references people(id) deferrable, notice_was jsonb not null default '[]', contract uuid references employment_contracts(id) on delete set null deferrable,
  unique (season, person), check (reviewed_by is null or reviewed_by is distinct from chosen_by)
);
select _org_table('contract_choices');
create index contract_choices_supervisor on contract_choices (supervisor) where choice is null;
create index contract_choices_person on contract_choices (person);
select _legal_hold_guard_on('contract_choices');
create table resignations (
  id uuid primary key default gen_random_uuid(), person uuid not null references people(id) on delete cascade deferrable, last_day date not null, reason text not null check (reason in ('Resignation', 'Retirement')), words text, sent_at timestamptz not null default now(),
  status text not null default 'Sent' check (status in ('Sent', 'Accepted', 'Not accepted', 'Taken back', 'Closed')), decided_by uuid references people(id) deferrable, decided_at timestamptz, decided_why text
);
select _org_table('resignations');
create unique index resignations_open on resignations (person) where status = 'Sent';
select _legal_hold_guard_on('resignations');

create function _contract_stage(c contract_choices) returns text language sql immutable set search_path = public as $$
  select case when c.choice is null then 'To recommend' when c.reviewed_at is null then 'To review' when c.board_date is null then 'For the Board'
    when c.choice = 'Do not renew' then case when c.notice_on is null then 'Notice to give' else 'Notice given' end
    when c.declined_at is not null then 'Turned down' when c.signed_at is not null then 'Signed' when c.sent_at is not null then 'Waiting for a signature' else 'To send' end $$;

-- ---------------------------------------------------------------- Human Resources runs the season
create function _season_run(p_season uuid, out a jsonb, out s contract_seasons) language plpgsql security definer set search_path = public as $$
begin
  a := authorize('people.contract_season.run', 'human_resources');
  if not (a ->> 'allowed')::boolean then return; end if;
  select * into s from contract_seasons where id = p_season for update;
  if s.id is null then a := refuse('people.contract_season.run', 'No such contract season.', p_season::text); elsif s.status <> 'Open' then a := refuse('people.contract_season.run', 'That season is closed.', s.school_year); end if;
end $$;
-- Everyone on a probationary, term or non-Chapter 21 contract that runs out before the new year does, and isn't leaving. A continuing contract goes on by itself.
create function _season_fill(p_season uuid) returns int language plpgsql security definer set search_path = public as $$
declare s contract_seasons; n int; july date; first_ date;
begin
  select * into s from contract_seasons where id = p_season; july := make_date(left(s.school_year, 4)::int, 7, 1);
  first_ := coalesce((select min(first_day) from work_calendars where org_id = s.org_id and school_year = s.school_year), july + 31);
  insert into contract_choices (season, person, old_type, old_ends, supervisor, place)
  select s.id, c.person, c.contract_type, c.ends, boss.person, r.name
    from (select distinct on (person) * from employment_contracts where org_id = s.org_id and starts <= july - 1 order by person, starts desc) c
    join hr_employees h on h.person = c.person and h.status <> 'Terminated' and h.last_day is null
    left join lateral (select p.reports_to, p.campus from position_assignments x join positions p on p.id = x.position where x.person = c.person and x.ends is null order by x.starts desc limit 1) seat on true
    left join lateral (select x.person from position_assignments x where x.position = seat.reports_to and (x.ends is null or x.ends >= _gov_today()) order by x.starts desc limit 1) boss on true
    left join records r on r.id = seat.campus
   where c.contract_type in ('Probationary', 'Term', 'Non-Chapter 21') and (c.ends is null or c.ends < first_ + 31)   -- a contract for twelve months can end a few weeks into the new year; a two-year one that covers it stays out
     and not exists (select 1 from employment_contracts z where z.person = c.person and z.starts >= july and z.starts < july + 365)
  on conflict (season, person) do nothing;
  get diagnostics n = row_count; return n;
end $$;
create function open_contract_season(p_school_year text, p_recommend_by date, p_notice_by date default null, p_sign_by date default null, p_resign_free_until date default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('people.contract_season.run', 'human_resources'); id_ uuid; n int;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if coalesce(p_school_year, '') !~ '^\d{4}-\d{4}$' or right(p_school_year, 4)::int <> left(p_school_year, 4)::int + 1 then return refuse('people.contract_season.run', 'Write the school year the new contracts cover, like 2027-2028.', p_school_year); end if;
  if p_recommend_by is null then return refuse('people.contract_season.run', 'Say when supervisors finish their recommendations.', p_school_year); end if;
  begin
    insert into contract_seasons (school_year, recommend_by, notice_by, sign_by, resign_free_until, opened_by, words) values (p_school_year, p_recommend_by, p_notice_by, p_sign_by, p_resign_free_until, current_person_id(), coalesce((select words from contract_seasons where org_id = current_org() order by school_year desc limit 1), '{}')) returning id into id_;
  exception when unique_violation then return refuse('people.contract_season.run', 'The season for that year is already open or closed.', p_school_year); end;
  n := _season_fill(id_);
  perform _publish('people.contract_season.opened', jsonb_build_object('season', id_, 'school_year', p_school_year, 'people', n), null);
  return a || jsonb_build_object('id', id_, 'people', n, 'say', format('Open, with %s on it.', _n_words(n, 'person', 'people')));
end $$;
create function change_contract_season(p_season uuid, p_recommend_by date, p_notice_by date default null, p_sign_by date default null, p_resign_free_until date default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare e record; n int;
begin
  select * into e from _season_run(p_season);
  if not (e.a ->> 'allowed')::boolean then return e.a; end if;
  if p_recommend_by is null then return refuse('people.contract_season.run', 'Say when supervisors finish their recommendations.', (e.s).school_year); end if;
  update contract_seasons set recommend_by = p_recommend_by, notice_by = p_notice_by, sign_by = p_sign_by, resign_free_until = p_resign_free_until where id = p_season;
  n := _season_fill(p_season);
  return e.a || jsonb_build_object('say', case when n > 0 then format('Saved, and %s added.', _n_words(n, 'new person', 'new people')) else 'Saved.' end);
end $$;
create function save_contract_words(p_season uuid, p_type text, p_words text) returns jsonb language plpgsql security definer set search_path = public as $$
declare e record;
begin
  select * into e from _season_run(p_season);
  if not (e.a ->> 'allowed')::boolean then return e.a; end if;
  if p_type is null or p_type not in ('Probationary', 'Term', 'Continuing', 'Non-Chapter 21') then return refuse('people.contract_season.run', 'Choose the kind of contract.', p_type); end if;
  if length(coalesce(p_words, '')) > 40000 then return refuse('people.contract_season.run', 'That is over 40,000 letters.', p_type); end if;
  update contract_seasons set words = case when nullif(trim(p_words), '') is null then words - p_type else words || jsonb_build_object(p_type, trim(p_words)) end where id = p_season;
  return e.a;
end $$;
create function close_contract_season(p_season uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare e record; n int;
begin
  select * into e from _season_run(p_season);
  if not (e.a ->> 'allowed')::boolean then return e.a; end if;
  select count(*) into n from contract_choices c join hr_employees h on h.person = c.person and h.status <> 'Terminated' and h.last_day is null where c.season = p_season and _contract_stage(c) not in ('Signed', 'Notice given', 'Turned down');
  if n > 0 then return refuse('people.contract_season.run', format('%s still open. Finish %s first.', _n_words(n, 'contract is', 'contracts are'), case when n = 1 then 'it' else 'them' end), (e.s).school_year); end if;
  update contract_seasons set status = 'Closed' where id = p_season;
  return e.a;
end $$;

-- ---------------------------------------------------------------- the supervisor's recommendation
create function recommend_contract(p_id uuid, p_choice text, p_new_type text default null, p_reason text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare c contract_choices; me uuid := current_person_id(); a jsonb := '{"allowed": true}'; yr text;
begin
  select x.* into c from contract_choices x join contract_seasons s on s.id = x.season and s.status = 'Open' where x.id = p_id for update of x;
  if c.id is null or me is null then return jsonb_build_object('allowed', false, 'reason', 'That contract isn''t in an open season.'); end if;
  if c.supervisor is distinct from me then a := authorize('people.contract_season.run', 'human_resources', null, array[c.person]); if not (a ->> 'allowed')::boolean then return a; end if; end if;
  if c.person = me then return refuse('people.contract.recommend', 'Nobody recommends their own contract.', p_id::text); end if;
  if c.board_date is not null then return refuse('people.contract.recommend', 'The Board has acted on this one.', p_id::text); end if;
  if p_choice is null or p_choice not in ('Renew', 'Do not renew') then return refuse('people.contract.recommend', 'Renew it, or don''t.', p_id::text); end if;
  if p_choice = 'Do not renew' and nullif(trim(p_reason), '') is null then return refuse('people.contract.recommend', 'Say why. Only Human Resources managers read it.', p_id::text); end if;
  if p_new_type is not null and p_new_type not in ('Probationary', 'Term', 'Continuing', 'Non-Chapter 21') then return refuse('people.contract.recommend', 'Choose a kind of contract.', p_id::text); end if;
  select school_year into yr from contract_seasons where id = c.season;
  update contract_choices set choice = p_choice, new_type = case when p_choice = 'Renew' then coalesce(nullif(p_new_type, ''), old_type) end, reason = nullif(trim(p_reason), ''), chosen_by = me, chosen_at = now(), reviewed_by = null, reviewed_at = null where id = p_id;
  perform write_audit('people.contract.recommend', 'Allowed', format('%s, %s', p_id, yr));
  return a;
end $$;
-- "Renew everyone else I supervise": the same contract again, for each person nobody has decided on.
create function recommend_all_contracts(p_season uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); n int;
begin
  update contract_choices c set choice = 'Renew', new_type = c.old_type, chosen_by = me, chosen_at = now() from contract_seasons s where s.id = p_season and c.season = s.id and s.org_id = current_org() and s.status = 'Open' and c.supervisor = me and c.person <> me and c.choice is null;
  get diagnostics n = row_count;
  if n = 0 then return refuse('people.contract.recommend', 'Nobody is left to recommend.', p_season::text); end if;
  perform write_audit('people.contract.recommend', 'Allowed', format('%s renewals, %s', n, p_season));
  return jsonb_build_object('allowed', true, 'done', n, 'say', _n_words(n, 'renewal', 'renewals') || ' sent to Human Resources.');
end $$;
-- One at a time, or every renewal that is waiting. Not renewing someone is always read one at a time.
create function review_contracts(p_season uuid default null, p_id uuid default null, p_back text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; me uuid := current_person_id(); c contract_choices; n int; mine int;
begin
  if p_id is not null then
    select x.* into c from contract_choices x join contract_seasons s on s.id = x.season and s.status = 'Open' where x.id = p_id for update of x;
    a := authorize('people.contract_season.review', 'human_resources', null, array[c.person, case when p_back is null then c.chosen_by end]);
    if not (a ->> 'allowed')::boolean then return a; end if;
    if c.id is null or c.choice is null or c.board_date is not null or (p_back is null and c.reviewed_at is not null) then return refuse('people.contract_season.review', 'That one isn''t waiting for review.', p_id::text); end if;
    if p_back is not null then
      if trim(p_back) = '' then return refuse('people.contract_season.review', 'Say what to change.', p_id::text); end if;
      update contract_choices set choice = null, new_type = null, chosen_by = null, chosen_at = null, reviewed_by = null, reviewed_at = null, reason = 'Sent back: ' || trim(p_back) where id = p_id;
    else update contract_choices set reviewed_by = me, reviewed_at = now() where id = p_id; end if;
    return a;
  end if;
  a := authorize('people.contract_season.review', 'human_resources');
  if not (a ->> 'allowed')::boolean then return a; end if;
  select count(*) into mine from contract_choices c2 join contract_seasons s on s.id = c2.season and s.status = 'Open' where s.id = p_season and c2.choice = 'Renew' and c2.reviewed_at is null and (c2.person = me or c2.chosen_by = me);
  update contract_choices x set reviewed_by = me, reviewed_at = now() from contract_seasons s where s.id = p_season and s.org_id = current_org() and s.status = 'Open' and x.season = s.id and x.choice = 'Renew' and x.reviewed_at is null and x.person <> me and x.chosen_by is distinct from me;
  get diagnostics n = row_count;
  if n = 0 then return refuse('people.contract_season.review', case when mine > 0 then 'Someone else reviews your own contract and what you recommended.' else 'No renewal is waiting for review.' end, p_season::text); end if;
  return a || jsonb_build_object('done', n, 'say', _n_words(n, 'renewal', 'renewals') || ' ready for the Board.' || case when mine > 0 then format(' %s left for someone else.', mine) else '' end);
end $$;

-- ---------------------------------------------------------------- the Board, the contracts and the notices
create function record_contract_board(p_season uuid, p_choice text, p_date date, p_action text) returns jsonb language plpgsql security definer set search_path = public as $$
declare e record; n int; y int;
begin
  select * into e from _season_run(p_season);
  if not (e.a ->> 'allowed')::boolean then return e.a; end if;
  y := left((e.s).school_year, 4)::int;
  if p_choice is null or p_choice not in ('Renew', 'Do not renew') then return refuse('people.contract_season.run', 'Choose renewals or nonrenewals.', (e.s).school_year); end if;
  if p_date is null or p_date > _gov_today() or nullif(trim(p_action), '') is null then return refuse('people.contract_season.run', 'Enter the day the Board acted, today or earlier, and the agenda item.', (e.s).school_year); end if;
  update contract_choices set board_date = p_date, board_action = trim(p_action), starts = case when p_choice = 'Renew' then case when old_ends >= make_date(y, 1, 1) then old_ends + 1 else make_date(y, 7, 1) end end,   -- the day after one that ends this year, and otherwise July 1, for a year
      ends = case when p_choice = 'Renew' and new_type <> 'Continuing' then (case when old_ends >= make_date(y, 1, 1) then old_ends + 1 else make_date(y, 7, 1) end + interval '1 year')::date - 1 end
   where season = p_season and choice = p_choice and reviewed_at is not null and board_date is null;
  get diagnostics n = row_count;
  if n = 0 then return refuse('people.contract_season.run', 'None are waiting for the Board.', (e.s).school_year); end if;
  return e.a || jsonb_build_object('done', n, 'say', _n_words(n, 'contract', 'contracts') || ' recorded.');
end $$;
create function _contract_text(p_words text, c contract_choices, p_year text) returns text language sql stable security definer set search_path = public as $$
  select replace(replace(replace(replace(replace(replace(replace(p_words, '{name}', p.full_name), '{position}', coalesce(p.title, '')), '{place}', coalesce(c.place, '')), '{year}', p_year), '{starts}', coalesce(_gc_day(c.starts), '')), '{ends}', coalesce(_gc_day(c.ends), '')), '{district}', _district_name()) from people p where p.id = c.person $$;
-- Freezes the words for each person and puts the contract in front of them. A person with nothing to sign gets nothing.
create function send_contracts(p_season uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare e record; n int; bad text;
begin
  select * into e from _season_run(p_season);
  if not (e.a ->> 'allowed')::boolean then return e.a; end if;
  select string_agg(distinct new_type, ' and ') into bad from contract_choices c where season = p_season and _contract_stage(c) = 'To send' and not (e.s).words ? new_type;
  if bad is not null then return refuse('people.contract_season.run', format('Add the words of your %s contract first.', bad), (e.s).school_year); end if;
  update contract_choices c set words = _contract_text((e.s).words ->> c.new_type, c, (e.s).school_year), sent_at = now() where c.season = p_season and _contract_stage(c) = 'To send';
  get diagnostics n = row_count;
  if n = 0 then return refuse('people.contract_season.run', 'No contract is ready to send. The Board acts on it first.', (e.s).school_year); end if;
  perform _publish('people.contracts.sent', jsonb_build_object('season', p_season, 'count', n), null);
  return e.a || jsonb_build_object('done', n, 'say', _n_words(n, 'contract', 'contracts') || ' sent.');
end $$;
create function _contract_signed(p_id uuid, p_how text, p_name text, p_on timestamptz) returns void language plpgsql security definer set search_path = public as $$
declare c contract_choices; k uuid;
begin
  select * into c from contract_choices where id = p_id;
  update employment_contracts set ends = c.starts - 1 where person = c.person and starts < c.starts and (ends is null or ends >= c.starts);
  insert into employment_contracts (person, contract_type, starts, ends, board_date, board_action, note, entered_by) values (c.person, c.new_type, c.starts, c.ends, c.board_date, c.board_action, 'Signed ' || p_how || ', ' || _gc_day((p_on at time zone _tz())::date), coalesce(c.reviewed_by, c.chosen_by))
    on conflict (person, starts) do update set contract_type = excluded.contract_type, ends = excluded.ends, board_date = excluded.board_date, board_action = excluded.board_action, note = excluded.note returning id into k;
  update contract_choices set signed_at = p_on, signed_how = p_how, signed_name = p_name, signed_sha256 = encode(sha256(convert_to(c.words, 'UTF8')), 'hex'), contract = k where id = p_id;
end $$;
create function answer_my_contract(p_id uuid, p_name text default null, p_no_why text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare c contract_choices; me uuid := current_person_id();
begin
  select x.* into c from contract_choices x join contract_seasons s on s.id = x.season and s.status = 'Open' where x.id = p_id and x.person = me for update of x;
  if c.id is null or _contract_stage(c) <> 'Waiting for a signature' then return jsonb_build_object('allowed', false, 'reason', 'There is no contract waiting for you here.'); end if;
  if p_no_why is not null then
    if trim(p_no_why) = '' then return jsonb_build_object('allowed', false, 'reason', 'Say why, or ask Human Resources before you turn it down.'); end if;
    update contract_choices set declined_at = now(), declined_why = trim(p_no_why) where id = p_id;
    perform write_audit('people.contract.decline', 'Allowed', p_id::text); return jsonb_build_object('allowed', true);
  end if;
  if not hr_setting_bool('hr_contracts_signed_here', false) then return jsonb_build_object('allowed', false, 'reason', 'Your district signs contracts on paper. Print it, sign it and return it to Human Resources.'); end if;
  if lower(regexp_replace(trim(coalesce(p_name, '')), '\s+', ' ', 'g')) <> lower(trim(regexp_replace((select full_name from people where id = me), '\s*\((synthetic|demo)\)', '', 'g'))) then return jsonb_build_object('allowed', false, 'reason', 'Type your full name the way it is on the contract.'); end if;
  perform _contract_signed(p_id, 'in K12 Stack', trim(p_name), now());
  perform write_audit('people.contract.sign', 'Allowed', p_id::text);
  return jsonb_build_object('allowed', true);
end $$;
create function record_paper_contract(p_id uuid, p_on date) returns jsonb language plpgsql security definer set search_path = public as $$
declare c contract_choices; a jsonb;
begin
  select x.* into c from contract_choices x join contract_seasons s on s.id = x.season and s.status = 'Open' where x.id = p_id for update of x;
  a := authorize('people.contract_season.run', 'human_resources', null, array[c.person]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if c.id is null or _contract_stage(c) not in ('Waiting for a signature', 'Turned down') then return refuse('people.contract_season.run', 'That contract isn''t out for a signature.', p_id::text); end if;
  if p_on is null or p_on > _gov_today() or p_on < c.board_date then return refuse('people.contract_season.run', 'Enter the day they signed, between the Board''s action and today.', p_id::text); end if;
  update contract_choices set declined_at = null, declined_why = null where id = p_id;
  perform _contract_signed(p_id, 'on paper', null, p_on + time '12:00');
  return a;
end $$;
create function record_contract_notice(p_id uuid, p_on date, p_how text, p_why text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare c contract_choices; a jsonb; s contract_seasons;
begin
  select x.* into c from contract_choices x where x.id = p_id for update; select * into s from contract_seasons where id = c.season;
  a := authorize('people.contract_season.run', 'human_resources', null, array[c.person]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if c.id is null or s.status <> 'Open' or c.choice is distinct from 'Do not renew' or c.board_date is null then return refuse('people.contract_season.run', 'The Board acts first, then the notice is given.', p_id::text); end if;
  if p_on is null or p_on > _gov_today() or nullif(trim(p_how), '') is null then return refuse('people.contract_season.run', 'Enter the day it was given, today or earlier, and how.', p_id::text); end if;
  if p_on < c.board_date then return refuse('people.contract_season.run', format('The Board acted %s. The notice comes on or after that day.', _gc_day(c.board_date)), p_id::text); end if;
  if c.notice_on is not null and nullif(trim(p_why), '') is null then return refuse('people.contract_season.run', 'A notice is already recorded. Say why it changes; the first one is kept.', p_id::text); end if;
  update contract_choices set notice_on = p_on, notice_how = trim(p_how), notice_by = current_person_id(), notice_was = notice_was || case when c.notice_on is null then '[]'::jsonb else jsonb_build_array(jsonb_build_object('on', c.notice_on, 'how', c.notice_how, 'by', c.notice_by, 'why', trim(p_why), 'at', now())) end where id = p_id;
  return a || jsonb_build_object('say', case when p_on > s.notice_by then format('Saved. That is after %s, the last day you entered. Call your attorney today.', _gc_day(s.notice_by)) else 'Saved.' end);
end $$;

-- ---------------------------------------------------------------- resigning
create function send_resignation(p_last_day date, p_reason text, p_words text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id();
begin
  if me is null or not exists (select 1 from hr_employees where person = me and status <> 'Terminated') then return jsonb_build_object('allowed', false, 'reason', 'Only a current employee can send this.'); end if;
  if exists (select 1 from staff_departures where person = me and status = 'Planned') then return jsonb_build_object('allowed', false, 'reason', 'Your last day is already on file. Human Resources can change it.'); end if;
  if p_last_day is null or p_last_day < _gov_today() then return jsonb_build_object('allowed', false, 'reason', 'Choose your last day, today or later.'); end if;
  if p_reason is null or p_reason not in ('Resignation', 'Retirement') then return jsonb_build_object('allowed', false, 'reason', 'Say whether you are resigning or retiring.'); end if;
  begin insert into resignations (person, last_day, reason, words) values (me, p_last_day, p_reason, nullif(trim(left(p_words, 5000)), ''));
  exception when unique_violation then return jsonb_build_object('allowed', false, 'reason', 'You already sent one. Take it back first to change it.'); end;
  perform write_audit('people.resignation.send', 'Allowed', me::text);
  return jsonb_build_object('allowed', true);
end $$;
create function take_back_resignation() returns jsonb language plpgsql security definer set search_path = public as $$
begin
  update resignations set status = 'Taken back', decided_at = now() where person = current_person_id() and status = 'Sent';
  if not found then return jsonb_build_object('allowed', false, 'reason', 'Human Resources has already answered it. Talk with them.'); end if;
  perform write_audit('people.resignation.take_back', 'Allowed', current_person_id()::text);
  return jsonb_build_object('allowed', true);
end $$;
create function answer_resignation(p_id uuid, p_accept boolean, p_last_day date default null, p_why text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare r resignations; a jsonb;
begin
  select * into r from resignations where id = p_id for update;
  if r.id is null or r.status <> 'Sent' then return jsonb_build_object('allowed', false, 'reason', 'That one has been answered.'); end if;
  if p_accept and coalesce(p_last_day, r.last_day) < _gov_today() then a := terminate_employee(r.person, coalesce(p_last_day, r.last_day), r.reason);   -- answered late: the day has passed, so access ends now
    if not (a ->> 'allowed')::boolean then return a; end if;
  elsif p_accept then
    a := record_departure_notice(r.person, (r.sent_at at time zone _tz())::date, coalesce(p_last_day, r.last_day), r.reason);
    if not (a ->> 'allowed')::boolean then return a; end if;
  else
    a := authorize('people.employee.terminate', 'human_resources', null, array[r.person]);
    if not (a ->> 'allowed')::boolean then return a; end if;
    if nullif(trim(p_why), '') is null then return refuse('people.employee.terminate', 'Say why. The employee reads it.', p_id::text); end if;
  end if;
  update resignations set status = case when p_accept then 'Accepted' else 'Not accepted' end, decided_by = current_person_id(), decided_at = now(), decided_why = nullif(trim(p_why), ''), last_day = case when p_accept then coalesce(p_last_day, last_day) else last_day end where id = p_id;
  return a;
end $$;

-- Someone whose last day went on file another way has nothing left to answer
create function _resignation_ends() returns trigger language plpgsql security definer set search_path = public as $$
begin
  if coalesce(current_setting('k12.cloning', true), '') <> 'on' then update resignations set status = 'Closed', decided_by = current_person_id(), decided_at = now(), decided_why = 'Their last day was put on file.' where person = new.person and status = 'Sent'; end if;
  return new;
end $$;
create trigger hr_resignation_ends after update of status, last_day on hr_employees for each row when (new.last_day is not null or new.status = 'Terminated') execute function _resignation_ends();

-- ---------------------------------------------------------------- papers
create function contract_paper(p_id uuid) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare c contract_choices; b jsonb;
begin
  select * into c from contract_choices where id = p_id;
  if c.id is null or c.words is null or not coalesce(c.person = current_person_id() or _hr_sees(), false) then return jsonb_build_object('allowed', false, 'reason', 'That contract isn''t yours to open.'); end if;
  select _paper('h1', 'Employment contract') || coalesce(jsonb_agg(jsonb_build_object('k', 'p', 'x', trim(w)) order by o) filter (where trim(w) <> ''), '[]') into b from regexp_split_to_table(c.words, '\n+') with ordinality z(w, o);
  return jsonb_build_object('allowed', true, 'title', 'Contract, ' || (select full_name from people where id = c.person), 'made_at', now(), 'blocks', b || _paper_facts('Board approval', concat_ws(', ', _gc_day(c.board_date), c.board_action), 'Signed', case when c.signed_at is not null then concat_ws(', ', c.signed_name, _gc_when(c.signed_at), c.signed_how) end)
    || case when c.signed_at is null then _paper('p', 'Employee: ______________________________   Date: ______________') || _paper('p', 'For the district: ______________________________   Date: ______________') else '[]'::jsonb end, 'foot', 'Printed ' || to_char(now() at time zone _tz(), 'FMMonth FMDD, YYYY') || '.');
end $$;
-- What goes in the open part of the Board's packet: renewals by place. Nobody who isn't being renewed is named on it.
create function contract_board_paper(p_season uuid) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare s contract_seasons; b jsonb; n int;
begin
  select * into s from contract_seasons where id = p_season;
  if s.id is null or not (_hr_at_least(3) or reads_all()) then return jsonb_build_object('allowed', false, 'reason', 'A Human Resources manager prints this list.'); end if;
  select coalesce(jsonb_agg(x order by place, o), '[]') into b from (
    select coalesce(place, 'District offices') place, 0 o, jsonb_build_object('k', 'h2', 'x', coalesce(place, 'District offices')) x from contract_choices where season = p_season and choice = 'Renew' and reviewed_at is not null and board_date is null group by 1
    union all select coalesce(c.place, 'District offices'), 1, jsonb_build_object('k', 'list', 'x', jsonb_agg(concat_ws(', ', p.full_name, p.title, lower(c.new_type) || ' contract') order by p.full_name)) from contract_choices c join people p on p.id = c.person where c.season = p_season and c.choice = 'Renew' and c.reviewed_at is not null and c.board_date is null group by 1) z;
  select count(*) into n from contract_choices where season = p_season and choice = 'Renew' and reviewed_at is not null and board_date is null;
  return jsonb_build_object('allowed', true, 'title', 'Contract renewals, ' || s.school_year, 'made_at', now(), 'blocks', _paper('h1', 'Contracts to renew for ' || s.school_year) || _paper('p', _n_words(n, 'employee', 'employees') || ' recommended for renewal.') || b, 'foot', 'Prepared by Human Resources.');
end $$;

-- ---------------------------------------------------------------- the screen Human Resources uses
create function _season_fields(s contract_seasons, p_new boolean) returns jsonb language sql stable security definer set search_path = public as $$
  select case when p_new then jsonb_build_array(_gc_f('p_school_year', 'School year the contracts cover', 'text', true, _next_year())) else '[]'::jsonb end || jsonb_build_array(_gc_f('p_recommend_by', 'Recommendations are due', 'date', true, s.recommend_by::text), _gc_f('p_notice_by', 'Last day to give notice of nonrenewal', 'date', false, s.notice_by::text, '{"help":"From your attorney. K12 Stack doesn''t set this day."}'),
    _gc_f('p_sign_by', 'Signed contracts are due', 'date', false, s.sign_by::text), _gc_f('p_resign_free_until', 'Last day to resign without the district''s consent', 'date', false, s.resign_free_until::text, '{"help":"From your attorney. K12 Stack doesn''t set this day."}')) $$;
create function _resignation_rows(p_season contract_seasons) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_agg(_gc_row(jsonb_build_object('id', r.id, 'title', p.full_name, 'detail', concat_ws(' · ', p.title, r.reason, 'Last day ' || _gc_day(r.last_day), 'Sent ' || _gc_day((r.sent_at at time zone _tz())::date)), 'body', r.words, 'status', case when (r.sent_at at time zone _tz())::date > p_season.resign_free_until and _hr_contract(r.person) ->> 'chapter_21' = 'true' then 'After the free day' else 'To answer' end, 'tone', 'warn',
      'facts', jsonb_build_array(jsonb_build_array('Contract', _hr_contract(r.person) ->> 'type'), jsonb_build_array('Last day to resign without consent', _gc_day(p_season.resign_free_until))),
      'actions', case when _hr_at_least(3) and r.person <> current_person_id() then jsonb_build_array(_gc_a('yes', 'Accept it', 'answer_resignation', jsonb_build_object('p_id', r.id, 'p_accept', true), jsonb_build_array(_gc_f('p_last_day', 'Last day', 'date', true, r.last_day::text)), jsonb_build_object('confirm', 'Accept this? Their last day goes on file, final pay is figured and their access ends that evening, or now if that day has passed.', 'done', 'Accepted.')),
        _gc_a('no', 'Don''t accept it', 'answer_resignation', jsonb_build_object('p_id', r.id, 'p_accept', false), jsonb_build_array(_gc_f('p_why', 'Why', 'long', true, null, '{"help":"The employee reads this."}')), '{"done":"Sent back to them.","style":"destructive"}')) end)) order by r.sent_at) from resignations r join people p on p.id = r.person where r.org_id = current_org() and r.status = 'Sent' $$;
-- What the Contracts screen calls the stage. From the recommendation until the contracts go out, everyone reads the same words
-- unless a manager is looking, and nobody reads more than that about their own: who isn't being renewed is a manager's to know.
create function _contract_shown(p_stage text, p_private boolean) returns text language sql immutable set search_path = public as $$
  select case when not p_private and p_stage in ('To review', 'For the Board', 'To send', 'Notice to give', 'Notice given') then 'With a manager' else p_stage end $$;
create function people_contracts_screen(p_args jsonb) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare s contract_seasons; none_ contract_seasons; run boolean := _hr_at_least(3); private_ boolean := _hr_at_least(3) or reads_all(); me uuid := current_person_id(); q text := lower(trim(coalesce(p_args ->> 'q', ''))); st text; cnt jsonb; acts jsonb := '[]'; total int; today date := _gov_today(); res jsonb;
begin
  if not _hr_sees() then return null; end if;
  if p_args ->> 'ref' is not null then select * into s from contract_seasons where id::text = split_part(p_args ->> 'ref', '|', 1) and org_id = current_org(); if s.id is null then return null; end if;
  else select * into s from contract_seasons where org_id = current_org() order by status = 'Open' desc, school_year desc limit 1; end if;
  if run then acts := jsonb_build_array(_gc_a('open', 'Open a season', 'open_contract_season', '{}', _season_fields(none_, true), '{"intro":"This lists everyone whose contract runs out, and asks each supervisor who to renew.","done":"{say}"}')); end if;
  res := case when private_ then _resignation_rows(s) end;
  if s.id is null then return jsonb_build_object('intro', 'Contract renewals once a year, and resignations as they come.', 'actions', acts, 'private', true, 'empty', 'No contract season yet.', 'sections', case when res is null then '[]'::jsonb else jsonb_build_array(_gc_sec('Resignations to answer', res)) end); end if;
  select coalesce(jsonb_object_agg(z.stage, z.n), '{}'), coalesce(sum(z.n), 0) into cnt, total from (select _contract_shown(_contract_stage(c), private_ and c.person <> me) stage, count(*) n from contract_choices c where c.season = s.id group by 1) z;
  st := nullif(split_part(coalesce(p_args ->> 'ref', ''), '|', 2), '');
  if st is null and q = '' then st := (select x from unnest(array['Notice to give', 'To review', 'For the Board', 'To send', 'Waiting for a signature', 'To recommend', 'With a manager', 'Turned down', 'Signed', 'Notice given']) with ordinality z(x, o) where cnt ? x order by o limit 1); end if;
  if st in ('Notice to give', 'Notice given') and not private_ then return null; end if;
  if s.status = 'Open' and run then acts := case when cnt ? 'To review' then jsonb_build_array(_gc_a('review', 'Agree with every renewal', 'review_contracts', jsonb_build_object('p_season', s.id), '[]', '{"confirm":"Agree with every renewal that is waiting? Anyone not being renewed stays on the list to read one at a time.","done":"{say}","style":"primary"}')) else '[]'::jsonb end
      || case when cnt ? 'For the Board' then jsonb_build_array(_gc_print('Print the Board''s list', 'contract_board_paper', jsonb_build_object('p_season', s.id)), _gc_a('board', 'Record the Board''s action', 'record_contract_board', jsonb_build_object('p_season', s.id), jsonb_build_array(_gc_f('p_choice', 'On', 'choice', true, 'Renew', '{"options":[{"value":"Renew","label":"The renewals"},{"value":"Do not renew","label":"The nonrenewals"}]}'), _gc_f('p_date', 'Day', 'date', true), _gc_f('p_action', 'Agenda item', 'text', true)), '{"done":"{say}"}')) else '[]'::jsonb end
      || case when cnt ? 'To send' then jsonb_build_array(_gc_a('send', 'Send the contracts', 'send_contracts', jsonb_build_object('p_season', s.id), '[]', jsonb_build_object('confirm', format('Send %s? Each person finds theirs on their own screen.', _n_words((cnt ->> 'To send')::int, 'contract', 'contracts')), 'done', '{say}', 'style', 'primary'))) else '[]'::jsonb end
      || jsonb_build_array(_gc_a('words', 'Words of a contract', 'save_contract_words', jsonb_build_object('p_season', s.id), jsonb_build_array(_gc_f('p_type', 'Kind', 'choice', true, null, jsonb_build_object('options', _gc_words(array['Probationary', 'Term', 'Continuing', 'Non-Chapter 21']))), _gc_f('p_words', 'The words', 'long', false, null, '{"help":"Your attorney''s words. {name}, {position}, {place}, {year}, {starts}, {ends} and {district} are filled in for each person."}')), '{"done":"Saved."}'),
           _gc_a('days', 'Change the days', 'change_contract_season', jsonb_build_object('p_season', s.id), _season_fields(s, false), '{"done":"{say}"}'), _gc_a('close', 'Close the season', 'close_contract_season', jsonb_build_object('p_season', s.id), '[]', '{"confirm":"Close this season? Nothing on it can change after that.","done":"Closed."}')) || acts; end if;
  return jsonb_build_object('intro', 'Who is renewed for next year, from each supervisor''s recommendation to the signed contract.', 'private', true, 'pick', jsonb_build_object('label', 'Season', 'ref', s.id, 'options', (select jsonb_agg(jsonb_build_object('value', id, 'label', school_year || case when status = 'Closed' then ' (closed)' else '' end) order by school_year desc) from contract_seasons where org_id = current_org())),
    'search', jsonb_build_object('prompt', 'Find someone in this season', 'q', p_args ->> 'q'), 'actions', acts,
    'note', nullif(concat_ws(' ', case when s.notice_by is null then 'No last day for nonrenewal notices has been entered. Ask your attorney for it.' when cnt ? 'Notice to give' and private_ then format('Notices are due by %s.', _gc_day(s.notice_by)) end, case when not hr_setting_bool('hr_contracts_signed_here', false) then 'Contracts are signed on paper. A manager can turn on signing here in Settings.' end), ''),
    'tiles', (select jsonb_agg(_gc_tile(x, _sc_int((cnt ->> x)::int), case when x = 'Notice to give' then case when s.notice_by < today + 14 then 'bad' else 'warn' end when x = 'To recommend' and s.recommend_by < today then 'warn' when x = 'Waiting for a signature' and s.sign_by < today then 'warn' when x = 'Turned down' then 'warn' end,
        case x when 'To recommend' then 'Due ' || _gc_day(s.recommend_by) when 'Waiting for a signature' then 'Due ' || _gc_day(s.sign_by) when 'Notice to give' then 'By ' || _gc_day(s.notice_by) end, jsonb_build_object('screen', 'Contracts', 'ref', s.id || '|' || x)) order by o)
      from unnest(array['To recommend', 'To review', 'For the Board', 'To send', 'With a manager', 'Waiting for a signature', 'Signed', 'Turned down', 'Notice to give', 'Notice given']) with ordinality z(x, o) where cnt ? x),
    'sections', case when res is not null then jsonb_build_array(_gc_sec('Resignations to answer', res)) else '[]'::jsonb end || jsonb_build_array(_gc_sec(case when q <> '' then 'People who match' else coalesce(st, 'People') end, (select jsonb_agg(_gc_row(jsonb_build_object('id', c.id, 'title', c.full_name, 'detail', concat_ws(' · ', c.job, c.place, c.old_type, 'Ends ' || _gc_day(c.old_ends)),
          'status', case when c.stage <> 'With a manager' and c.choice = 'Do not renew' and c.board_date is null then 'Not renewing' when q <> '' then c.stage when c.stage <> 'With a manager' and c.new_type is distinct from c.old_type and c.choice = 'Renew' then 'To ' || lower(c.new_type) end, 'tone', case when c.stage <> 'With a manager' and c.choice = 'Do not renew' then 'bad' end,
          'facts', jsonb_build_array(jsonb_build_array('Supervisor', _time_name(c.supervisor))) || case when c.stage = 'With a manager' then '[]'::jsonb else jsonb_build_array(jsonb_build_array('Recommended by', concat_ws(', ', _time_name(c.chosen_by), _gc_day((c.chosen_at at time zone _tz())::date))), jsonb_build_array('Why', case when private_ and c.person <> me then c.reason end), jsonb_build_array('Reviewed by', _time_name(c.reviewed_by)),
            jsonb_build_array('Board', concat_ws(', ', _gc_day(c.board_date), c.board_action)), jsonb_build_array('New contract', case when c.choice = 'Renew' then concat_ws(', ', c.new_type, _gc_day(c.starts) || coalesce(' to ' || _gc_day(c.ends), '')) end), jsonb_build_array('Signed', concat_ws(', ', _gc_when(c.signed_at), c.signed_how)), jsonb_build_array('Turned down', concat_ws(': ', _gc_when(c.declined_at), c.declined_why)), jsonb_build_array('Notice', concat_ws(', ', _gc_day(c.notice_on), c.notice_how)), jsonb_build_array('Notice changed', case when c.notice_was <> '[]' then _n_words(jsonb_array_length(c.notice_was), 'time', 'times') || ', first recorded as ' || _gc_day((c.notice_was -> 0 ->> 'on')::date) end)) end,
          'actions', case when run and s.status = 'Open' and c.person <> me then case c.stage
            when 'To recommend' then jsonb_build_array(_gc_a('rec', 'Recommend for them', 'recommend_contract', jsonb_build_object('p_id', c.id), _recommend_fields(c.old_type), '{"done":"Saved."}'))
            when 'To review' then case when c.chosen_by is distinct from me then jsonb_build_array(_gc_a('ok', 'Agree', 'review_contracts', jsonb_build_object('p_id', c.id), '[]', '{"done":"Ready for the Board."}')) else '[]'::jsonb end || jsonb_build_array(_gc_a('back', 'Send it back', 'review_contracts', jsonb_build_object('p_id', c.id), jsonb_build_array(_gc_f('p_back', 'What to change', 'text', true)), '{"done":"Sent back to the supervisor."}'))
            when 'Waiting for a signature' then jsonb_build_array(_gc_a('paper', 'They signed on paper', 'record_paper_contract', jsonb_build_object('p_id', c.id), jsonb_build_array(_gc_f('p_on', 'Day they signed', 'date', true)), '{"done":"Saved."}'), _gc_print('Print it', 'contract_paper', jsonb_build_object('p_id', c.id)))
            when 'Turned down' then jsonb_build_array(_gc_a('paper', 'They signed after all', 'record_paper_contract', jsonb_build_object('p_id', c.id), jsonb_build_array(_gc_f('p_on', 'Day they signed', 'date', true)), '{"done":"Saved."}'))
            when 'Signed' then jsonb_build_array(_gc_print('Print it', 'contract_paper', jsonb_build_object('p_id', c.id)))
            when 'Notice to give' then jsonb_build_array(_gc_a('notice', 'Record the notice', 'record_contract_notice', jsonb_build_object('p_id', c.id), jsonb_build_array(_gc_f('p_on', 'Day it was given', 'date', true), _gc_f('p_how', 'How', 'text', true, null, '{"help":"Like by hand, with a witness."}')), '{"done":"{say}"}'))
            when 'Notice given' then jsonb_build_array(_gc_a('fix', 'Correct the notice', 'record_contract_notice', jsonb_build_object('p_id', c.id), jsonb_build_array(_gc_f('p_on', 'Day it was given', 'date', true, c.notice_on::text), _gc_f('p_how', 'How', 'text', true, c.notice_how), _gc_f('p_why', 'Why it changes', 'text', true)), '{"done":"{say}"}')) || case when c.leaving is null then jsonb_build_array(_gc_a('leave', 'Record their last day', 'record_departure_notice', jsonb_build_object('p_person', c.person, 'p_notice_date', c.notice_on, 'p_reason', 'Non-renewal'), jsonb_build_array(_gc_f('p_last_day', 'Last day worked', 'date', true, c.old_ends::text)), '{"done":"Saved. Their access ends that evening."}')) else '[]'::jsonb end end end)) order by c.full_name)
        from (select x.*, p.full_name, p.title job, h.last_day leaving, _contract_shown(_contract_stage(x), private_ and x.person <> me) stage from contract_choices x join people p on p.id = x.person left join hr_employees h on h.person = x.person where x.season = s.id and case when q <> '' then lower(p.full_name) like '%' || replace(replace(replace(q, '\', '\\'), '%', '\%'), '_', '\_') || '%' or lower(p.employee_id) = q else _contract_shown(_contract_stage(x), private_ and x.person <> me) = st end order by p.full_name limit 100) c),
      case when q <> '' then 'Nobody in this season matches.' when total = 0 then 'No contract runs out before then.' else 'Nobody here now.' end, jsonb_build_object('footer', case when q = '' and (cnt ->> st)::int > 100 then format('The first 100 of %s. Search for anyone else.', _sc_int((cnt ->> st)::int)) end))));
end $$;
create function _recommend_fields(p_type text) returns jsonb language sql immutable set search_path = public as $$
  select jsonb_build_array(_gc_f('p_choice', 'For next year', 'choice', true, 'Renew', '{"options":[{"value":"Renew","label":"Renew"},{"value":"Do not renew","label":"Don''t renew"}]}'), _gc_f('p_new_type', 'Kind of contract', 'choice', false, p_type, jsonb_build_object('options', _gc_words(array['Probationary', 'Term', 'Continuing', 'Non-Chapter 21']), 'when', '{"field":"p_choice","is":"Renew"}'::jsonb)),
    _gc_f('p_reason', 'Why', 'long', false, null, '{"help":"Needed when you don''t renew. Only Human Resources managers read it."}')) $$;
select _register_provider('screen', 'people.contracts', 'people', 'people_contracts_screen(jsonb)', 'hr/Contracts');
revoke all on function _contract_stage(contract_choices), _contract_shown(text, boolean), _resignation_ends(), _season_run(uuid), _season_fill(uuid), _contract_text(text, contract_choices, text), _contract_signed(uuid, text, text, timestamptz), _season_fields(contract_seasons, boolean), _resignation_rows(contract_seasons), _recommend_fields(text), people_contracts_screen(jsonb) from public, anon, authenticated;
select _hand_functions_to_app();
