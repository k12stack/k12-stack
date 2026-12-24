-- 0731: the shared demo keeps nobody's personal details, sends nothing, and holds nobody's keys
-- (docs/work-orders/2026-12-24-one-shared-demo.md, docs/organizations.md).
--
-- In a private copy, what a visitor typed was seen by that visitor. In the shared demo (0730) everybody sees it until 3 AM. So:
--   1. words: a phone number, an email address, a street address, a birth date, an ID, card or account number, a web link or a
--      person's name is refused before it is stored, with a sentence that says what was found. The rules are the ones that
--      filter what goes to an outside service (supabase/functions/_shared/outbound.js); core/tests/demo-words.test.mjs keeps
--      the two in step (it names the three places this one is looser, so that ordinary work isn't refused). What the demo's own made-up people and papers already say is let through.
--   2. nothing leaves: no email, text or phone notification is queued there, whoever typed the address or number.
--   3. nobody's keys: a sign-in to an outside service, an AI key, a phone's push address or a device's code would be there
--      for the next visitor to use, so none is taken.
--   4. nobody locks the others out: demo logins and the second sign-in step can't be changed there.
--   5. where somebody is and which device they use: a shared location becomes a made-up place, and a signature keeps no internet address.
-- Files were closed in every demo by 0548, and still are.
--
-- What no list can catch, said plainly: a rude word; a name that is on no list and stands in ordinary text ("ask Zorah Quill");
-- a first or last name alone; a fact about somebody without their name. "Start the demo over" and 3 AM are for those.
--
-- A real district pays nothing for this: each trigger runs only for a row whose district id is the shared demo's (0730), and
-- comparing two ids is all it costs anybody else.

-- ------------------------------------------------------------------ 1. words
-- What the original's own text would be stopped for, so that working with the made-up people is never refused
create table ops.demo_known (kind text not null, value text not null, primary key (kind, value));
create table ops.demo_known_of (one boolean primary key default true check (one), seeded_at timestamptz, made_at timestamptz);
alter table ops.demo_known enable row level security;
alter table ops.demo_known_of enable row level security;

create or replace function ops.given_names() returns text[] language sql immutable as $$ select regexp_split_to_array(trim($n$
    aaliyah aaron abby abdul abel abigail abraham adam adan addison adela adrian adriana agustin ahmed aidan aiden aisha alan albert alberto alejandra
    alejandro alex alexa alexander alexandra alexis alfonso alfredo ali alice alicia alisha allison alma alondra alvaro alyssa amanda amber amelia amir
    amy ana andre andrea andres andrew angel angela angelica angelina anh ann anna anne annie anthony antonio ariana arianna armando arturo ashley aubrey
    audrey ava avery ayesha barbara beatriz benjamin bernardo beth betty bianca blake bobby brandon brayden brenda brendan brian briana brianna brittany
    brooke bryan caleb cameron camila carla carlos carmen carol carolina caroline cassandra catherine cecilia cesar charles charlotte chelsea cheryl chloe
    chris christian christina christine christopher cindy claire claudia cody colton connor courtney cristian cristina crystal cynthia daisy dakota damian
    daniel daniela danielle darius darnell david deborah debra denise dennis derek destiny devin diana diego dolores dominic donald donna dorothy duc
    dylan edgar eduardo edward efrain elena eli elias elijah elizabeth ella elsa emily emma emmanuel enrique eric erica erick erik erika ernesto esmeralda
    esteban estefania esther ethan eugene eva evan evelyn fatima federico felipe felix fernanda fernando francisco frank gabriel gabriela gabrielle gary
    genesis george gerardo gloria gonzalo gregory guadalupe guillermo gustavo hailey hannah harold heather hector helen hiba hugo huy ibrahim ignacio
    imani isaac isabel isabella isaiah ismael israel ivan jack jacob jacqueline jade jaime jake jamal james jamie jared jasmine jason javier jayden
    jeffrey jennifer jeremy jerry jesse jessica jesus jimena joanna joaquin joel johanna john jonathan jordan jorge jose joseph joshua josue juan juana
    judith julia julian juliana julie julio justin kaitlyn karen karina katherine kathleen kathryn kayla keisha keith kelly kenneth kevin khalid khanh
    kimberly kristen kyle laura lauren layla leah leonardo leslie liam lily linda lindsey linh lisa logan lorena lorenzo louis lucas lucia luis luz
    madeline madison marco marcos margaret maria mariah mariana maribel mario marisa marisol marissa martha martin mary mateo matthew maya megan melanie
    melissa mia michael michelle miguel minh mohamed mohammad mohammed monica morgan muhammad nadia nancy naomi natalia natalie nathan nathaniel nayeli
    nguyen nicholas nicole noah noemi nora norma nuno obinna ofelia olivia omar oscar pablo pamela patricia patrick paul paula pedro peter phuong priya
    rachel rafael ramiro ramon randy raquel raul raymond rebecca reggie ricardo richard robert roberto rocio rodrigo rogelio roger ronald rosa rosario
    ruben ryan sabrina samantha samuel sandra santiago sara sarah sean sebastian sergio shannon sharon shirley silvia sofia sophia stephanie stephen
    steven susan sydney tamara tanya taylor teresa thanh thomas timothy tina tomas tony trinh tuan tyler uriel valentina valeria vanessa veronica vicente
    victor victoria vincent vivian vu walter wendy william xavier ximena yadira yasmin yesenia yolanda yusuf zachary zainab zoe
$n$), '\s+') $$;
create or replace function ops.place_words() returns text[] language sql immutable as $$ select regexp_split_to_array(trim($n$
    academy annex apartments arena auditorium avenue blvd boulevard building bus cafeteria campus center centre chapel church cisd city clinic college
    complex county court creek district dr drive early elem elementary field fieldhouse fund gym gymnasium hall high highway hospital house isd jr junior
    lab lake lane library lodge mid middle natatorium office park parkway plaza pool primary rd road room school senior square st stadium station street
    tower trail unit university village way wing
$n$), '\s+') $$;

create or replace function ops.luhn(p text) returns boolean language sql immutable set search_path = pg_catalog as $$
  select sum(case when (length(d) - i) % 2 = 0 then n when n * 2 > 9 then n * 2 - 9 else n * 2 end) % 10 = 0
    from (select regexp_replace(p, '\D', '', 'g') as d) x, lateral generate_series(1, length(d)) i, lateral (select substr(d, i, 1)::int as n) y
$$;

-- What in a piece of text looks like somebody's: the kind and the words
create or replace function ops.finds(p text) returns table (kind text, hit text) language plpgsql immutable set search_path = pg_catalog, ops as $$
declare m text[]; w text[]; n int; i int; j int; given text[]; place text[]; found_ text;
begin
  if p is null or length(p) < 5 then return; end if;
  if p ~ '@' then for m in select regexp_matches(p, '([A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,})', 'g') loop kind := 'email'; hit := m[1]; return next; end loop; end if;
  if p ~* '(https?://|\mwww\.)' then for m in select regexp_matches(p, '((?:https?://|\mwww\.)[^\s"<>]+)', 'gi') loop kind := 'link'; hit := m[1]; return next; end loop; end if;
  if p ~ '\d' then      -- a budget account, 199-51-6319.01-999, is not a Social Security number
    for m in select regexp_matches(p, '(\m\d(?:[ -]?\d){12,18}\M)', 'g') loop if ops.luhn(m[1]) then kind := 'card_number'; hit := m[1]; return next; end if; end loop;
    for m in select regexp_matches(p, '(\m(?:ssn|social security(?: number| no\.?)?)\s*[:#]?\s*\d{3}[- ]?\d{2}[- ]?\d{4}\M|\m\d{3}-\d{2}-\d{4}(?![.-]?\d))', 'gi') loop kind := 'ssn'; hit := m[1]; return next; end loop;
    for m in select regexp_matches(p, '((?:\+?1[\s.-]?)?(?:\(\d{3}\)\s?|\m\d{3}[\s.-])\d{3}[\s.-]\d{4}\M)', 'g') loop kind := 'phone'; hit := m[1]; return next; end loop;
    for m in select regexp_matches(p, '(\m(?:dob|d\.o\.b\.|date of birth|birth ?date|born(?: on)?)\s*[:#-]?\s*(?:\d{1,2}[/.-]\d{1,2}[/.-]\d{2,4}|\d{4}-\d{2}-\d{2}|[a-z]+\.? \d{1,2},? \d{4}))', 'gi') loop kind := 'birth_date'; hit := m[1]; return next; end loop;
    for m in select regexp_matches(p, '(\m(?:student|employee|staff|peims|tsds|unique|medicaid|patient|badge)\s*(?:id|#|no\.?|number)\s*[:#]?\s*[a-z]?-?\d[a-z0-9-]{3,}\M)', 'gi') loop kind := 'id_number'; hit := m[1]; return next; end loop;
    for m in select regexp_matches(p, '(\m\d{9,}\M)', 'g') loop kind := 'long_number'; hit := m[1]; return next; end loop;
    for m in select regexp_matches(p, '(\m\d{1,6}\s+(?:[NSEW]\.?\s+)?(?:[A-Z][A-Za-z'']+\s+){1,3}(?:St|Street|Ave|Avenue|Rd|Road|Dr|Drive|Ln|Lane|Blvd|Boulevard|Ct|Court|Way|Pkwy|Parkway|Cir|Circle|Trl|Trail|Hwy|Highway)\M)', 'g') loop kind := 'street_address'; hit := m[1]; return next; end loop;
  end if;
  if p !~ '[A-Z][a-z''-]+\.?\s+[A-Z]' and p !~ '\m(?:students?|child|kid|pupil)\s' then return; end if;
  given := ops.given_names(); place := ops.place_words();
  for m in select regexp_matches(p, '\m((?:Mr|Mrs|Ms|Mx|Miss|Dr|Coach)\.?\s+([A-Z][A-Za-z''-]+)(?:\s+[A-Z][A-Za-z''-]+)?)', 'g') loop
    if lower(m[2]) <> all (place || '{suite,unit}'::text[]) then kind := 'name'; hit := m[1]; return next; end if; end loop;
  for m in select regexp_matches(p, '\m(?:students?|child|kid|pupil)\s+(?:named\s+)?([A-Z][a-z''-]+(?:\s+[A-Z][a-z''-]+))', 'g') loop
    if lower(split_part(m[1], ' ', 2)) <> all (place) then kind := 'name'; hit := m[1]; return next; end if; end loop;
  -- a common first name with a last name after it: "Maria Lopez", "Juan De La Cruz", "Jamal W."
  select array_agg(x[1] order by o) into w from regexp_matches(p, '(\S+)', 'g') with ordinality t(x, o);
  n := coalesce(cardinality(w), 0); i := 1;
  while i < n loop
    if w[i] ~ '^["(\[]*[A-Z][a-z]+$' and lower(regexp_replace(w[i], '\W', '', 'g')) = any (given)
       and w[i + 1] ~ '^(?:(?:[A-Z][a-z]*[''-]?)?[A-Z][a-z''-]+|[A-Z]\.)(?:''s)?[]),.;:!?"]*$' and lower(regexp_replace(regexp_replace(w[i + 1], '''s\W*$', ''), '[^A-Za-z''-]', '', 'g')) <> all (place) then
      found_ := w[i] || ' ' || w[i + 1]; j := i + 1;
      if w[j] ~* '^(de|del|la|las|los|van|von|der|da|di|du|le|bin|al|el)$' then
        while j < n and j < i + 4 and w[j] ~* '^(de|del|la|las|los|van|von|der|da|di|du|le|bin|al|el)$' loop j := j + 1; found_ := found_ || ' ' || w[j]; end loop;
      end if;
      if j < n and lower(regexp_replace(w[j + 1], '\W', '', 'g')) = any (place) then i := j + 1; continue; end if;     -- James Bowie High
      kind := 'name'; hit := regexp_replace(regexp_replace(found_, '''s\W*$', ''), '^[^A-Za-z]+|[^A-Za-z]+$', '', 'g'); return next;
      i := j + 1;
    else i := i + 1; end if;
  end loop;
end $$;

-- A name in the words people are told to use for a made-up person
create or replace function ops.sample_word(p text) returns boolean language sql immutable set search_path = pg_catalog as $$
  select p ~* '\m(sample|samples|demo|example|test|tester|testing|made|pretend|fake|someone|somebody|anyone|n/?a|none|unknown)\M'
$$;
create or replace function ops.known_as(p_kind text, p_hit text) returns text language sql immutable set search_path = pg_catalog as $$
  select case when p_kind in ('phone', 'card_number', 'ssn', 'long_number') then right(regexp_replace(p_hit, '\D', '', 'g'), case when p_kind = 'phone' then 10 else 20 end)
              else lower(regexp_replace(trim(p_hit), '\s+', ' ', 'g')) end
$$;

-- Null when a piece of text may be kept, or the kind of thing that was found in it
create or replace function ops.found_in(p text) returns text language plpgsql stable set search_path = pg_catalog, ops as $$
declare f record;
begin
  -- an id, a fingerprint, a time or a record number is the server's own
  if p is null or p ~ '^[0-9a-f-]{32,}$' or p ~ '^\\x' or p ~ '^\d{4}-\d{2}-\d{2}([T ][0-9:.+Z -]*)?$' or p ~ '^#/' then return null; end if;
  if p ~ '^data:' then return 'picture'; end if;
  for f in select * from ops.finds(p) loop
    continue when f.kind = 'email' and lower(f.hit) ~ '(@|\.)(example\.(com|org|net|edu)|example|test|invalid)$';
    continue when f.kind = 'phone' and regexp_replace(f.hit, '\D', '', 'g') ~ '^1?555|555\d{4}$';
    continue when f.kind = 'link' and lower(f.hit) ~ '^(https?://)?([a-z0-9-]+\.)*(k12stack\.org|example\.(com|org|net)|example)(/|$)';
    continue when f.kind in ('name', 'street_address') and ops.sample_word(f.hit);
    continue when exists (select 1 from ops.demo_known k where k.kind = f.kind and k.value = ops.known_as(f.kind, f.hit));
    -- "Ms. Garcia", when a Garcia is one of the made-up people
    continue when f.kind = 'name' and f.hit ~ '^(Mr|Mrs|Ms|Mx|Miss|Dr|Coach)\.?\s' and exists (select 1 from ops.demo_known k where k.kind = 'last_name' and k.value = lower(regexp_replace(f.hit, '^.*\s', '')));
    return f.kind;
  end loop;
  return null;
end $$;

create or replace function ops.refuse_words(p_kind text) returns void language plpgsql set search_path = pg_catalog as $$
begin
  raise exception 'Everybody in this demo sees what you type, so it keeps no personal details. This looks like it has %', case p_kind
    when 'name' then 'a person''s name. Use one of the made-up people, or a name with Sample in it, like Jordan Sample.'
    when 'email' then 'an email address. Use a made-up one that ends in example.org.'
    when 'phone' then 'a phone number. Use a made-up one, like 281-555-0123.'
    when 'street_address' then 'a street address. Use a made-up one, like 100 Sample Street.'
    when 'birth_date' then 'a birth date. Leave it out.'
    when 'link' then 'a web link. Leave it out.'
    when 'card_number' then 'a card number. Leave it out.'
    when 'picture' then 'a picture. The demo keeps none of yours.'
    when 'ssn' then 'a Social Security number. Leave it out.'
    else 'an ID or account number. Leave it out, or use a shorter made-up one.' end;
end $$;

-- Every piece of text in a value, with the name of the field it is in
create or replace function ops.leaves(p jsonb, p_key text default null) returns table (key text, val text) language plpgsql immutable set search_path = pg_catalog, ops as $$
declare k text; v jsonb;
begin
  case jsonb_typeof(p)
    when 'object' then for k, v in select * from jsonb_each(p) loop return query select * from ops.leaves(v, k); end loop;
    when 'array' then for v in select * from jsonb_array_elements(p) loop return query select * from ops.leaves(v, p_key); end loop;
    when 'string' then key := p_key; val := p #>> '{}'; return next;
    else return;
  end case;
end $$;
-- A field that is a person's whole name: anybody not made up is stopped, however uncommon the name
create or replace function ops.names_in(p jsonb) returns setof text language plpgsql immutable set search_path = pg_catalog, ops as $$
declare k text; v jsonb;
begin
  if jsonb_typeof(p) = 'array' then for v in select * from jsonb_array_elements(p) loop return query select * from ops.names_in(v); end loop; return; end if;
  if jsonb_typeof(p) <> 'object' then return; end if;
  if nullif(trim(p ->> 'last_name'), '') is not null then return next concat_ws(' ', p ->> 'first_name', p ->> 'last_name'); end if;
  for k, v in select * from jsonb_each(p) loop
    if jsonb_typeof(v) in ('object', 'array') then return query select * from ops.names_in(v);
    elsif k in ('full_name', 'adult_name', 'parent_name', 'student_name', 'typed_name') and nullif(trim(v #>> '{}'), '') is not null then return next v #>> '{}'; end if;
  end loop;
end $$;

create or replace function ops.shared_demo_words() returns trigger language plpgsql security definer set search_path = public, ops, pg_temp as $$
declare j jsonb; was jsonb; old_text text := ''; f text; x text;
begin
  -- a person's request, not the job that makes the copy or sweeps it
  if coalesce(current_setting('request.jwt.claims', true), '') = '' or coalesce(current_setting('k12.cloning', true), '') = 'on' then return new; end if;
  -- somebody's own signature, drawn with a finger, becomes the made-up one before it is stored
  if tg_table_name = 'sig_recipients' then
    if new.signature_png is not null and (tg_op = 'INSERT' or new.signature_png is distinct from old.signature_png) then
      new.signature_png := (select s.signature_png from sig_recipients s join organizations g on g.id = s.org_id where g.kind = 'demo' and s.signature_png is not null order by s.id limit 1);
    end if;
    if new.initials_png is not null and (tg_op = 'INSERT' or new.initials_png is distinct from old.initials_png) then new.initials_png := new.signature_png; end if;
  end if;
  -- where somebody really is becomes the made-up place the demo's own technician is at
  if tg_table_name in ('staff_locations', 'time_places') then
    if new.lat is not null and (tg_op = 'INSERT' or new.lat is distinct from old.lat or new.lng is distinct from old.lng) then
      select c.lat, c.lng into new.lat, new.lng from tr_campus_points c join organizations g on g.id = c.org_id where g.kind = 'demo' order by c.lat, c.lng limit 1;
    end if;
  end if;
  j := to_jsonb(new) - '{org_id,signature_png,initials_png}'::text[];
  if tg_op = 'UPDATE' then
    was := to_jsonb(old); old_text := was::text;
    select coalesce(jsonb_object_agg(e.key, e.value), '{}') into j from jsonb_each(j) e where e.value is distinct from was -> e.key;
    if j = '{}' then return new; end if;
    if j ? 'first_name' or j ? 'last_name' then j := j || jsonb_build_object('first_name', to_jsonb(new) -> 'first_name', 'last_name', to_jsonb(new) -> 'last_name'); end if;
  end if;
  for x in select distinct l.val from ops.leaves(j) l where length(l.val) > 4 loop
    f := ops.found_in(x);
    if f is not null and (tg_op = 'INSERT' or position(to_jsonb(x)::text in old_text) = 0) then perform ops.refuse_words(f); end if;
  end loop;
  for x in select distinct y.nm from ops.names_in(j) y(nm) loop
    if x ~ '[[:alpha:]]' and not ops.sample_word(x) and not exists (select 1 from ops.demo_known k where k.kind in ('name', 'full_name') and k.value = ops.known_as('name', x)) then perform ops.refuse_words('name'); end if;
  end loop;
  return new;
end $$;

-- Text that is sealed before it is stored is looked at first
create or replace function ops.shared_text(p text) returns text language plpgsql stable security definer set search_path = public, ops, pg_temp as $$
declare f text;
begin
  if p is null or _shared_demo(current_org()) is not true or coalesce(current_setting('request.jwt.claims', true), '') = '' then return p; end if;
  f := ops.found_in(p);
  if f is null and left(p, 1) in ('{', '[') then
    begin select ops.found_in(l.val) into f from ops.leaves(p::jsonb) l where ops.found_in(l.val) is not null limit 1; exception when invalid_text_representation then null; end;
  end if;
  if f is not null then perform ops.refuse_words(f); end if;
  return p;
end $$;
grant execute on function ops.shared_text(text) to k12_app;
create or replace function sis_encrypt(p_text text) returns bytea language sql volatile security definer set search_path = public as $$
  select case when p_text is null then null
              else extensions.pgp_sym_encrypt(ops.shared_text(p_text), _sis_key(), 'cipher-algo=aes256, s2k-digest-algo=sha256') end
$$;

-- Reads the original once after its samples change
create or replace function ops.learn_demo(p_tpl uuid) returns int language plpgsql security definer set search_path = public, ops, pg_temp as $$
declare c record; n int;
begin
  delete from ops.demo_known;
  if to_regclass('pg_temp._said') is not null then drop table _said; end if;
  create temp table _said (h text primary key, v text) on commit drop;
  for c in select t.oid::regclass as tbl, a.attname as col, a.atttypid = 'text'::regtype as plain from pg_class t join pg_attribute a on a.attrelid = t.oid and not a.attisdropped
            where t.relnamespace = 'public'::regnamespace and t.relkind = 'r' and a.atttypid in ('text'::regtype, 'jsonb'::regtype, 'text[]'::regtype)
              and exists (select 1 from pg_attribute o where o.attrelid = t.oid and o.attname = 'org_id' and not o.attisdropped) loop
    if c.plain then
      execute format($q$insert into _said select md5(v), v from (select distinct %1$I as v from %2$s where org_id = $1) x where length(v) between 5 and 100000 and v !~ '^data:' and v ~ '[A-Z@/]|www|\d.*\d.*\d.*\d' on conflict do nothing$q$, c.col, c.tbl) using p_tpl;
      if c.col in ('full_name', 'adult_name', 'parent_name', 'student_name', 'typed_name') then
        execute format($q$insert into ops.demo_known select distinct 'full_name', ops.known_as('name', %1$I) from %2$s where org_id = $1 and %1$I is not null on conflict do nothing$q$, c.col, c.tbl) using p_tpl;
      elsif c.col = 'last_name' then
        execute format($q$insert into ops.demo_known select distinct 'full_name', ops.known_as('name', concat_ws(' ', x.first_name, x.last_name)) from %s x where org_id = $1 on conflict do nothing$q$, c.tbl) using p_tpl;
      end if;
    else
      execute format($q$insert into _said select distinct md5(l.val), l.val from (select distinct to_jsonb(%1$I) as j from %2$s where org_id = $1 and %1$I is not null) x, ops.leaves(x.j) l
                         where length(l.val) between 5 and 100000 and l.val !~ '^data:' on conflict do nothing$q$, c.col, c.tbl) using p_tpl;
      if (select atttypid from pg_attribute where attrelid = c.tbl and attname = c.col) = 'jsonb'::regtype then
        execute format($q$insert into ops.demo_known select distinct 'full_name', ops.known_as('name', y.nm) from (select distinct %1$I as j from %2$s where org_id = $1 and %1$I::text ~ '_name"') x, ops.names_in(x.j) y(nm) on conflict do nothing$q$, c.col, c.tbl) using p_tpl;
      end if;
    end if;
  end loop;
  -- the made-up rows the setup screens offer for each kind of record (0548)
  insert into _said select distinct md5(l.val), l.val from setup_samples x, ops.leaves(x.rows_) l where length(l.val) between 5 and 100000 on conflict do nothing;
  insert into ops.demo_known select distinct 'full_name', ops.known_as('name', y.nm) from setup_samples x, ops.names_in(x.rows_) y(nm) on conflict do nothing;
  insert into ops.demo_known select distinct f.kind, ops.known_as(f.kind, f.hit) from _said s, ops.finds(s.v) f where s.v !~ '^[0-9a-f-]{32,}$' and s.v !~ '^\\x' on conflict do nothing;
  insert into ops.demo_known select distinct 'last_name', regexp_replace(value, '^.*\s', '') from ops.demo_known where kind = 'full_name' on conflict do nothing;
  insert into ops.demo_known_of (seeded_at, made_at) select seeded_at, now() from organizations where id = p_tpl on conflict (one) do update set seeded_at = excluded.seeded_at, made_at = now();
  drop table _said;
  select count(*) into n from ops.demo_known;
  return n;
end $$;

-- ------------------------------------------------------------------ 2. nothing leaves
create or replace function ops.shared_demo_sends_nothing() returns trigger language plpgsql set search_path = pg_catalog as $$
begin
  if tg_table_name = 'push_outbox' then return null; end if;
  if new.status in ('Queued', 'Sending') then new.status := 'Skipped'; new.error := 'The demo lists messages and sends none.'; end if;
  return new;
end $$;

-- ------------------------------------------------------------------ 3 and 4. nobody's keys, and nobody locked out
create or replace function ops.shared_demo_refuses() returns trigger language plpgsql set search_path = pg_catalog as $$
begin
  if coalesce(current_setting('request.jwt.claims', true), '') = '' or coalesce(current_setting('k12.cloning', true), '') = 'on' then return new; end if;
  if tg_table_name = 'settings' then
    if tg_op = 'UPDATE' and new.value is not distinct from old.value then return new; end if;
    raise exception 'Everybody uses this demo, so its demo logins stay on.';
  elsif tg_table_name = 'org_mfa' then
    raise exception 'Everybody uses this demo, and a second sign-in step would lock the others out. Your own district can turn it on.';
  elsif tg_table_name = 'push_subscriptions' then
    raise exception 'Everybody uses this demo, so it sends nothing to your phone: what somebody else does would ring it. Your own district can turn notifications on.';
  end if;
  raise exception 'Everybody uses this demo, so it keeps no keys and connects to nothing of yours: the next visitor could use them. Your own district can connect it.';
end $$;

-- ------------------------------------------------------------------ where they run
create or replace function ops.guard_shared_demo(t regclass) returns void language plpgsql security definer set search_path = public, pg_temp as $$
declare only_shared text := $w$when (new.org_id >= 'dede0000-0000-0000-0000-000000000000'::uuid and new.org_id <= 'dede0000-ffff-ffff-ffff-ffffffffffff'::uuid$w$;
        nm text := (select relname from pg_class where oid = t);
begin
  if nm in ('email_outbox', 'sms_outbox', 'push_outbox') then
    execute format('create or replace trigger shared_demo_sends before insert or update on %s for each row %s) execute function ops.shared_demo_sends_nothing()', t, only_shared);
  end if;
  -- a table of keys made later is known by its name
  if nm ~ '(_secrets|_oauth_states|_tokens)$' or nm in ('push_subscriptions', 'connection_tokens', 'connection_oauth_states', 'ai_personal_keys', 'ai_district_keys', 'ai_internal_servers', 'backup_storage_secrets',
            'energy_gateway_enrollments', 'net_enrollments', 'tr_worker_enrollments', 'org_mfa', 'settings') then
    execute format('create or replace trigger shared_demo_refuses before insert or update on %s for each row %s%s) execute function ops.shared_demo_refuses()', t, only_shared,
      case when nm = 'settings' then $w$ and new.key = 'demo_mode'$w$ else '' end);
  end if;
  if exists (select 1 from pg_attribute where attrelid = t and atttypid in ('text'::regtype, 'jsonb'::regtype, 'text[]'::regtype, 'varchar'::regtype) and not attisdropped) then
    execute format('create or replace trigger zz_shared_demo_words before insert or update on %s for each row %s) execute function ops.shared_demo_words()', t, only_shared);
  end if;
end $$;
do $$ declare t regclass; begin
  for t in select c.oid::regclass from pg_class c join pg_attribute a on a.attrelid = c.oid and a.attname = 'org_id' and not a.attisdropped
            where c.relnamespace = 'public'::regnamespace and c.relkind = 'r' loop perform ops.guard_shared_demo(t); end loop;
end $$;

create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception '0731: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;
do $do$ begin
  -- a table made later is guarded when it is given its district wall
  perform pg_temp.swap('_org_table(regclass)', $x$  execute format('grant select, insert, update, delete on %s to k12_app', t);$x$, $x$  execute format('grant select, insert, update, delete on %s to k12_app', t);
  perform ops.guard_shared_demo(t);$x$);
  -- the certificate of a signature names the signer's internet address and device: not a visitor's
  execute replace(replace(pg_get_functiondef('_sig_request()'::regprocedure), '  select jsonb_build_object(', $x$  select case when _shared_demo(current_org()) then '{"ip": "Not kept in the demo", "agent": "Not kept in the demo"}'::jsonb else jsonb_build_object($x$),
    $x$''), 300))$x$, $x$''), 300)) end$x$);
  if pg_get_functiondef('_sig_request()'::regprocedure) !~ 'Not kept in the demo' then raise exception '0731: _sig_request changed; update this migration'; end if;
  perform pg_temp.swap('ops.reset_demo()', $x$  o := ops.copy_demo(tpl.id);$x$, $x$  if not exists (select 1 from ops.demo_known_of where seeded_at is not distinct from tpl.seeded_at) then perform ops.learn_demo(tpl.id); end if;
  o := ops.copy_demo(tpl.id);$x$);
end $do$;

revoke all on ops.demo_known, ops.demo_known_of from public, anon, authenticated;
revoke all on all functions in schema ops from public, anon, authenticated;
select _hand_functions_to_app();
