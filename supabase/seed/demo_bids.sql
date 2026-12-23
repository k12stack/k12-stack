-- Demo district: sealed bids sent electronically (migration 0481). Every firm, name, figure and file is made up.
-- Synthetic only; never run in a real district. Run after demo_business_screens.sql, demo_sites.sql and demo_areas.sql.
--   * Stadium lighting is out for bid: a package, an addendum, one question answered and one waiting, two sealed bids nobody can read.
--   * A roof repair is past its deadline and waits for two people: pur_buyer starts the opening, pur_manager opens.
--   * Playground shade is open: four bids, lowest first, one firm not yet matched to a vendor.
--   * Electronic bids are on here, with sample terms. A visitor's own copy opens the bid page as the first firm.
-- Safe to run again: it stops when it has already run.
create or replace function pg_temp.db_act(p_persona text) returns void language sql as $$ update demo_sessions set persona = p_persona where auth_user_id = 'd0000000-0000-0000-0000-0000000000fb' $$;
create or replace function pg_temp.db_ok(j jsonb, what text) returns jsonb language plpgsql as $$
begin
  if j is null or (j ->> 'allowed') = 'false' then raise exception 'Demo seed step refused: % (%)', what, coalesce(j ->> 'reason', 'no result'); end if;
  return j;
