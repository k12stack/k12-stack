-- Applied to the dev project on 2026-11-28 as migration 20261128233117_hr_hiring_fix_demo_internal.

-- In a demo sandbox the visitor is also acting as staff; an application there is external unless the job is internal-only
do $$
declare def text;
begin
  def := pg_get_functiondef('submit_application(text, text, jsonb, uuid[], text, jsonb, jsonb)'::regprocedure);
  def := replace(def, 'if j.visibility = ''Internal'' and not employee then',
    'if o.kind <> ''district'' and j.visibility <> ''Internal'' then employee := false; end if;' || chr(10) || '  if j.visibility = ''Internal'' and not employee then');
  if position('o.kind <> ''district''' in def) = 0 then raise exception 'patch did not apply'; end if;
  execute def;
end $$;
update applications set internal = false, person = null where app_no = 'A-2026-00009' and org_id in (select id from organizations where kind = 'sandbox');
