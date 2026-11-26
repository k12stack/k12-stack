// People (Human Resource Stack) client: thin wrappers over the server functions in 0016_hr.sql, 0019_hr_leave.sql and 0020_hr_time.sql.
// Every call is checked on the server; a refusal comes back as { allowed: false, reason }.
export const people = sb => {
  const call = (fn, args) => sb.rpc(fn, args).then(({ data, error }) => { if (error) throw new Error(error.message); return data; });
  return {
    saveCalendar: (code, schoolYear, name, firstDay, lastDay, holidays = [], firstPay = null) =>
      call('save_work_calendar', { p_code: code, p_school_year: schoolYear, p_name: name, p_first_day: firstDay, p_last_day: lastDay, p_holidays: holidays, p_first_pay: firstPay }),
    savePosition: (code, title, o = {}) => call('save_position', { p_code: code, p_title: title, p_campus_key: o.campus ?? null, p_department: o.department ?? null,
      p_calendar_code: o.calendar ?? null, p_fte: o.fte ?? 1, p_account_key: o.account ?? null, p_credential_type: o.credential ?? null,
      p_pay_grade: o.grade ?? null, p_status: o.status ?? null, p_reports_to_code: o.reportsTo ?? null }),
    hire: (person, positionCode, starts, o = {}) => call('hire_employee', { p_person: person, p_position_code: positionCode, p_starts: starts,
      p_employment_type: o.employment ?? 'Full time', p_pay_type: o.payType ?? 'Salaried', p_flsa: o.flsa ?? 'Exempt' }),
    separate: (person, lastDay, reason = null) => call('terminate_employee', { p_person: person, p_last_day: lastDay, p_reason: reason }),
    enterPayRate: (person, calendarCode, effective, basis, { annual = null, hourly = null, position = null } = {}) =>
      call('enter_pay_rate', { p_person: person, p_calendar_code: calendarCode, p_effective: effective, p_basis: basis, p_annual: annual, p_hourly: hourly, p_position_code: position }),
    approvePayRate: id => call('approve_pay_rate', { p_id: id }),
    explainPay: (id = null) => call('pay_explainer', { p_id: id }),
    saveCredential: (person, type, o = {}) => call('save_credential', { p_person: person, p_type: type, p_number: o.number ?? null, p_issued: o.issued ?? null,
      p_expires: o.expires ?? null, p_cpe_hours: o.cpe ?? null, p_document: o.document ?? null, p_id: o.id ?? null }),
    verifyCredential: id => call('verify_credential', { p_id: id }),
    recordClearance: (person, checkedOn, result, kind = 'Fingerprint (FAST)') => call('record_background_check', { p_person: person, p_checked_on: checkedOn, p_result: result, p_kind: kind }),
    completeOnboarding: (id, note = null) => call('complete_onboarding_item', { p_id: id, p_note: note }),
    myHr: () => call('my_hr', {}),
    requestAbsence: (person, leaveType, starts, o = {}) => call('request_absence', { p_person: person, p_leave_type: leaveType, p_starts: starts,
      p_ends: o.ends ?? null, p_partial_days: o.partial ?? null, p_use_order: o.useOrder ?? null, p_note: o.note ?? null, p_event_date: o.eventDate ?? null }),
    approveAbsence: (id, note = null) => call('approve_absence', { p_id: id, p_note: note }),
    denyAbsence: (id, note) => call('deny_absence', { p_id: id, p_note: note }),
    withdrawAbsence: (id, note = null) => call('withdraw_absence', { p_id: id, p_note: note }),
    grantLeave: (schoolYear, person = null) => call('grant_annual_leave', { p_school_year: schoolYear, p_person: person }),
    adjustLeave: (person, leaveType, days, note, kind = 'Adjustment', schoolYear = null) =>
      call('adjust_leave', { p_person: person, p_leave_type: leaveType, p_days: days, p_note: note, p_kind: kind, p_school_year: schoolYear }),
    explainAbsence: id => call('leave_explainer', { p_id: id }),
    myLeave: (person = null) => call('my_leave', { p_person: person }),
    registerClock: (name, campus = null) => call('register_time_clock', { p_name: name, p_campus_key: campus }),
    retireClock: id => call('retire_time_clock', { p_id: id }),
    setPin: (pin, person = null) => call('set_time_pin', { p_pin: pin, p_person: person }),
    kioskPunch: (clock, key, employeeId, pin) => call('kiosk_punch', { p_clock: clock, p_key: key, p_employee_id: employeeId, p_pin: pin }),
    punch: (kind = null) => call('punch', { p_kind: kind }),
    correctPunch: (person, at, kind, reason) => call('correct_punch', { p_person: person, p_at: at, p_kind: kind, p_reason: reason }),
    voidPunch: (id, reason) => call('void_punch', { p_id: id, p_reason: reason }),
    submitTimesheet: (weekStart = null) => call('submit_timesheet', { p_week: weekStart }),
    approveTimesheet: (id, note = null) => call('approve_timesheet', { p_id: id, p_note: note }),
    returnTimesheet: (id, note) => call('return_timesheet', { p_id: id, p_note: note }),
    reopenTimesheet: (id, reason) => call('reopen_timesheet', { p_id: id, p_reason: reason }),
    explainTimesheet: id => call('timesheet_explainer', { p_id: id }),
    myTime: () => call('my_time', {}),
  };
};
