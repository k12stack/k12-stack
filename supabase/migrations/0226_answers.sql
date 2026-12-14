-- 0226 Answers a person can ask for (docs/work-orders/2026-12-13-voice.md; docs/design/voice.md).
--
-- A person asks a question in their own words ("am I low on any stock", "is there money in this account") and gets
-- the answer as a sentence, with the rows behind it and the screen that holds the records. The answer belongs to the
-- stack that owns the records, so a stack registers an `answer` provider (0144): one function that answers three
-- questions. It is the reading twin of a `process` (0211), and an interface (the App on the web, the App on a phone,
-- an assistant that speaks) only says what the stack answered. Nothing is counted or worded in an interface.
--
--   answer   f(p_args jsonb) returns jsonb
--     {"op": "describe"}                {"title", "app", "can": boolean, "private": boolean,
--                                        "say": [phrases a person might use],
--                                        "facts": [{"key", "label", "ask", "kind": text|choice, "optional"}]}
--     {"op": "choices", "fact": k}      [{"value", "label"}]            the district's own list for a choice fact
--     {"op": "answer", "facts": {...}}  {"facts": {...}, "missing": [k], "say": the answer in a sentence or two,
--                                        "quiet": the same answer with no amount in it (private answers only),
--                                        "rows": [{"label", "value", "detail", "tone"}], "count", "link", "private"}
--
-- Every op reads. answer_step() and my_answers() are STABLE, so the API runs them in a read-only transaction and the
-- database itself refuses a write inside one: an answer cannot change anything, whatever a provider does.
--
-- Who may ask is each provider's own rule, and it is the read rule its tables already have (0217, 0223): an answer
-- never tells a person something they could not open on a screen.
--   procurement.stock    the people who read the inventory table: Business and Finance, Work Order and Technology staff
--   finance.account      the people who read budget lines: Business and Finance staff
-- "private" marks an answer that carries an amount of money. An interface that speaks says "quiet" aloud and shows
-- the amounts, unless the person has chosen to hear amounts.

alter table core_providers drop constraint core_providers_kind_check;
alter table core_providers add constraint core_providers_kind_check
  check (kind in ('report_feed', 'audience', 'sync_import', 'records_search', 'todo', 'measure', 'review', 'process', 'answer'));

create or replace function _provider_shape(p_kind text) returns text language sql immutable set search_path = public as $$
  select case p_kind
    when 'report_feed' then 'TABLE(record_type text, record_key text, source_ref text, data jsonb)'
    when 'audience'    then 'TABLE(person uuid, channel_hints jsonb)'
    when 'sync_import' then 'jsonb'
    when 'records_search' then 'TABLE(ref text, title text, kind text, at timestamp with time zone, held_by text, dup_key text, meta jsonb)'
    when 'todo'        then 'TABLE(key text, title text, detail text, due date, link text)'
    when 'measure'     then 'TABLE(key text, label text, value text, tone text, link text, starter boolean)'
    when 'review'      then 'jsonb'
    when 'process'     then 'jsonb'
    when 'answer'      then 'jsonb' end
$$;

-- A quantity as a person says it: 4, not 4.00; 2.5 stays 2.5.
create or replace function _qty(p numeric) returns text language sql immutable set search_path = public as $$
  select trim_scale(p)::text
$$;

-- ---------------------------------------------------------------- Procurement: what is low in stock
-- Low is the rule the low-stock event already uses (0003): on hand at or below the reorder point.
-- With an item named, it answers how much of that item is on hand instead.
create or replace function procurement_stock_answer(p_args jsonb) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare op text := p_args ->> 'op'; f jsonb := coalesce(p_args -> 'facts', '{}'); me uuid := current_person_id();
  can boolean; loc records; want text; words text[]; n_all int; n_low int; rows jsonb; say text; link text; place text;
