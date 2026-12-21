// Removing a person's second-step factors after two administrators approved a reset (migration 0288).
// Plain JavaScript, so Node tests it as Deno runs it; index.ts wires it to Supabase.
//
//   serviceRpc(name, args)       with the service key: _mfa_resets_due, _mfa_reset_done
//   listFactors(userId)          Supabase Auth admin API: the account's factors ([{id}])
//   deleteFactor(userId, id)     Supabase Auth admin API: remove one
//
// A reset is marked done only when every factor is gone; otherwise it stays approved and the next run tries again
// (the database's schedule runs every 10 minutes while one waits). Nothing about the person is logged.

import { kickAllowed } from '../_shared/kick.js';

/** The route: only the database (x-k12-kick) starts it. */
export async function resetRoute(headers, kickSecret, deps) {
  if (!kickAllowed(headers, kickSecret)) return { status: 401, out: { error: 'Only the database starts this.' } };
  return { status: 200, out: await removeFactors(deps) };
}

export async function removeFactors({ serviceRpc, listFactors, deleteFactor }) {
  const due = await serviceRpc('_mfa_resets_due', {});
  const out = { resets: 0, done: 0, factors_removed: 0, failed: 0 };
  for (const r of Array.isArray(due) ? due : []) {
    out.resets += 1;
    try {
      const factors = await listFactors(r.auth_user_id);
      for (const f of factors || []) { await deleteFactor(r.auth_user_id, f.id); out.factors_removed += 1; }
      const left = await listFactors(r.auth_user_id);
      if ((left || []).length) throw new Error('factors left');
      if (await serviceRpc('_mfa_reset_done', { p_reset: r.id })) out.done += 1;
    } catch {
      out.failed += 1;
    }
  }
  return out;
}
