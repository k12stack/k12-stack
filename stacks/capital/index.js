// Capital Projects stack, phase 1: programs, funding sources and bond sales, projects, budgets by cost code and
// funding source, commitments from Procurement contracts and POs, and actuals from Finance payments.
// Server functions: supabase/migrations/0007_capital_projects.sql
import { call, rows } from '../shared.js';

export function capital(sb) {
  return {
    saveProgram: ({ id, name, kind = 'Bond', boardAction, electionDate = null }) =>
      call(sb, 'save_capital_program', { p_id: id, p_name: name, p_kind: kind, p_board_action: boardAction, p_election_date: electionDate }),
    saveFundingSource: ({ id, program, name, kind = 'Bond proposition', authorized, purpose, accountKey = null }) =>
      call(sb, 'save_funding_source', { p_id: id, p_program: program, p_name: name, p_kind: kind, p_authorized: authorized,
        p_purpose: purpose, p_account_key: accountKey }),
    recordBondSale: ({ id, fundingSource, saleDate, par, note = null }) =>
      call(sb, 'record_bond_sale', { p_id: id, p_funding_source: fundingSource, p_sale_date: saleDate, p_par: par, p_note: note }),
    saveProject: ({ program, name, locationKey, deliveryMethod, manager = null, starts = null, substantialCompletion = null, id = null, phase = null }) =>
      call(sb, 'save_capital_project', { p_program: program, p_name: name, p_location_key: locationKey, p_delivery_method: deliveryMethod,
        p_manager: manager, p_starts: starts, p_substantial_completion: substantialCompletion, p_id: id, p_phase: phase }),
    setBudget: (project, costCode, fund, amount, reason) =>
      call(sb, 'set_project_budget', { p_project: project, p_cost_code: costCode, p_fund: fund, p_amount: amount, p_reason: reason }),
    transfer: (project, fromCode, toCode, fund, amount, reason) =>
      call(sb, 'transfer_project_budget', { p_project: project, p_from_code: fromCode, p_to_code: toCode, p_fund: fund,
        p_amount: amount, p_reason: reason }),
    requestPurchase: ({ project, costCode, fund, title, accountKey, vendorKey, amount }) =>
      call(sb, 'submit_capital_requisition', { p_project: project, p_cost_code: costCode, p_fund: fund, p_title: title,
        p_account_key: accountKey, p_vendor_key: vendorKey, p_amount: amount }),
    commitContract: ({ contractKey, project, costCode, fund, amount, note = null }) =>
      call(sb, 'commit_contract_to_project', { p_contract_key: contractKey, p_project: project, p_cost_code: costCode,
        p_fund: fund, p_amount: amount, p_note: note }),

    // Reads: every figure clicks through to budget_changes, project_commitments and project_actuals
    projects: (program = null) => rows(sb.from('capital_projects').select('*').order('name'), { program }),
    costSummary: project => rows(sb.from('project_cost_summary').select('*').order('cost_code'), { project }),
    programSummary: program => rows(sb.from('program_summary').select('*').order('funding_source'), { program }),
    budgetHistory: project => rows(sb.from('budget_changes').select('*').order('id'), { project }),
    commitments: project => rows(sb.from('project_commitments').select('*').order('id'), { project }),
    actuals: project => rows(sb.from('project_actuals').select('*').order('id'), { project }),
  };
}
