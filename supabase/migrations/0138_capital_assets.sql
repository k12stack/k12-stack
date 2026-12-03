-- 0138 BF-26: capital assets, the register only.
--
-- Sources: FASRG Version 20's capital asset section and GASB summaries (V-10) are not supplied, so there is no
-- depreciation and no capitalization rule from this stack: the threshold is the district's own setting, with no default.
--
-- An asset is the shared record other stacks already use (records of kind 'asset', with asset_details). This adds the
-- accounting view of it, keyed by that record, never a copy:
--   capital_assets          tag, cost capitalized, account, custodian, the order it came from, status, disposal
--   capital_asset_counts    the annual count: found or not, where, by whom
--   a received purchase order at or above capital_asset_threshold proposes one asset; finance confirms it
--   dispose_capital_asset   with a board action, never without one

create table capital_assets (
  asset        uuid not null references records(id),
  tag          text,
  cost         numeric(16,2) not null check (cost > 0),
  gl_account   uuid references records(id),
  custodian    uuid references people(id),
  acquired_on  date not null,
  source_po    text,
  status       text not null default 'Proposed' check (status in ('Proposed', 'Active', 'Disposed', 'Not an asset')),
  confirmed_by uuid references people(id),
  confirmed_at timestamptz,
  disposed_on  date,
  disposal_method text,
  disposal_board_action text,
  disposed_by  uuid references people(id),
  note         text,
  created_at   timestamptz not null default now()
);
select _org_table('capital_assets');
select _legal_hold_guard_on('capital_assets');
alter table capital_assets add primary key (org_id, asset);
create unique index capital_assets_tag on capital_assets (org_id, tag) where tag is not null;
create unique index capital_assets_from_po on capital_assets (org_id, source_po) where source_po is not null;
create policy capital_assets_staff on capital_assets for select to authenticated using ((select coalesce(current_level(), 0)) between 1 and 5);

create sequence if not exists asset_count_seq start 1;
create table capital_asset_counts (
  id          text not null default 'AC-' || nextval('asset_count_seq'),
  asset       uuid not null references records(id),
  fiscal_year int not null,
  found       boolean not null,
  location    uuid references records(id),
  note        text,
  counted_by  uuid references people(id),
  counted_at  timestamptz not null default now()
);
select _org_table('capital_asset_counts');
select _legal_hold_guard_on('capital_asset_counts');
alter table capital_asset_counts add primary key (org_id, id);
create policy capital_asset_counts_staff on capital_asset_counts for select to authenticated using ((select coalesce(current_level(), 0)) between 1 and 5);
grant usage on sequence asset_count_seq to k12_app;

insert into authority_rules (action, role_min, note, org_id)
select x.a, x.r, x.n, o.id from organizations o, (values
  ('finance.asset.manage', 'Specialist', 'Accounts Payable: confirm, tag and count capital assets'),
  ('finance.asset.dispose', 'Manager', 'Accounts Payable: record a capital asset''s disposal under a board action')) x(a, r, n)
 where not exists (select 1 from authority_rules r where r.org_id = o.id and r.action = x.a);

insert into settings (org_id, key, value, basis, category, label, description, value_type, owner)
select o.id, 'capital_asset_threshold', 'null'::jsonb,
       'A district choice from its own capitalization policy. FASRG and GASB guidance (V-10) has not been supplied, so this stack sets no figure.',
       'Finance', 'Capital asset threshold',
       'A received purchase order at or above this amount proposes a capital asset. Empty until the district sets it; nothing is proposed until then.', 'number', 'cfo'
  from organizations o where not exists (select 1 from settings s where s.org_id = o.id and s.key = 'capital_asset_threshold');

-- A received order at or above the district's threshold proposes one asset. The existing goods-received work runs first.
create or replace function finance_on_goods_received_assets(p_event bigint)
returns void language plpgsql security definer set search_path = public as $$
declare e events; p purchase_orders; th numeric; aid uuid;
begin
  perform finance_on_goods_received(p_event);
  select * into e from events where id = p_event;
  select * into p from purchase_orders where id = e.payload ->> 'po';
  th := _setting_num('capital_asset_threshold');
  if p.id is null or th is null or p.amount < th or exists (select 1 from capital_assets where source_po = p.id) then return; end if;
  insert into records (kind, key, name, data, owner_stack)
    values ('asset', 'FA-' || p.id, coalesce((select title from requisitions where id = p.requisition), 'Asset from ' || p.id), jsonb_build_object('from_po', p.id), 'finance')
    returning id into aid;
  insert into asset_details (asset, cost, acquired, source) values (aid, p.amount, current_date, 'Purchase order ' || p.id);
  insert into capital_assets (asset, cost, gl_account, acquired_on, source_po) values (aid, p.amount, p.account, current_date, p.id);
  perform _publish('finance.asset.proposed', jsonb_build_object('asset', aid, 'po', p.id, 'cost', p.amount), e.id);
end $$;
update subscriptions set handler = 'finance_on_goods_received_assets',
       purpose = purpose || '; propose a capital asset when the order is at or above the district''s threshold'
 where stack = 'finance' and pattern = 'procurement.goods.received' and handler = 'finance_on_goods_received';