begin
  can := me is not null and coalesce(current_level(), -1) between 1 and 5 and app_staff('business_office', 'work_orders', 'technology');
  if op = 'describe' then
    return jsonb_build_object('title', 'Check stock', 'app', 'business_office', 'can', can, 'private', false,
      'say', jsonb_build_array('stock', 'low on', 'running low', 'run out', 'out of', 'inventory', 'reorder', 'supplies', 'on hand', 'in the warehouse'),
      'facts', jsonb_build_array(
        jsonb_build_object('key', 'item', 'label', 'Item', 'ask', 'Which item?', 'kind', 'text', 'optional', true),
        jsonb_build_object('key', 'location_key', 'label', 'Stock location', 'ask', 'Which stock location?', 'kind', 'choice', 'optional', true)));
  end if;
  if not can then return null; end if;
  if op = 'choices' then
    return case p_args ->> 'fact'
      when 'location_key' then (select coalesce(jsonb_agg(jsonb_build_object('value', r.key, 'label', r.name) order by r.name), '[]')
                                  from records r where r.kind = 'location' and exists (select 1 from inventory i where i.location = r.id))
      else '[]'::jsonb end;
  elsif op <> 'answer' then
    return null;
  end if;

  select * into loc from records where kind = 'location' and key = f ->> 'location_key';
  want := nullif(left(trim(f ->> 'item'), 80), '');
  -- The words of the item a person named: each must be in the item's name ("air filters" finds "Air filter 20x20").
  words := array(select regexp_replace(w, '(ies|es|s)$', '') from regexp_split_to_table(lower(coalesce(want, '')), '[^a-z0-9]+') w where length(w) > 2);
  if want is not null and cardinality(words) = 0 then want := null; end if;
  link := case when app_staff('business_office') then '#/business_office/inventory'
               when app_staff('work_orders') then '#/work_orders/parts' else '#/technology/supplies' end;
  place := case when loc.id is not null then ' at ' || loc.name else '' end;
  f := jsonb_strip_nulls(jsonb_build_object('item', want, 'location_key', loc.key));

  if want is not null then
    with hit as (
      select r.name, l.name as loc_name, i.on_hand, i.reorder_point
        from inventory i join records r on r.id = i.item join records l on l.id = i.location
       where (loc.id is null or i.location = loc.id)
         and not exists (select 1 from unnest(words) w where position(w in lower(r.name)) = 0)
       order by r.name, l.name)
    select count(*), count(*) filter (where on_hand <= reorder_point),
           coalesce(jsonb_agg(jsonb_build_object('label', name, 'value', _qty(on_hand) || ' on hand',
                    'detail', loc_name || '. Reorder at ' || _qty(reorder_point) || '.',
                    'tone', case when on_hand <= reorder_point then 'warn' else 'ok' end)) filter (where n <= 8), '[]'),
           string_agg(format('%s: %s on hand at %s%s', name, _qty(on_hand), loc_name,
                             case when on_hand <= reorder_point then ', at or below its reorder point of ' || _qty(reorder_point) else '' end), '. ') filter (where n <= 3)
      into n_all, n_low, rows, say
      from (select h.*, row_number() over () as n from hit h) x;
    say := case when n_all = 0 then format('I found no stock item called %s%s.', want, place)
                else say || '.' || case when n_all > 3 then format(' %s more are on the card.', n_all - 3) else '' end end;
    return jsonb_build_object('facts', f, 'missing', '[]'::jsonb, 'say', say, 'rows', rows, 'count', n_all, 'link', link, 'private', false);
  end if;

  with low as (
    select r.name, l.name as loc_name, i.on_hand, i.reorder_point
      from inventory i join records r on r.id = i.item join records l on l.id = i.location
     where (loc.id is null or i.location = loc.id) and i.on_hand <= i.reorder_point
     order by (i.on_hand - i.reorder_point), r.name, l.name)
  select count(*),
         coalesce(jsonb_agg(jsonb_build_object('label', name, 'value', _qty(on_hand) || ' on hand',
                  'detail', loc_name || '. Reorder at ' || _qty(reorder_point) || '.',
                  'tone', case when on_hand <= 0 then 'bad' else 'warn' end)) filter (where n <= 8), '[]'),
         string_agg(format('%s, %s on hand', name, _qty(on_hand)), '; ') filter (where n <= 3)
    into n_low, rows, say
    from (select w.*, row_number() over () as n from low w) x;
  select count(*) into n_all from inventory i where loc.id is null or i.location = loc.id;
  say := case when n_all = 0 then format('There are no stock records%s.', place)
              when n_low = 0 and n_all = 1 then format('Nothing is low%s. The one stock item is above its reorder point.', place)
              when n_low = 0 then format('Nothing is low%s. All %s stock items are above their reorder point.', place, n_all)
              when n_low = 1 then format('1 item is at or below its reorder point%s: %s.', place, say)
              else format('%s items are at or below their reorder point%s. %s: %s.', n_low, place,
                          case when n_low > 3 then 'The lowest 3' else 'They are' end, say) end;
  return jsonb_build_object('facts', f, 'missing', '[]'::jsonb, 'say', say, 'rows', rows, 'count', n_low, 'link', link, 'private', false);
