-- 0463: Where the job site shows: on the website's Projects menu and on the phone (the gap plan of 2026-12-22, merge 3).
insert into app_menu_screens (stack, screen, needs) values
  ('projects', 'Daily reports', array['part:staff']::text[]),
  ('projects', 'Site items', array['part:staff']::text[]),
  ('projects', 'Drawings', array['part:staff']::text[]),
  ('projects', 'Site meetings', array['part:staff']::text[]),
  ('projects', 'Materials', array['part:staff']::text[]),
  ('projects', 'Contractors', array['part:staff']::text[]);
select _register_app_screen('projects', 'Daily reports', 'Projects', 'Daily reports', 'sun.max', '_app_menu_may(text,text)', 51);
select _register_app_screen('projects', 'Site items', 'Projects', 'Site items', 'checklist', '_app_menu_may(text,text)', 52);
select _register_app_screen('projects', 'Drawings', 'Projects', 'Drawings', 'ruler', '_app_menu_may(text,text)', 53);
select _register_app_screen('projects', 'Site meetings', 'Projects', 'Site meetings', 'person.2.wave.2', '_app_menu_may(text,text)', 54);
select _register_app_screen('projects', 'Materials', 'Projects', 'Materials', 'shippingbox', '_app_menu_may(text,text)', 55);
select _register_app_screen('projects', 'Contractors', 'Projects', 'Contractors', 'person.badge.key', '_app_menu_may(text,text)', 56);

create function capital_site_answer(p_args jsonb) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare op text := p_args ->> 'op'; can boolean := _answer_staff() and (_app_menu_may('projects', 'Site items') or reads_all()); n int; late int; chk int; s text;
begin
  if op = 'describe' then return jsonb_build_object('title', 'What is open on our job sites', 'app', 'projects', 'can', can, 'private', false,
    'say', jsonb_build_array('punch list', 'punch items', 'site items', 'what is open on the job site', 'open punch items', 'late punch items', 'job site issues'), 'facts', '[]'::jsonb); end if;
  if not can then return null; end if;
  if op = 'choices' then return '[]'::jsonb; elsif op <> 'answer' then return null; end if;
  select count(*) filter (where status = 'Open'), count(*) filter (where status = 'Open' and due_on < _gov_today()), count(*) filter (where status = 'Fixed') into n, late, chk from field_items where org_id = current_org();
  s := case when n + chk = 0 then 'Nothing is open on your job sites.' else format('%s open, %s late and %s waiting for a check.', _n_words(n, 'site item is', 'site items are'), late, chk) end;
  return jsonb_build_object('facts', '{}'::jsonb, 'missing', '[]'::jsonb, 'private', false, 'count', n, 'link', '#/projects/site-items', 'say', s, 'quiet', s,
    'rows', (select coalesce(jsonb_agg(jsonb_build_object('label', z.name, 'value', z.n::text, 'detail', format('%s late, %s to check', z.late, z.chk), 'tone', case when z.late > 0 then 'bad' else '' end) order by z.n desc), '[]') from (select p.name, count(*) filter (where i.status = 'Open') n, count(*) filter (where i.status = 'Open' and i.due_on < _gov_today()) late, count(*) filter (where i.status = 'Fixed') chk from field_items i join capital_projects p on p.id = i.project where i.org_id = current_org() and i.status in ('Open', 'Fixed') group by p.name) z));
end $$;
select _register_provider('answer', 'capital.site_items', 'capital', 'capital_site_answer(jsonb)', 'What is open on our job sites');
revoke execute on function capital_site_answer(jsonb) from public, anon, authenticated;
select _hand_functions_to_app();