end $$;
do $seed$
declare t uuid := 'a0000000-0000-0000-0000-000000000001'; uid constant uuid := 'd0000000-0000-0000-0000-0000000000fb'; td date; tm text; x record; f uuid; e uuid; doc uuid; doc2 uuid; q uuid; buyer uuid;
begin
  perform set_config('k12.org', t::text, true);
  if not exists (select 1 from pg_tables where tablename = 'bid_postings') then return; end if;
  if exists (select 1 from bid_postings where org_id = t) then raise notice 'Sealed bids demo already loaded; skipping.'; return; end if;
  if not exists (select 1 from demo_personas where key = 'pur_manager') or not exists (select 1 from solicitations where org_id = t and id = 'SOL-DEMO-1') then raise notice 'Load demo_business_screens.sql first; skipping the sealed bids demo.'; return; end if;
  td := _gov_today(); tm := _tz(); select person into buyer from demo_personas where key = 'pur_buyer';
  insert into auth.users (id, is_anonymous) values (uid, true) on conflict do nothing;
  perform set_config('request.jwt.claims', json_build_object('sub', uid, 'role', 'authenticated', 'is_anonymous', true)::text, true);
  insert into demo_sessions (auth_user_id, persona) values (uid, 'pur_manager') on conflict (auth_user_id) do update set persona = excluded.persona;
  update settings set value = 'true' where org_id = t and key = 'electronic_bids';
  update settings set value = to_jsonb('Sample terms, for the demo only. A real district writes its own with its attorney. Your bid is sealed when this page gives you a receipt number. The district''s clock decides what is late. The person you name must be able to bind your firm.'::text) where org_id = t and key = 'bidder_terms';

  insert into solicitations (org_id, id, title, method, estimate, status, first_notice_on, second_notice_on, due_at, created_by, created_at, note) values
    (t, 'SOL-DEMO-2', 'Stadium lighting at Founders High (demo)', 'Invitation for bids', 420000, 'Open', td - 12, td - 5, ((td + 11)::timestamp + time '14:00') at time zone tm, buyer, now() - interval '13 days', 'Made up for the demo.'),
    (t, 'SOL-DEMO-3', 'Roof repair at Riverbend Elementary (demo)', 'Invitation for bids', 185000, 'Open', td - 30, td - 23, ((td + 1)::timestamp + time '14:00') at time zone tm, buyer, now() - interval '31 days', 'Made up for the demo.'),
    (t, 'SOL-DEMO-4', 'Playground shade at three campuses (demo)', 'Invitation for bids', 96000, 'Open', td - 44, td - 37, ((td + 1)::timestamp + time '14:00') at time zone tm, buyer, now() - interval '45 days', 'Made up for the demo.');
  for x in select * from (values ('SOL-DEMO-2', 'New LED lights on the four existing poles at the stadium, with controls and one year of service.', E'The bid form with one total amount.\nA bid bond.\nThree stadium jobs you finished in the last five years.'),
      ('SOL-DEMO-3', 'Repair the low roof over the library and replace the flashing on the north wall.', E'The bid form with one total amount.\nYour roof warranty.\nThe name of your foreman.'),
      ('SOL-DEMO-4', 'Fabric shade over the playgrounds at three elementary campuses, with footings.', E'The bid form with one total amount.\nThe fabric maker''s warranty.\nDays from order to finish.')) z(id, summary, send) loop
    perform pg_temp.db_ok(post_bid(x.id, x.summary, x.send, null, case when x.id = 'SOL-DEMO-2' then ((td + 6)::timestamp + time '17:00') at time zone tm end), 'post ' || x.id);
  end loop;

  insert into documents (org_id, title, kind, sha256, storage_path) values (t, 'Stadium lighting, electrical plan (demo)', 'bid_package', encode(sha256('k12stack sample bid package lighting'), 'hex'), 'sample/e-101.pdf') returning id into doc;
  insert into documents (org_id, title, kind, sha256, storage_path) values (t, 'Site plan (demo)', 'bid_package', encode(sha256('k12stack sample bid package site'), 'hex'), 'sample/c-100.pdf') returning id into doc2;
  perform pg_temp.db_ok(add_bid_file('SOL-DEMO-2', doc, 'Bid form and electrical plan'), 'package');
  perform pg_temp.db_ok(add_bid_file('SOL-DEMO-3', doc2, 'Bid form and site plan'), 'package'); perform pg_temp.db_ok(add_bid_file('SOL-DEMO-4', doc2, 'Bid form and site plan'), 'package');

  -- ---------- The firms. The first one is who a visitor becomes on the bid page ----------
  for x in select * from (values ('Brightline Electrical (demo)', 'Dana Whitlock (demo)', 'bids@brightline.example', 'V-BRIGHT', 40), ('Gulf Coast Builders (demo)', 'Marisol Trent (demo)', 'bids@gulfcoastbuilders.example', 'V-BUILDCO', 39), ('Prairie Roofing (demo)', 'Lee Abbott (demo)', 'bids@prairieroofing.example', 'V-ROOF', 38),
      ('Canopy Works (demo)', 'Ines Calder (demo)', 'bids@canopyworks.example', null, 37), ('Pecan Field Lighting (demo)', 'Theo Marsh (demo)', 'bids@pecanfield.example', null, 36)) z(firm, contact, email, vend, ago) loop
    insert into bid_firms (org_id, firm, contact, email, phone, terms_hash, terms_at, vendor, created_at) values (t, x.firm, x.contact, x.email, '555-0100', _bids_hash(), now() - make_interval(days => x.ago), (select id from records where org_id = t and kind = 'vendor' and key = x.vend), now() - make_interval(days => x.ago));
  end loop;
  insert into bid_downloads (org_id, solicitation, firm, file, at) select t, b.solicitation, f2.id, b.id, now() - interval '4 days' from bid_files b join bid_firms f2 on f2.org_id = t where b.org_id = t
    and case b.solicitation when 'SOL-DEMO-2' then f2.email ~ 'brightline|gulf|pecan' when 'SOL-DEMO-3' then f2.email ~ 'gulf|prairie|canopy' else f2.email !~ 'pecan' end;
  -- ---------- What they sent. Nothing here is on any screen before the opening ----------
  for x in select * from (values ('SOL-DEMO-2', 'pecan', 398400, 'Lights ship in ten weeks.', 'T7Q2M4XK9A', 2), ('SOL-DEMO-2', 'gulf', 411250, null, 'R4H8V1PZ6C', 1), ('SOL-DEMO-3', 'prairie', 171900, 'Two-year labor warranty.', 'K9D3W7NB2F', 3), ('SOL-DEMO-3', 'gulf', 188600, null, 'B6Y1J5GQ8L', 2), ('SOL-DEMO-3', 'canopy', 179250, null, 'M2S7C4RT3E', 2),
      ('SOL-DEMO-4', 'canopy', 88750, 'Fabric is guaranteed for ten years.', 'H8F2N6VD1W', 4), ('SOL-DEMO-4', 'gulf', 94300, null, 'P5K9X3BL7J', 4), ('SOL-DEMO-4', 'bright', 101875, null, 'Z1G4T8MC5Q', 3), ('SOL-DEMO-4', 'prairie', 97600, 'Ninety days from order to finish.', 'W3R6Y2HJ9S', 3)) z(sol, who, amt, note, rec, ago) loop
    select id into f from bid_firms where org_id = t and email like 'bids@' || x.who || '%';
    insert into bid_envelopes (org_id, solicitation, firm, status, started_at, sent_at, receipt) values (t, x.sol, f, 'Sealed', now() - make_interval(days => x.ago, hours => 2), now() - make_interval(days => x.ago), x.rec) returning id into e;
    insert into bid_sealed (org_id, envelope, amount, note, signer) select t, e, x.amt, x.note, contact from bid_firms where id = f;
    insert into bid_sealed_files (org_id, envelope, path, title) values (t, e, 'sample/sample-quote.pdf', 'Bid form');
  end loop;

  -- ---------- Stadium lighting: a question answered, one waiting, and an addendum ----------
  insert into bid_questions (org_id, solicitation, firm, question, asked_at) select t, 'SOL-DEMO-2', id, 'Do the existing poles need a new footing?', now() - interval '3 days' from bid_firms where org_id = t and email like 'bids@pecan%' returning id into q;
  perform pg_temp.db_ok(answer_bid_question(q, 'No. An engineer checked them in October. The letter is in the addendum.'), 'answer');
  insert into bid_questions (org_id, solicitation, firm, question, asked_at) select t, 'SOL-DEMO-2', id, 'Can the work start before the last home game?', now() - interval '5 hours' from bid_firms where org_id = t and email like 'bids@bright%';
  perform pg_temp.db_ok(add_bid_file('SOL-DEMO-2', doc2, 'Addendum 1, pole footings'), 'addendum');
  insert into bid_downloads (org_id, solicitation, firm, file, at) select t, b.solicitation, f2.id, b.id, now() - interval '1 hour' from bid_files b join bid_firms f2 on f2.org_id = t and f2.email ~ 'gulf|pecan' where b.org_id = t and b.kind = 'Addendum';

  -- ---------- Two deadlines pass; the shade bids are opened by two people ----------
  update solicitations set due_at = ((td - 1)::timestamp + time '14:00') at time zone tm where org_id = t and id in ('SOL-DEMO-3', 'SOL-DEMO-4');
  update bid_envelopes set sent_at = least(sent_at, ((td - 1)::timestamp + time '10:00') at time zone tm) where org_id = t and solicitation in ('SOL-DEMO-3', 'SOL-DEMO-4');
  perform pg_temp.db_act('pur_buyer'); perform pg_temp.db_ok(start_bid_opening('SOL-DEMO-4'), 'start');
  perform pg_temp.db_act('pur_manager'); perform pg_temp.db_ok(open_bids('SOL-DEMO-4'), 'open');
  delete from email_outbox where org_id = t and kind = 'bid_notice';
  delete from demo_sessions where auth_user_id = uid; delete from auth.users where id = uid;
  raise notice 'Sealed bids demo loaded.';
end $seed$;
