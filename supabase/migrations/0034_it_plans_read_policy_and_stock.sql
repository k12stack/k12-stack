-- Applied to the dev project on 2026-11-28 as migration 20261128195600_it_plans_read_policy_and_stock.

create policy it_replacement_plans_staff on it_replacement_plans for select to authenticated using (((select current_level()) between 1 and 5));
create policy it_replacement_plan_lines_staff on it_replacement_plan_lines for select to authenticated using (((select current_level()) between 1 and 5));
-- Network data is read only through the functions that check "See network health"
revoke select on net_sites, net_nodes, net_links, net_ups, net_events, net_samples from authenticated;
-- Demo stock: one supply below its reorder point, one overstocked
update inventory i set on_hand = 8 from records r where r.id = i.item and r.org_id = 'a0000000-0000-0000-0000-000000000001' and r.key = 'T-CB-KB';
update inventory i set on_hand = 190 from records r where r.id = i.item and r.org_id = 'a0000000-0000-0000-0000-000000000001' and r.key = 'T-CB-CHG';
