-- The demo's class lists and grades (0690). There is no student system behind it and the link stays off: one file of averages the Demo Teacher
-- made last grading period, so the screen shows what a changed grade and one never sent look like. Made up. Loading it again changes nothing.
do $$
declare t uuid := (select id from organizations where kind = 'demo' order by created_at limit 1); c uuid; p uuid; me uuid; g uuid;
begin
  if t is null then return; end if;
  perform set_config('k12.org', t::text, true);
  select k.id, s.person into c, me from classes k join class_staff s on s.class = k.id and s.role = 'teacher' where k.org_id = t and k.name = 'Math, Grade 3 (period 1)' and k.status = 'active' order by s.person limit 1;
  select x.id into p from _class_periods(c) x where x.ends_on < current_date and exists (select 1 from _send_lines(c, x.id) l where l.average is not null) order by x.starts_on desc limit 1;
  if c is null or p is null or exists (select 1 from grade_sends where class = c) then return; end if;
  insert into grade_sends (class, period, way, status, destination, sent_by, asked_at, finished_at) values (c, p, 'file', 'File made', 'the student system', me, now() - interval '5 days', now() - interval '5 days') returning id into g;
  -- One average has changed since, and one student had none that day
  insert into grade_send_rows (send, student, item, score, letter, status)
  select g, l.student, 'average', case when l.o = 2 then l.average - 4 else l.average end, _letter(case when l.o = 2 then l.average - 4 else l.average end), 'In the file'
    from (select z.*, row_number() over (order by z.name) o from _send_lines(c, p) z where z.average is not null) l where l.o <> 1;
end $$;
