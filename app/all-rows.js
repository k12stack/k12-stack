// The database answers at most 1,000 rows at a time and doesn't say when there were more. A large district has more
// staff than that, so a full page means "ask for the rest". Tested in app/tests/all-rows.test.mjs.
export const PAGE = 1000;

/** `build()` starts the same request again. `order` keeps the pages in step where the rows carry an id. */
export async function allRows(build) {
  const first = build();
  const asked = first?.url?.searchParams?.has?.('limit') || first?.url?.searchParams?.has?.('offset');
  const answer = await first;
  if (answer.error || asked || !Array.isArray(answer.data) || answer.data.length !== PAGE) return answer;
  const byId = Object.hasOwn(answer.data[0] || {}, 'id'), rows = [];
  for (let from = 0; ; from += PAGE) {
    const next = byId ? build().order('id') : build();
    const { data, error } = await next.range(from, from + PAGE - 1);
    if (error) return { data: null, error };
    rows.push(...(data || []));
    if ((data || []).length < PAGE) return { data: rows, error: null };
  }
}

// Reads that answer one row per person, account, payment or check. Each only reads, so asking again is safe.
export const LONG_READS = new Set(['employee_ids', 'budget_rollup', 'position_projection', 'statement_lines', 'parallel_run_diff',
  'vendor_payments_by_year', 'outstanding_checks', 'deposits_in_transit', 'receivables_aging', 'undeposited_receipts', 'clearing_receipts']);