create or replace function confirm_capital_asset(p_asset uuid, p_is_asset boolean, p_tag text default null, p_location_key text default null,
  p_custodian uuid default null, p_note text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; c capital_assets; loc uuid;
begin
  a := authorize('finance.asset.manage', dept_for('accounts_payable'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into c from capital_assets where asset = p_asset for update;
  if not found or c.status <> 'Proposed' then
    return jsonb_build_object('allowed', false, 'reason', 'That asset is not waiting to be confirmed. It may be confirmed already.');
  end if;
  if not p_is_asset then
    if coalesce(trim(p_note), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'Say why the order is not a capital asset. The reason is kept.'); end if;
    update capital_assets set status = 'Not an asset', note = trim(p_note), confirmed_by = current_person_id(), confirmed_at = now() where asset = p_asset;
    return a || jsonb_build_object('status', 'Not an asset');
  end if;
  if coalesce(trim(p_tag), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'Enter the tag number on the asset. Each tag is used once.'); end if;
  if exists (select 1 from capital_assets where tag = trim(p_tag) and asset <> p_asset) then
    return jsonb_build_object('allowed', false, 'reason', format('Tag %s is already on another asset. Check the tag and enter it again.', trim(p_tag)));
  end if;
  select id into loc from records where kind = 'location' and key = p_location_key;
  update capital_assets set status = 'Active', tag = trim(p_tag), custodian = p_custodian, note = nullif(trim(p_note), ''),
         confirmed_by = current_person_id(), confirmed_at = now() where asset = p_asset;
  if loc is not null then update asset_details set location = loc where asset = p_asset; end if;
  perform write_audit('finance.asset.manage', 'Allowed', format('Asset %s confirmed as tag %s', p_asset, trim(p_tag)));
  return a || jsonb_build_object('status', 'Active', 'tag', trim(p_tag));
end $$;

-- An asset another stack already keeps (IT, Work Order) is added to the register by pointing at its record.
create or replace function add_capital_asset(p_asset_key text, p_cost numeric, p_acquired_on date, p_tag text, p_custodian uuid default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; aid uuid;
begin
  a := authorize('finance.asset.manage', dept_for('accounts_payable'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  select id into aid from records where kind = 'asset' and key = p_asset_key;
  if aid is null then return jsonb_build_object('allowed', false, 'reason', format('There is no asset %s. Check the asset''s number in its own stack.', p_asset_key)); end if;
  if coalesce(p_cost, 0) <= 0 or p_acquired_on is null or coalesce(trim(p_tag), '') = '' then
    return jsonb_build_object('allowed', false, 'reason', 'The cost, the date acquired or the tag is missing. Enter each one.');
  end if;
  if exists (select 1 from capital_assets where asset = aid) then
    return jsonb_build_object('allowed', false, 'reason', format('%s is already on the register. Open it there.', p_asset_key));
  end if;
  insert into capital_assets (asset, tag, cost, acquired_on, custodian, status, confirmed_by, confirmed_at)
    values (aid, trim(p_tag), p_cost, p_acquired_on, p_custodian, 'Active', current_person_id(), now());
  return a || jsonb_build_object('asset', aid);
end $$;

create or replace function count_capital_asset(p_tag text, p_found boolean, p_location_key text default null, p_note text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; c capital_assets; loc uuid;
begin
  a := authorize('finance.asset.manage', dept_for('accounts_payable'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into c from capital_assets where tag = trim(p_tag) and status = 'Active';
  if not found then return jsonb_build_object('allowed', false, 'reason', format('No active asset has tag %s. Check the tag.', p_tag)); end if;
  select id into loc from records where kind = 'location' and key = p_location_key;
  if not p_found and coalesce(trim(p_note), '') = '' then
    return jsonb_build_object('allowed', false, 'reason', 'Say where you looked. An asset not found needs a note for follow-up.');
  end if;
  insert into capital_asset_counts (asset, fiscal_year, found, location, note, counted_by) values (c.asset, fiscal_year(), p_found, loc, nullif(trim(p_note), ''), current_person_id());
  return a || jsonb_build_object('tag', trim(p_tag), 'found', p_found);
end $$;

create or replace function dispose_capital_asset(p_asset uuid, p_on date, p_method text, p_board_action text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; c capital_assets;
begin
  select * into c from capital_assets where asset = p_asset for update;
  if not found or c.status <> 'Active' then return jsonb_build_object('allowed', false, 'reason', 'That asset is not active on the register. Only an active asset is disposed.'); end if;
  a := authorize('finance.asset.dispose', dept_for('accounts_payable'), c.cost, array[c.confirmed_by]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if coalesce(trim(p_board_action), '') = '' then
    return refuse('finance.asset.dispose', 'A disposal needs the board action that approved it. Enter the board action.', p_asset::text);
  end if;
  if p_on is null or p_on > current_date or coalesce(trim(p_method), '') = '' then
    return jsonb_build_object('allowed', false, 'reason', 'Enter how it was disposed of and the date. The date cannot be in the future.');
  end if;
  update capital_assets set status = 'Disposed', disposed_on = p_on, disposal_method = trim(p_method), disposal_board_action = trim(p_board_action), disposed_by = current_person_id()
   where asset = p_asset;
  perform _publish('finance.asset.disposed', jsonb_build_object('asset', p_asset, 'board_action', trim(p_board_action)), null);
  perform write_audit('finance.asset.dispose', 'Allowed', format('Asset %s disposed on %s (%s) under %s', c.tag, p_on, trim(p_method), trim(p_board_action)));
  return a || jsonb_build_object('status', 'Disposed');
end $$;

select _hand_functions_to_app();
