// K12 Stack Core client.
// Thin wrappers over the server functions in supabase/migrations/0002_core_services.sql.
// The server does every check; nothing here grants or hides authority.
//
// Usage:
//   import { createClient } from '@supabase/supabase-js';
//   import { core } from './core/client.js';
//   const k12 = core(createClient(URL, ANON_KEY));
//   const { allowed, reason } = await k12.authorize('procurement.po.approve', { department: 'maintenance', amount: 18250 });

const EVENT_NAME = /^[a-z][a-z_]*\.[a-z][a-z_]*\.[a-z][a-z_]*$/;
const TASK_KINDS = ['public_information', 'board_question', 'trustee_request', 'other'];
const DONE_STATUSES = ['Records submitted', 'Nothing responsive', 'Done'];

/** SHA-256 of a File, Blob, ArrayBuffer or string, as lowercase hex. */
export async function sha256(data) {
  let buf;
  if (typeof data === 'string') buf = new TextEncoder().encode(data);
  else if (data instanceof ArrayBuffer || ArrayBuffer.isView(data)) buf = data;
  else if (data && typeof data.arrayBuffer === 'function') buf = await data.arrayBuffer();
  else throw new TypeError('sha256 needs a File, Blob, ArrayBuffer or string');
  const digest = await globalThis.crypto.subtle.digest('SHA-256', buf);
  return [...new Uint8Array(digest)].map(b => b.toString(16).padStart(2, '0')).join('');
}

export function core(sb) {
  async function rpc(fn, params) {
    const { data, error } = await sb.rpc(fn, params);
    if (error) throw new Error(`${fn}: ${error.message}`);
    return data;
  }

  return {
    // ----- Authority -----
    /** Check one official action. Refusals are logged on the server. Returns { allowed, reason }. */
    authorize: (action, { department = null, amount = null, creators = [] } = {}) =>
      rpc('authorize', { p_action: action, p_department: department, p_amount: amount, p_creators: creators }),

    /** Hand your approvals (or one action) to someone until an end date (YYYY-MM-DD). */
    delegateAuthority: (to, ends, { action = null, reason = null } = {}) =>
      rpc('delegate_authority', { p_to: to, p_ends: ends, p_action: action, p_reason: reason }),

    setBoardThreshold: (value, boardAction) =>
      rpc('set_board_threshold', { p_value: value, p_board_action: boardAction }),
    setRoleLimit: (role, limit) => rpc('set_role_limit', { p_role: role, p_limit: limit }),
    assignRole: (person, department, role, { supervisor = null, ends = null } = {}) =>
      rpc('assign_role', { p_person: person, p_department: department, p_role: role, p_supervisor: supervisor, p_ends: ends }),
    addAuthorityRule: (action, { person = null, roleMin = null, levelMin = null, note = null } = {}) =>
      rpc('add_authority_rule', { p_action: action, p_person: person, p_role_min: roleMin, p_level_min: levelMin, p_note: note }),

    // ----- Events -----
    /** Publish stack.thing.happened. Pass causedBy to keep the trace. Returns the event id. */
    publish(name, payload = {}, causedBy = null) {
      if (!EVENT_NAME.test(name)) throw new Error(`Event names look like stack.thing.happened (got ${name})`);
      return rpc('publish', { p_name: name, p_payload: payload, p_caused_by: causedBy });
    },
    /** Events waiting for a stack to handle them. */
    async inbox(stack, status = 'Pending') {
      const { data, error } = await sb.from('event_inbox')
        .select('status, note, event:events(id, name, payload, actor, caused_by, created_at)')
        .eq('stack', stack).eq('status', status).order('event_id');
      if (error) throw new Error(`inbox: ${error.message}`);
      return data;
    },
    ack: (eventId, stack, { status = 'Handled', note = null } = {}) =>
      rpc('ack_event', { p_event: eventId, p_stack: stack, p_status: status, p_note: note }),
    /** The chain of events behind this one, oldest first. */
    trace: eventId => rpc('event_trace', { p_event: eventId }),

    // ----- Records -----
    saveRecord: (kind, key, name, { data = {}, ownerStack = null, causedBy = null } = {}) =>
      rpc('save_record', { p_kind: kind, p_key: key, p_name: name, p_data: data, p_owner_stack: ownerStack, p_caused_by: causedBy }),

    // ----- Documents -----
    /** Hash a file in the browser and file it once. Returns { id, reused }. Upload the bytes to Storage separately. */
    async fileDocument(file, { title, kind, storagePath = null, links = [] }) {
      const hash = await sha256(file);
      return rpc('file_document', { p_title: title, p_kind: kind, p_sha256: hash, p_storage_path: storagePath, p_links: links });
    },

    // ----- Tasks -----
    createTask({ kind, title, assignees, details = null, requestor = null, due = null }) {
      if (!TASK_KINDS.includes(kind)) throw new Error(`Task kind must be one of ${TASK_KINDS.join(', ')}`);
      if (!assignees?.length) throw new Error('Assign the task to at least one person.');
      return rpc('create_task', { p_kind: kind, p_title: title, p_assignees: assignees, p_details: details, p_requestor: requestor, p_due: due });
    },
    delegateTask: (assignmentId, to, note = null) =>
      rpc('delegate_task', { p_assignment: assignmentId, p_to: to, p_note: note }),
    completeAssignment(assignmentId, status, { recordsFound = null, note = null } = {}) {
      if (!DONE_STATUSES.includes(status)) throw new Error(`Status must be ${DONE_STATUSES.join(', ')}`);
      return rpc('complete_assignment', { p_assignment: assignmentId, p_status: status, p_records_found: recordsFound, p_note: note });
    },

    // ----- Audit -----
    /** Superintendent or System Architect. Returns { ok, rows_checked, first_broken }. */
    async verifyAuditChain() {
      const rows = await rpc('verify_audit_chain', {});
      return Array.isArray(rows) ? rows[0] : rows;
    },
  };
}
