-- Applied to the dev project on 2026-11-28 as migration 20261128224208_demo_weekly_cleanup.

-- Weekly cleanup of the public demo: expired visitor sandboxes and the anonymous logins behind them.
-- Lives in a schema the API doesn't expose, owned by postgres, run only by pg_cron.
create schema if not exists ops;
revoke all on schema ops from public, anon, authenticated;

create table if not exists ops.cleanup_runs (
  id bigserial primary key,
  ran_at timestamptz not null default now(),
  sandboxes_removed int not null default 0,
  logins_removed int not null default 0,
  logins_skipped int not null default 0,
  note text
);
revoke all on ops.cleanup_runs from public, anon, authenticated;

create or replace function ops.purge_demo() returns jsonb
language plpgsql security definer set search_path = public, pg_temp as $$
declare o uuid; u uuid; n_org int := 0; n_user int := 0; n_skip int := 0;
begin
  -- 1. Sandboxes past their 7-day life (start_demo sets expires_at). Only kind = 'sandbox'; never a district or the demo template.
  for o in select id from organizations where kind = 'sandbox' and expires_at < now() loop
    begin
      perform set_config('k12.purging', o::text, true);
      delete from organizations where id = o and kind = 'sandbox';
      n_org := n_org + 1;
    exception when others then
      n_skip := n_skip + 1;
    end;
  end loop;
  perform set_config('k12.purging', '', true);

  -- 2. Anonymous logins older than 7 days with no live sandbox and no tie to a real district.
  for u in
    select au.id from auth.users au
     where au.is_anonymous and au.created_at < now() - interval '7 days'
       and not exists (select 1 from org_members m join organizations g on g.id = m.org_id
                        where m.auth_user_id = au.id and (g.kind <> 'sandbox' or g.expires_at >= now()))
       and not exists (select 1 from people p join organizations g on g.id = p.org_id
                        where p.auth_user_id = au.id and g.kind not in ('sandbox', 'demo'))
  loop
    begin
      delete from org_members where auth_user_id = u;
      delete from user_org where auth_user_id = u;
      delete from auth.users where id = u;
      n_user := n_user + 1;
    exception when others then
      n_skip := n_skip + 1;
    end;
  end loop;

  insert into ops.cleanup_runs (sandboxes_removed, logins_removed, logins_skipped)
  values (n_org, n_user, n_skip);
  delete from ops.cleanup_runs where ran_at < now() - interval '1 year';
  return jsonb_build_object('sandboxes_removed', n_org, 'logins_removed', n_user, 'skipped', n_skip);
end $$;
revoke all on function ops.purge_demo() from public, anon, authenticated;

-- Sundays at 3:17 a.m. Central (09:17 UTC)
select cron.unschedule(jobid) from cron.job where jobname = 'demo-weekly-cleanup';
select cron.schedule('demo-weekly-cleanup', '17 9 * * 0', 'select ops.purge_demo()');
