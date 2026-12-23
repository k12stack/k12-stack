-- 0384: a signed thank-you (docs/design/goal-dashboards.md, How it encourages).
-- A leader thanks one person on their own team for one thing they did. It shows on that person's Dashboard with the
-- leader's name. It is a note from a person, so nothing sends one by itself, nobody else reads it, nothing counts who
-- gets them, and it carries no rating. One a day from the same leader to the same person.
create table thank_yous (
  id      uuid primary key default gen_random_uuid(),
  person  uuid not null references people(id) on delete cascade,      -- who is thanked
  sender  uuid not null references people(id) on delete cascade,
  about   text not null check (length(trim(about)) between 10 and 280),
  sent_at timestamptz not null default now()
);
select _org_table('thank_yous');
create index thank_yous_person on thank_yous (org_id, person, sent_at desc);
revoke all on thank_yous from anon, authenticated;

insert into notification_topics (topic, module, label, required, default_channels, subject, body, link) values
  ('core.thanks', 'core', 'A thank-you from your supervisor', false, '{inapp}', '{sender} thanked you', '{about}', null)
on conflict (topic) do nothing;

-- A leader's own team: everyone who reports to them, and everyone below them in a department or campus they lead.
create or replace function _my_team() returns uuid[] language sql stable security definer set search_path = public as $$
  with me as materialized (select a.department_id as dept, max(role_rank(r.base)) as rank from role_assignments a join roles r on r.name = a.role
                            where a.person_id = current_person_id() and assignment_active(a) group by a.department_id having max(role_rank(r.base)) >= role_rank('Manager'))
  select array(select unnest(_hr8_reports()) union
               select a.person_id from me join role_assignments a on a.department_id = me.dept join roles r on r.name = a.role
                where assignment_active(a) and a.person_id <> current_person_id() group by a.person_id, me.rank having max(role_rank(r.base)) < me.rank)
$$;

-- The person's own thank-yous from the last 90 days, and the people they may thank.
create or replace function my_thanks() returns jsonb language sql stable security definer set search_path = public as $$
  with me as (select p.id from people p where p.id = current_person_id() and p.active and p.level between 1 and 5)
  select case when not exists (select 1 from me) then jsonb_build_object('allowed', false, 'reason', 'Sign in with your own staff account.') else jsonb_build_object('allowed', true,
    'received', (select coalesce(jsonb_agg(jsonb_build_object('id', x.id, 'from', x.full_name, 'title', x.title, 'about', x.about, 'on', (x.sent_at at time zone _tz())::date) order by x.sent_at desc), '[]')
                   from (select t.id, t.about, t.sent_at, s.full_name, s.title from me, thank_yous t join people s on s.id = t.sender
                          where t.person = me.id and t.sent_at > now() - interval '90 days' order by t.sent_at desc limit 12) x),
    'people', (select coalesce(jsonb_agg(jsonb_build_object('id', p.id, 'name', p.full_name, 'title', p.title) order by p.full_name), '[]') from people p where p.active and p.id = any (_my_team()))) end
$$;

create or replace function send_thanks(p_person uuid, p_about text) returns jsonb language plpgsql security definer set search_path = public as $$
declare me people; words text := trim(regexp_replace(coalesce(p_about, ''), '\s+', ' ', 'g'));
begin
  select * into me from people where id = current_person_id() and active and level between 1 and 5;
  if me.id is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in with your own staff account.'); end if;
  if p_person is null or not p_person = any (_my_team()) or not exists (select 1 from people where id = p_person and active) then
    return refuse('core.thanks.send', 'You can thank the people on the team you lead.', p_person::text);
  end if;
  if length(words) < 10 then return jsonb_build_object('allowed', false, 'reason', 'Say what they did, in a sentence.'); end if;
  if length(words) > 280 then return jsonb_build_object('allowed', false, 'reason', 'Keep it to 280 letters.'); end if;
  if exists (select 1 from thank_yous where person = p_person and sender = me.id and (sent_at at time zone _tz())::date = (now() at time zone _tz())::date) then
    return jsonb_build_object('allowed', false, 'reason', 'You already thanked them today.');
  end if;
  insert into thank_yous (person, sender, about) values (p_person, me.id, words);
  perform notify(p_person, 'core.thanks', jsonb_build_object('sender', me.full_name, 'about', words));
  -- who and when, never the words
  perform write_audit('core.thanks.send', 'Allowed', p_person::text);
  return jsonb_build_object('allowed', true);
end $$;

revoke all on function _my_team() from public, anon, authenticated;
revoke execute on function my_thanks(), send_thanks(uuid, text) from public, anon;
grant execute on function my_thanks(), send_thanks(uuid, text) to authenticated;
select _hand_functions_to_app();
