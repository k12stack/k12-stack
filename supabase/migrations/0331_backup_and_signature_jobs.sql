-- 0331: two scheduled jobs that failed on the hosted database (found 2026-12-22 on the demo project).
--
-- 1. District backups (0289). The hourly run lists the active districts as the service role, and Supabase does not
--    grant the service role new tables by default, so it stopped at "permission denied for table organizations".
--    This grants it reading two columns of that one table, as 0205 does for sig_envelopes. Every other step of a
--    backup is a server function that works inside one district.
--
-- 2. Signature reminders and expiry (0204). _sig_sweep runs as the database owner, who sees every district's rows,
--    and it goes through the districts one at a time without naming the district in its two lists. With papers waiting in
--    more than one district it asked for a reminder on another district's signer. _sig_notify works inside one
--    district, found no such signer, and the whole hourly run was undone: no reminders and no expiry anywhere, since
--    Dec 12 on the demo project. Each list now names the district it is working for.
--    A sample paper (sig_envelopes.sample, made-up people in the demo) is left alone: it has nobody to remind, and
--    the demo keeps it open so each new private copy shows a paper waiting to be signed.

grant select (id, status) on organizations to service_role;

create or replace function _sig_sweep() returns int language plpgsql set search_path = public as $$
declare o record; e record; r record; n int := 0;
begin
  for o in select distinct org_id from sig_envelopes where status = 'Sent' and not sample loop
    perform set_config('k12.org', o.org_id::text, true);
    for e in select * from sig_envelopes where org_id = o.org_id and status = 'Sent' and not sample and expires_at < now() loop
      update sig_envelopes set status = 'Expired', closed_at = now(), close_reason = 'No one signed before the link expired.' where id = e.id;
      perform _sig_log(e.id, 'expired', 'The signing deadline passed.', null, 'K12 Stack');
      perform _publish('core.signature.expired', jsonb_build_object('envelope', e.id, 'title', e.title,
        'source', jsonb_build_object('stack', e.source_stack, 'kind', e.source_kind, 'id', e.source_id, 'ref', e.source_ref)), null);
      n := n + 1;
    end loop;
    for r in select x.id from sig_recipients x join sig_envelopes v on v.id = x.envelope
              where v.org_id = o.org_id and v.status = 'Sent' and not v.sample and v.reminder_days > 0 and x.role = 'Signer'
                and x.status in ('Notified', 'Viewed') and x.notified_at < now() - make_interval(days => v.reminder_days) loop
      perform _sig_notify(r.id, true); n := n + 1;
    end loop;
  end loop;
  perform set_config('k12.org', '', true);
  return n;
end $$;
revoke all on function _sig_sweep() from public, anon, authenticated;