end $$;
revoke all on function procurement_stock_answer(jsonb) from public, anon, authenticated;
select _register_provider('answer', 'procurement.stock', 'procurement', 'procurement_stock_answer(jsonb)', 'Check stock');

-- ---------------------------------------------------------------- Finance: what is available in a budget account
-- The arithmetic is budget_available's (0003): budget, less what is spent, less what open purchase orders hold.
create or replace function finance_account_answer(p_args jsonb) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare op text := p_args ->> 'op'; f jsonb := coalesce(p_args -> 'facts', '{}'); me uuid := current_person_id();
  can boolean; acct records; fy int := fiscal_year(); b budget_lines; spent numeric; held numeric; avail numeric;
  money constant text := 'FM$999,999,999,990.00'; named text;
begin
  can := me is not null and coalesce(current_level(), -1) between 1 and 5 and app_staff('business_office');
  if op = 'describe' then
    return jsonb_build_object('title', 'Check a budget account', 'app', 'business_office', 'can', can, 'private', true,
      'say', jsonb_build_array('money', 'budget', 'account', 'balance', 'funds', 'afford', 'available in', 'left in', 'how much is in'),
      'facts', jsonb_build_array(
        jsonb_build_object('key', 'account_key', 'label', 'Budget account', 'ask', 'Which budget account?', 'kind', 'choice')));
  end if;
  if not can then return null; end if;
  if op = 'choices' then
    return case p_args ->> 'fact'
      when 'account_key' then (select coalesce(jsonb_agg(jsonb_build_object('value', r.key, 'label', r.name) order by r.name), '[]')
                                 from records r where r.kind = 'account_code'
                                  and exists (select 1 from budget_lines l where l.account = r.id and l.fiscal_year = fy))
      else '[]'::jsonb end;
  elsif op <> 'answer' then
    return null;
  end if;

  select * into acct from records where kind = 'account_code' and key = f ->> 'account_key';
  if acct.id is null then
    return jsonb_build_object('facts', '{}'::jsonb, 'missing', jsonb_build_array('account_key'), 'private', true);
  end if;
  f := jsonb_build_object('account_key', acct.key);
  -- Said aloud, an account goes by its name. Its state account code, where the name starts with one, stays on the card.
  named := coalesce(nullif(regexp_replace(acct.name, '^[0-9][0-9.\-]{5,}\s+', ''), ''), acct.name);
  select * into b from budget_lines where account = acct.id and fiscal_year = fy;
  if b.account is null then
    return jsonb_build_object('facts', f, 'missing', '[]'::jsonb, 'private', true, 'count', 0, 'rows', '[]'::jsonb,
      'link', '#/business_office/budget',
      'say', format('%s has no budget for fiscal year %s.', named, fy),
      'quiet', format('%s has no budget for fiscal year %s.', named, fy));
  end if;
  select coalesce(sum(amount) filter (where kind = 'expense'), 0),
         coalesce(sum(case kind when 'encumbrance' then amount when 'liquidation' then -amount end), 0)
    into spent, held from ledger where account = acct.id and fiscal_year = fy;
  avail := b.amount - spent - held;
  return jsonb_build_object('facts', f, 'missing', '[]'::jsonb, 'private', true, 'count', 1,
    'link', '#/business_office/budget',
    'say', case when avail > 0
                then format('%s has %s available of a %s budget for fiscal year %s. %s is spent and %s is held by open purchase orders.',
                            named, to_char(avail, money), to_char(b.amount, money), fy, to_char(spent, money), to_char(held, money))
                when avail = 0 then format('%s has nothing available. All of its %s budget for fiscal year %s is spent or held by open purchase orders.',
                            named, to_char(b.amount, money), fy)
                else format('%s is over its budget by %s for fiscal year %s.', named, to_char(-avail, money), fy) end,
    'quiet', case when avail > 0 then format('%s has money available. The amounts are on your screen.', named)
                  when avail = 0 then format('%s has nothing available. The amounts are on your screen.', named)
                  else format('%s is over its budget. The amounts are on your screen.', named) end,
    'rows', jsonb_build_array(
      jsonb_build_object('label', 'Available', 'value', to_char(avail, money), 'detail', acct.name || ', fiscal year ' || fy,
                         'tone', case when avail > 0 then 'ok' when avail = 0 then 'warn' else 'bad' end),
      jsonb_build_object('label', 'Budget', 'value', to_char(b.amount, money), 'detail', case when b.is_grant then 'Grant' else '' end, 'tone', ''),
      jsonb_build_object('label', 'Spent', 'value', to_char(spent, money), 'detail', '', 'tone', ''),
      jsonb_build_object('label', 'Held by open purchase orders', 'value', to_char(held, money), 'detail', '', 'tone', '')));
