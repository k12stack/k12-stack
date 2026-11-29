-- Applied to the dev project on 2026-11-28 as migration 20261128184606_it_stack_polish_numbers_assignee.

do $$
declare d text;
begin
  d := pg_get_functiondef('public.recommend_requisition(text)'::regprocedure);
  d := replace(d, 'is about %s months of use at %s a month. Consider a smaller order.'', l_qty, l_name, cover, monthly)',
                  'is about %s months of use at %s a month. Consider a smaller order.'', trim_scale(l_qty), l_name, cover, trim_scale(monthly))');
  d := replace(d, 'used in the last 90 days).'', l_qty, cover, monthly, used90)',
                  'used in the last 90 days).'', trim_scale(l_qty), cover, trim_scale(monthly), trim_scale(used90))');
  d := replace(d, 'A different price needs a change to the purchase order first.'', l_qty, l_name, money_text(l_cost))',
                  'A different price needs a change to the purchase order first.'', trim_scale(l_qty), l_name, money_text(l_cost))');
  execute d;
  d := pg_get_functiondef('public.procurement_on_stock_low(bigint)'::regprocedure);
  d := replace(d, 'format(''Restock: %s x%s'', nm, inv.reorder_qty)', 'format(''Restock: %s x%s'', nm, trim_scale(inv.reorder_qty))');
  d := replace(d, '(reorder point %s).'', inv.on_hand, inv.reorder_point)', '(reorder point %s).'', trim_scale(inv.on_hand), trim_scale(inv.reorder_point))');
  execute d;
  d := pg_get_functiondef('public.recommend_assignee(text)'::regprocedure);
  d := replace(d, 'where p.active and p.level between 1 and 5 and has_capability(p.id, ''technology.ticket.work'')
  )',
    'where p.active and p.level between 1 and 5 and has_capability(p.id, ''technology.ticket.work'') and person_rank(p.id, a.department_id) < 4
  )');
  d := replace(d, 'where p.id <> best.id and p.active and p.level between 1 and 5 and has_capability(p.id, ''technology.ticket.work'');',
                  'where p.id <> best.id and p.active and p.level between 1 and 5 and has_capability(p.id, ''technology.ticket.work'') and person_rank(p.id, a.department_id) < 4;');
  execute d;
end $$;
select position('person_rank(p.id, a.department_id) < 4' in pg_get_functiondef('public.recommend_assignee(text)'::regprocedure)) > 0 as assignee_ok,
       position('trim_scale(used90)' in pg_get_functiondef('public.recommend_requisition(text)'::regprocedure)) > 0 as rec_ok;
