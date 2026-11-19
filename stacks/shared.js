// Helpers shared by stack clients. Stacks never call each other; they call Core and their own server functions.
export async function call(sb, fn, params) {
  const { data, error } = await sb.rpc(fn, params);
  if (error) throw new Error(`${fn}: ${error.message}`);
  return data;
}

/** Run a select, adding .eq() for each filter that has a value. */
export async function rows(query, filters = {}) {
  for (const [col, val] of Object.entries(filters)) if (val !== null && val !== undefined) query = query.eq(col, val);
  const { data, error } = await query;
  if (error) throw new Error(error.message);
  return data;
}