end $$;
revoke all on function finance_account_answer(jsonb) from public, anon, authenticated;
select _register_provider('answer', 'finance.account', 'finance', 'finance_account_answer(jsonb)', 'Check a budget account');

-- ---------------------------------------------------------------- Core: what I can ask, and one step of it
create or replace function my_answers() returns jsonb language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); out jsonb := '[]'; p record; d jsonb;
begin
  if me is null or coalesce(current_level(), 6) = 6 then
    return jsonb_build_object('allowed', false, 'reason', 'Sign in with your own staff account first.');
  end if;
  for p in select c.key, c.module from core_providers c
            where c.kind = 'answer'
              and (c.module = 'core' or exists (select 1 from org_stacks o where o.org_id = current_org() and o.stack_id = c.module))
            order by c.key loop
    begin
      d := call_provider('answer', p.key, '{"op":"describe"}');
      if coalesce((d ->> 'can')::boolean, false) then out := out || ((d - 'can') || jsonb_build_object('key', p.key)); end if;
    exception when others then null;
    end;
  end loop;
  return jsonb_build_object('allowed', true, 'items', out);
end $$;

-- choices lists a fact's choices; answer answers. Both read, and only for an answer this person is offered.
create or replace function answer_step(p_key text, p_op text, p_args jsonb default '{}') returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare m jsonb;
begin
  if p_op not in ('choices', 'answer') then
    return jsonb_build_object('allowed', false, 'reason', 'That is not a step.');
  end if;
  m := my_answers();
  if not (m ->> 'allowed')::boolean then return m; end if;
  if not exists (select 1 from jsonb_array_elements(m -> 'items') x where x ->> 'key' = p_key) then
    return jsonb_build_object('allowed', false, 'reason', 'That is not something you can ask from here.');
  end if;
  return jsonb_build_object('allowed', true, 'answer', call_provider('answer', p_key, coalesce(p_args, '{}') || jsonb_build_object('op', p_op)));
end $$;
grant execute on function my_answers(), answer_step(text, text, jsonb) to authenticated;
revoke execute on function my_answers(), answer_step(text, text, jsonb) from public, anon;
comment on function my_answers() is
  'The questions the signed-in person can ask, from the answer providers of the stacks their district has on (0226). Reads only.';
comment on function answer_step(text, text, jsonb) is
  'One step of an answer: a fact''s choices, or the answer itself (0226). STABLE: the API runs it in a read-only transaction.';

select _hand_functions_to_app();
