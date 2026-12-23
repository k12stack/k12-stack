// Facilities stack: work orders (deadlines, escalation, offline retries), parts, assets and preventive
// maintenance, inspections, campus health and FCI, and AI-assisted intake drafts.
// Server functions: supabase/migrations/0003_procurement_finance_facilities.sql and 0004_facilities_operations.sql
import { call, rows } from '../shared.js';

const STATUSES = ['Open', 'Dispatched', 'In progress', 'On hold', 'Completed'];
const PRIORITIES = ['Low', 'Medium', 'High', 'Emergency'];

export function facilities(sb) {
  return {
    /** clientRef: a unique id made on the device, so an offline retry doesn't create a second work order. */
    createWorkOrder: ({ title, detail = null, locationKey = null, assetKey = null, priority = 'Medium',
                        requestedBy = null, channel = 'Web form', assignTo = null, category = null, room = null,
                        clientRef = null, estimatedCost = null }) => {
      if (!PRIORITIES.includes(priority)) throw new Error(`Priority must be one of ${PRIORITIES.join(', ')}`);
      return call(sb, 'create_work_order', { p_title: title, p_detail: detail, p_location_key: locationKey, p_asset_key: assetKey,
        p_priority: priority, p_requested_by: requestedBy, p_channel: channel, p_assign_to: assignTo,
        p_category: category, p_room: room, p_client_ref: clientRef, p_estimated_cost: estimatedCost });
    },
    updateWorkOrder: (id, { status = null, assignTo = null, note = null, priority = null, estimatedCost = null } = {}) => {
      if (status && !STATUSES.includes(status)) throw new Error(`Status must be one of ${STATUSES.join(', ')}`);
      if (priority && !PRIORITIES.includes(priority)) throw new Error(`Priority must be one of ${PRIORITIES.join(', ')}`);
      return call(sb, 'update_work_order', { p_id: id, p_status: status, p_assign_to: assignTo, p_note: note,
        p_priority: priority, p_estimated_cost: estimatedCost });
    },
    /** Takes the part out of stock (Procurement handles the event). Returns { allowed, event, inventory }. */
    issuePart: (workOrder, itemKey, locationKey, qty) =>
      call(sb, 'issue_part', { p_work_order: workOrder, p_item_key: itemKey, p_location_key: locationKey, p_qty: qty }),
    saveAsset: (key, name, { locationKey = null, cost = null, acquired = null, lifeYears = null, source = 'Imported',
                             category = null, make = null, model = null, serial = null, pmIntervalDays = null,
                             nextPm = null, replacementCost = null } = {}) =>
      call(sb, 'save_asset', { p_key: key, p_name: name, p_location_key: locationKey, p_cost: cost, p_acquired: acquired,
        p_life_years: lifeYears, p_source: source, p_category: category, p_make: make, p_model: model, p_serial: serial,
        p_pm_interval_days: pmIntervalDays, p_next_pm: nextPm, p_replacement_cost: replacementCost }),

    // Inspections
    saveInspectionPoint: (template, locationKey, area, assetKey = null) =>
      call(sb, 'save_inspection_point', { p_template: template, p_location_key: locationKey, p_area: area, p_asset_key: assetKey }),
    /** results: { itemId: 'pass' | 'fail' | 'text answer' }. A failure opens follow-up work. */
    recordInspection: (point, results, notes = null) =>
      call(sb, 'record_inspection', { p_point: point, p_results: results, p_notes: notes }),

    // AI intake: the Edge Function drafts (server-side model), the person confirms
    async draftFromSpeech(transcript) {
      const { data, error } = await sb.functions.invoke('wo-intake', { body: { transcript } });
      if (error) throw new Error(`wo-intake: ${error.message}`);
      return data; // { id, suggestion, missing }
    },
    confirmDraft: (draftId, edits = {}, clientRef = null) =>
      call(sb, 'confirm_wo_draft', { p_draft: draftId, p_edits: edits, p_client_ref: clientRef }),
    discardDraft: draftId => call(sb, 'discard_wo_draft', { p_draft: draftId }),

    // The person who asked, hours, vendors and places (0360)
    workOrderJob: id => call(sb, 'work_order_job', { p_id: id }),
    myRequests: () => call(sb, 'my_requests', {}),
    workOrdersPage: (filter = {}, page = 1, size = 50) => call(sb, 'work_orders_list', { p_filter: filter, p_page: page, p_size: size }),
    planWorkOrder: (id, { scheduledFor = null, waitingOn = null } = {}) =>
      call(sb, 'plan_work_order', { p_id: id, p_scheduled_for: scheduledFor, p_waiting_on: waitingOn }),
    replyWorkOrder: (id, body) => call(sb, 'reply_work_order', { p_id: id, p_body: body }),
    reopenWorkOrder: (id, reason) => call(sb, 'reopen_work_order', { p_id: id, p_reason: reason }),
    /** A cost record at the trade's rate. It pays nobody: pay comes from the time clock. */
    logLabor: (id, minutes, { workedOn = null, person = null, note = null, clientRef = null } = {}) =>
      call(sb, 'log_work_order_labor', { p_id: id, p_minutes: minutes, p_worked_on: workedOn, p_person: person, p_note: note, p_client_ref: clientRef }),
    sendToVendor: (id, what, { po = null, contract = null } = {}) =>
      call(sb, 'send_work_to_vendor', { p_id: id, p_po: po, p_contract_key: contract, p_what: what }),
    stock: (place = null) => call(sb, 'stock_app', { p_place_key: place }),
    moveParts: (from, to, lines, note = null) => call(sb, 'move_parts', { p_from_key: from, p_to_key: to, p_lines: lines, p_note: note }),
    countStock: (place, lines, note = null) => call(sb, 'record_stock_count', { p_place_key: place, p_lines: lines, p_note: note }),
    decideCount: (count, approve, note = null) => call(sb, 'decide_stock_count', { p_count: count, p_approve: approve, p_note: note }),
    buildingRegisters: () => call(sb, 'building_registers', {}),

    // Reads (row-level security decides what comes back)
    workOrders: (status = null) => rows(sb.from('work_orders').select('*').order('created_at', { ascending: false }), { status }),
    responseStatus: () => rows(sb.from('work_order_sla').select('*')),
    workOrderCosts: () => rows(sb.from('work_order_costs').select('*')),
    inspectionsDue: () => rows(sb.from('inspections_due').select('*').order('due_on')),
    campusHealth: () => rows(sb.from('campus_health').select('*').order('health')),
    healthHistory: location => rows(sb.from('campus_health_history').select('*').order('taken_on'), { location }),
  };
}
