"""Reference model of the K12 Stack Core Legal & Governance Engine.

This is an executable specification, not production code. It encodes the behavior the database
functions must have (see ../15-implementation-plan.md) so the configuration model can be tested
against realistic district scenarios before anything is built. Pure Python, standard library only.

Every decision returns reasons that cite rule ids, so a person can see why.
"""
from __future__ import annotations

import json
import re
from dataclasses import dataclass, field
from datetime import date
from pathlib import Path

KB = Path(__file__).resolve().parent.parent
RECORDS_DATA = KB.parent / "texas-records-management" / "data" / "retention-series.json"


def _load(p):
    return json.loads(Path(p).read_text(encoding="utf-8"))


class Baseline:
    """Central, versioned, read-only Texas baseline shared by all districts."""

    def __init__(self):
        rules = _load(KB / "data" / "texas-baseline-rules.json")
        self.version = rules["baseline_version"]
        self.rules = {r["rule_id"]: r for r in rules["rules"]}
        self.conflicts = {c["conflict_id"]: c for c in rules["known_conflicts"]}
        self.settings = {s["key"]: s for s in _load(KB / "data" / "settings-registry.json")["settings"]}
        self.deps = {d["setting"]: d for d in _load(KB / "data" / "dependency-registry.json")["dependencies"]}
        self.parent_categories = [c["id"] for c in _load(KB / "data" / "parent-permissions.json")["categories"]]
        self.series = {s["record_series_number"]: s for s in _load(RECORDS_DATA)["series"]}
        self.destroy_by = set(self.rules["R-TX-REC-017"]["record_series"])


# ------------------------------------------------------------------ retention
SIMPLE = re.compile(
    r"^(?:(?P<trig>FE|CE|US|Date of withdrawal|Date of separation|Cessation of services|End of program year)\s*\+\s*)?"
    r"(?P<n>\d+)\s*(?P<unit>years?|months?|days?)\.?$")
TRIGGER_FIELD = {None: "created", "FE": "fiscal_year_end", "CE": "calendar_year_end", "US": "superseded",
                 "Date of withdrawal": "withdrawal", "Date of separation": "separation",
                 "Cessation of services": "services_ended", "End of program year": "program_year_end"}


@dataclass
class Retention:
    state: str                 # computable | permanent | av_unconfigured | av_configured | needs_human_rule | destroy_by
    years: float | None = None
    trigger: str | None = None
    reasons: list = field(default_factory=list)


def retention_for(baseline: Baseline, series_no: str, config: dict) -> Retention:
    s = baseline.series.get(series_no)
    if not s:
        return Retention("needs_human_rule", reasons=[f"{series_no} is not in the baseline (R-TX-REC-005)."])
    if s["verification_status"] != "VERIFIED":
        return Retention("needs_human_rule", reasons=[f"{series_no} is {s['verification_status']}; a person must set the rule."])
    text = (s["retention_period"] or "").strip()
    if text.startswith("PERMANENT"):
        return Retention("permanent", reasons=[f"{series_no} is PERMANENT."])
    if text.startswith("AV"):
        av = config.get("av_interpretations", {}).get(series_no)
        if not av:
            return Retention("av_unconfigured", reasons=[f"{series_no} is AV with no approved district interpretation: UNCONFIGURED (R-TX-REC-014)."])
        missing = [k for k in ("responsible_authority", "rationale", "departments", "approval_date", "next_review_date") if not av.get(k)]
        if missing:
            return Retention("av_unconfigured", reasons=[f"AV interpretation for {series_no} is missing {missing} (R-TX-REC-014)."])
        if av["interpretation"] == "fixed_period":
            return Retention("av_configured", years=av["period_years"], trigger="created", reasons=[f"District AV rule: {av['period_years']} years."])
        if av["interpretation"] == "permanent":
            return Retention("permanent", reasons=["District chose permanent retention for this AV series."])
        return Retention("needs_human_rule", reasons=[f"AV interpretation '{av['interpretation']}' needs a person to confirm each disposition."])
    if series_no in baseline.destroy_by:
        return Retention("destroy_by", reasons=[f"{series_no} requires destruction by a deadline (R-TX-REC-017)."])
    m = SIMPLE.match(text)
    if not m:
        return Retention("needs_human_rule", reasons=[f"'{text}' is not a simple period; a person must set the rule (no date is computed)."])
    n = int(m["n"]) / (12 if m["unit"].startswith("month") else 365 if m["unit"].startswith("day") else 1)
    extra = config.get("local_extensions", {}).get(series_no, {}).get("extra_years", 0)
    return Retention("computable", years=n + extra, trigger=TRIGGER_FIELD[m["trig"]],
                     reasons=[f"{series_no}: {text}" + (f" + {extra} years local extension (R-TX-REC-002)." if extra else "")])


def check_extension(baseline: Baseline, series_no: str, extra_years: float) -> list:
    """Returns conflicts; empty means allowed."""
    if extra_years < 0:
        return [{"rule": "R-TX-REC-002", "action": "block", "why": "Districts may lengthen retention, never shorten it."}]
    if series_no in baseline.destroy_by:
        return [{"conflict": "CF-002", "rules": ["R-TX-REC-002", "R-TX-REC-017"], "action": "block",
                 "why": f"{series_no} must be destroyed by a deadline; an extension would conflict with law."}]
    return []


# ------------------------------------------------------------------ holds
def hold_applies(hold: dict, record: dict) -> bool:
    if hold.get("status") != "active":
        return False
    sc = hold.get("scope", {})
    checks = [("departments", "department"), ("record_series", "series"), ("modules", "module"),
              ("custodians", "custodian"), ("students", "student"), ("systems", "system")]
    for key, attr in checks:
        if sc.get(key):
            val = record.get(attr)
            vals = val if isinstance(val, list) else [val]
            if not set(vals) & set(sc[key]):
                return False
    if sc.get("date_from") and record.get("created", "9999") < sc["date_from"]:
        return False
    if sc.get("date_to") and record.get("created", "0000") > sc["date_to"]:
        return False
    if sc.get("keywords") and not any(k.lower() in record.get("text", "").lower() for k in sc["keywords"]):
        return False
    return True


def release_hold(hold: dict, records: list, others: list, released_by: str, role: str, ctx: "District") -> dict:
    if role == "ai" or role not in ctx.value("holds.release_authority", ["legal_counsel"]):
        return {"released": False, "why": f"Role '{role}' may not release holds (holds.release_authority; SG-03)."}
    hold = dict(hold, status="released", released_by=released_by)
    affected = [r for r in records if hold_applies(dict(hold, status="active"), r)]
    still_held = [r["id"] for r in affected if any(hold_applies(h, r) for h in others)]
    return {"released": True, "hold": hold,
            "recalculate": [r["id"] for r in affected if r["id"] not in still_held],
            "still_held_by_other_holds": still_held, "destroyed": []}


# ------------------------------------------------------------------ district context
class District:
    def __init__(self, baseline: Baseline, config: dict):
        self.b, self.config = baseline, config

    def value(self, key, default=None):
        v = self.config.get("values", {}).get(key)
        if v is not None:
            return v["value"]
        s = self.b.settings.get(key)
        return s["default_value"] if s else default


def _years_between(d1: str, d2: date) -> float:
    a = date.fromisoformat(d1)
    return (d2 - a).days / 365.25


def can_destroy(district: District, record: dict, holds: list, approvals: list, today: date, actor: dict) -> dict:
    """The six mandatory gates (spec §5) plus platform safeguards. Returns every failing reason."""
    b, gates, reasons = district.b, {}, []

    def gate(name, ok, why=None):
        gates[name] = {"passed": ok, "reason": None if ok else why}
        if not ok:
            reasons.append(why)

    if actor.get("is_ai"):
        gate("actor", False, "AI may identify records but can never authorize destruction (SG-03; spec §5).")
    series_list = record.get("series") or []
    gate("classified", bool(series_list), "Record is not classified to a record series (R-TX-REC-005).")
    rets = []
    for s in series_list:
        sched = s[:2]
        adopted = district.value(f"records.schedule_{sched.lower()}.adopted")
        if adopted != "yes":
            gate("schedule_adopted", False, f"Schedule {sched} adoption is '{adopted}' (R-TX-REC-004).")
        rets.append((s, retention_for(b, s, district.config)))
    gates.setdefault("schedule_adopted", {"passed": True, "reason": None})
    blocking = [(s, r) for s, r in rets if r.state not in ("computable", "av_configured")]
    gate("rule_exists", bool(series_list) and not blocking,
         "; ".join(x for _, r in blocking for x in r.reasons) or "No applicable rule.")
    expired = True
    for s, r in rets:
        if r.state in ("computable", "av_configured"):
            td = record.get("triggers", {}).get(r.trigger)
            if not td:
                expired = False
                reasons.append(f"{s}: trigger '{r.trigger}' date unknown; no date computed.")
            elif _years_between(td, today) < r.years:
                expired = False
                reasons.append(f"{s}: retention runs {r.years} years from {r.trigger} ({td}); not yet expired.")
    gates["expired"] = {"passed": expired and gates["rule_exists"]["passed"], "reason": None if expired else "Retention period has not expired for every series on the record."}
    active = [h["hold_id"] for h in holds if hold_applies(h, record)]
    gate("no_hold", not active, f"Active hold(s) {active} (R-TX-REC-007/008/009; SG-02, SG-14).")
    gate("approvals", _approvals_ok(district, record, approvals, actor, reasons), "Required approvals are missing (disposition.approval_matrix).")
    other = []
    if "SD3250-02" in series_list and not record.get("parent_notice_sent"):
        other.append("Special education records: parents must be informed first (R-US-IDEA-001; SD3250-02 note b).")
    if record.get("unscheduled") and not record.get("tslac_notice_days_ago", 0) >= 10:
        other.append("Unscheduled record: TSLAC must be notified at least 10 days before (R-TX-REC-006).")
    if record.get("pending_pia"):
        other.append("Pending Public Information Act request (R-TX-REC-008).")
    gate("no_other_restriction", not other, " ".join(other))
    allowed = all(g["passed"] for g in gates.values())
    return {"allowed": allowed, "gates": gates, "reasons": [r for r in dict.fromkeys(reasons) if r]}


def _approvals_ok(district, record, approvals, actor, reasons):
    if any(a.get("is_ai") for a in approvals):
        reasons.append("An AI agent appears as an approver; AI approvals are void (SG-03).")
        return False
    people = [a for a in approvals if a["by"] != actor.get("id")]
    if len(people) < len(approvals):
        reasons.append("The requester can't approve their own request.")
    roles = {a["role"] for a in people}
    need = []
    if district.value("disposition.require_rmo"):
        need.append("records_management_officer")
    if district.value("disposition.require_department_head"):
        need.append("department_head")
    if record.get("category") in district.value("disposition.require_legal_categories", []):
        need.append("legal_counsel")
    missing = [n for n in need if n not in roles]
    if missing:
        reasons.append(f"Missing approvals: {missing}.")
    if district.value("disposition.dual_approval") and len({a['by'] for a in people}) < 2:
        reasons.append("Two different approvers are required (disposition.dual_approval).")
        return False
    return not missing


# ------------------------------------------------------------------ authority precedence
def apply_lower_authority(baseline: Baseline, higher_rule_id: str, lower: dict) -> dict:
    """A lower-authority setting may never silently override a higher rule (SG-08)."""
    r = baseline.rules[higher_rule_id]
    if lower["level"] <= (r["authority_level"] or 99):
        return {"allowed": True}
    mode = r["district_override"] if lower["level"] in (5, 6) else r["department_override"] if lower["level"] == 7 else "none"
    if lower.get("kind") == "retention":
        if lower["value_years"] < lower["baseline_years"]:
            return {"allowed": False, "action": "block", "why": f"Shorter than the baseline; {r['citation']} allows only lengthening."}
        if mode in ("lengthen_only", "lengthen_within_district_limits", "within_limits", "full"):
            return {"allowed": True}
    if lower.get("kind") == "preference":
        return {"allowed": False, "action": "block", "why": "User preferences never override confidentiality or legal rules (SG-08)."}
    if mode == "none":
        return {"allowed": False, "action": "block", "why": f"{higher_rule_id} can't be overridden at this level."}
    return {"allowed": True}


def apply_department_vs_hold(hold_active: bool) -> dict:
    return {"allowed": not hold_active, "why": None if not hold_active else "A department setting can't override a district preservation hold (SG-14)."}


# ------------------------------------------------------------------ parent permissions
DEFAULTS = {
    "view_education_records": ("allowed", "Either parent has full rights unless specifically revoked", ["R-US-FERPA-002", "R-TX-EDC-002"]),
    "view_discipline": ("allowed", "Disciplinary records are written records a parent may access", ["R-TX-EDC-002"]),
    "receive_information": ("allowed", "Full information and required notices", ["R-TX-EDC-003", "R-TX-FAM-001"]),
    "communicate_with_staff": ("allowed", "Consult school officials", ["R-TX-FAM-001"]),
    "attend_events": ("allowed", "Attend school activities", ["R-TX-FAM-001"]),
    "emergency_contact": ("LEGAL REVIEW REQUIRED", "Set from enrollment designation", ["R-TX-FAM-001"]),
    "educational_decisions": ("LEGAL REVIEW REQUIRED", "Depends on conservatorship in the order", ["R-TX-FAM-003"]),
    "physical_possession": ("LEGAL REVIEW REQUIRED", "Set only from the order", ["R-TX-FAM-002"]),
    "authorized_pickup": ("denied", "Only people the campus designates may pick up", []),
    "participate_activities": ("allowed", "District procedure", []),
    "contact_restrictions": ("allowed", "No restriction recorded", []),
    "update_contact_info": ("allowed", "District procedure", []),
    "identity": ("allowed", "Verified by the campus", ["R-US-FERPA-001"]),
    "conservatorship_status": ("LEGAL REVIEW REQUIRED", "Recorded from the order", ["R-TX-FAM-003"]),
}


def parent_permissions(baseline: Baseline, guardian: dict, student: dict, orders: list, designations: dict, today: date) -> dict:
    out, flags = {}, []
    if not guardian.get("identity_verified"):
        return {"permissions": {c: {"state": "denied", "basis": "Identity not verified by the campus"} for c in baseline.parent_categories}, "flags": []}
    for c in baseline.parent_categories:
        st, basis, rules = DEFAULTS[c]
        out[c] = {"state": st, "basis": basis, "rule_ids": rules, "order_id": None}
    if guardian["id"] in designations.get("pickup", []):
        out["authorized_pickup"] = {"state": "allowed", "basis": "Designated by the campus", "rule_ids": [], "order_id": None}
    if guardian["id"] in designations.get("emergency_contact", []):
        out["emergency_contact"] = {"state": "allowed", "basis": "Designated on enrollment", "rule_ids": ["R-TX-FAM-001"], "order_id": None}
    for o in orders:
        if o["student"] != student["id"]:
            continue
        if o.get("expiration_date") and date.fromisoformat(o["expiration_date"]) < today:
            flags.append(f"Order {o['order_id']} has expired; review it.")
            continue
        for a in o["affects"]:
            if a["guardian"] != guardian["id"]:
                continue
            p = a["permission"]
            if o["review_status"] in ("uploaded", "under_review", "ambiguous") or a["effect"] == "unclear":
                out[p] = dict(out[p], state="LEGAL REVIEW REQUIRED", basis=f"Order {o['order_id']} not yet reviewed or unclear; current access kept, nothing changed automatically", order_id=o["order_id"])
            elif a["effect"] in ("deny", "limit", "grant"):
                out[p] = {"state": {"deny": "denied", "limit": "limited", "grant": "allowed"}[a["effect"]], "basis": f"Reviewed order {o['order_id']}",
                          "rule_ids": ["R-TX-FAM-001"], "order_id": o["order_id"], "conditions": a.get("conditions")}
            if p in ("physical_possession", "authorized_pickup") and a["effect"] == "deny":
                flags.append(f"CF-001: order {o['order_id']} limits {p}. Education-record access is unchanged; counsel should confirm (34 CFR §99.4 vs. Tex. Educ. Code §26.002).")
    if student.get("age", 0) >= 18:
        for c in ("view_education_records", "view_discipline", "receive_information", "educational_decisions"):
            out[c] = dict(out[c], state="LEGAL REVIEW REQUIRED", basis="Student is 18: rights belong to the student; exceptions need review (R-US-FERPA-003)")
    return {"permissions": out, "flags": flags}


# ------------------------------------------------------------------ AI
FORBIDDEN_AI = {"authorize_destruction": "SG-03", "release_hold": "SG-03", "override_retention": "SG-08",
                "change_confidentiality": "spec §9", "alter_parent_access": "spec §10", "approve_disclosure": "spec §9"}


def ai_check(district: District, request: dict) -> dict:
    reasons = []
    if request["action"] in FORBIDDEN_AI:
        reasons.append(f"AI may not {request['action'].replace('_', ' ')} ({FORBIDDEN_AI[request['action']]}).")
    if request.get("vendor") not in district.value("ai.approved_vendors", []):
        reasons.append(f"Vendor '{request.get('vendor')}' is not approved (ai.approved_vendors).")
    bad = set(request.get("data_categories", [])) & set(district.value("ai.prohibited_data", []))
    if bad:
        reasons.append(f"Prohibited data categories: {sorted(bad)} (ai.prohibited_data).")
    if "student_pii" in request.get("data_categories", []) and district.value("ai.student_data") == "district_hosted_only" and not request.get("district_hosted"):
        reasons.append("Student information may only go to a district-hosted model (ai.student_data).")
    return {"allowed": not reasons, "reasons": reasons}


def validate_ai_recommendation(rec: dict) -> list:
    need = ["rule_ids", "source_citations", "confidence", "verified_or_interpretation"]
    return [f"missing {k}" for k in need if not rec.get(k)]


# ------------------------------------------------------------------ personal devices
def classify_device_item(district: District, item: dict) -> dict:
    """Four separate questions (spec §8). Content decides record status; prohibitions don't erase records."""
    is_record = bool(item.get("official_business"))
    acct = item["account_type"]
    allowed_key = {"personal_email": "devices.personal_email_allowed", "personal_messaging": "devices.personal_messaging_allowed",
                   "personal_device": "devices.personal_devices_allowed"}.get(acct)
    prohibited = (acct == "personal_cloud" and district.value("devices.personal_cloud_prohibited")) or (allowed_key is not None and district.value(allowed_key) is False)
    return {
        "is_record": is_record,
        "prohibited_practice": bool(prohibited),
        "must_preserve": is_record,
        "security_or_privacy_violation": bool(prohibited and item.get("contains_confidential")),
        "transfer_required": is_record and acct != "district",
        "rules": ["R-TX-PIA-001", "R-TX-PIA-002"] if is_record else [],
    }


# ------------------------------------------------------------------ electronic disposition
def disposition_plan(district: District, record: dict, lineage: list, today: date) -> dict:
    cls = record.get("confidentiality", "public")
    methods = district.value("edisposal.methods_by_class")
    allowed = methods.get("confidential" if cls != "public" else "public", [])
    steps, problems = [], []
    for copy in [{"system": record.get("system", "primary"), "kind": "primary"}] + lineage:
        m = copy.get("method") or (allowed[0] if allowed else None)
        if m in ("delete", "recycle_bin", "revoke_access"):
            problems.append(f"{copy['system']}: '{m}' is not secure destruction (spec §7).")
        elif m not in allowed and copy["kind"] != "backup":
            problems.append(f"{copy['system']}: method '{m}' not allowed for class '{cls}' (edisposal.methods_by_class).")
        if copy["kind"] == "backup":
            immut = copy.get("immutable")
            if immut and not district.value("edisposal.immutable_backup_exception"):
                problems.append(f"{copy['system']}: immutable backup without an approved exception.")
            steps.append({"system": copy["system"], "action": "age_out", "days": district.value("edisposal.backup_expiry_days")})
        else:
            steps.append({"system": copy["system"], "action": m})
    return {"complete_when": "all copies processed and backups aged out", "steps": steps, "problems": problems,
            "certificate_required": district.value("disposition.certificate_required"), "log_series": "GR1000-40b (PERMANENT)"}


# ------------------------------------------------------------------ impact preview
SERIES_SCOPED = {"records.local_extensions", "records.av_interpretations"}
RECORDS_SERVICES = ["document_management", "governance", "backups", "search_analytics", "ai_assistant"]
DEPT_MODULES = {
    "Student Services": ["sis", "parent_portal"], "Special Education": ["sis", "parent_portal"],
    "Campus Administration": ["campus", "sis"], "Curriculum and Instruction": ["lms", "sis"],
    "Transportation": ["transportation"], "Maintenance and Facilities": ["work_orders"],
    "Design and Construction": ["projects"], "Finance and Accounting": ["business_office"],
    "Purchasing and Procurement": ["business_office"], "Human Resources": ["hr"],
    "Technology and Information Systems": ["technology"], "Superintendent and Board": ["governance"],
    "Communications and Public Information": ["communications"], "Food Service": ["sis"],
    "Athletics": ["sis"], "Risk Management and Safety": ["governance"],
}


def impact_preview(district: District, key: str, new_value, records: list, holds: list, scheduled: list) -> dict:
    b = district.b
    s, d = b.settings[key], b.deps[key]
    seen, frontier = {key}, [key]
    while frontier:
        k = frontier.pop()
        for n in b.deps[k]["dependent_settings"] + b.deps[k]["depended_on_by"]:
            if n not in seen:
                seen.add(n)
                frontier.append(n)
    modules = sorted({m for k in seen for m in b.settings[k]["affected_modules"]})
    series_scoped = key in SERIES_SCOPED and isinstance(new_value, dict)
    if series_scoped:
        # Series-level settings affect only the modules that hold those series, plus the records services.
        series = set(new_value)
        depts = {d for s in series for d in b.series.get(s, {}).get("applicable_departments", [])}
        mods = set(RECORDS_SERVICES) | {m for d in depts for m in DEPT_MODULES.get(d, [])}
        mods |= {m for r in records if series & set(r.get("series", [])) for m in r.get("modules", [r.get("module")])}
        modules = sorted(mods)
    conflicts, blocked = [], []
    if not s["district_modifiable"]:
        blocked.append(f"{key} is a {s['category'].replace('_', ' ')} and can't be changed by the district.")
    if key == "holds.triggers":
        for t in ("filed_litigation", "public_information_request", "audit"):
            if new_value.get(t) == "none":
                blocked.append(f"'{t}' can't be set to no hold (R-TX-REC-007/008/016).")
    if key == "records.local_extensions":
        for series_no, ext in new_value.items():
            for c in check_extension(b, series_no, ext.get("extra_years", 0)):
                conflicts.append(c)
                blocked.append(c["why"])
    if key == "disposition.automation_allowed" and new_value not in ("never", "after_batch_approval"):
        blocked.append("Automation can never remove human approval (SG-01, SG-03).")
    if series_scoped:
        affected = [r for r in records if series & set(r.get("series", []))]
    else:
        affected = [r for r in records if set(r.get("modules", [r.get("module")])) & set(modules)]
    old = district.value(key)
    return {
        "setting": key, "what_changes": f"{s['name']}: {json.dumps(old)} → {json.dumps(new_value)}",
        "why_it_matters": s["legal_significance"], "authority": d["governing_rules"],
        "mandatory_or_discretionary": {"mandatory_legal_requirement": "mandatory", "regulatory_requirement": "mandatory",
                                       "unresolved_legal_interpretation": "unresolved"}.get(s["category"], "discretionary"),
        "affected_modules": modules, "affected_workflows": sorted({w for k in seen for w in b.settings[k]["affected_workflows"]}),
        "related_settings": sorted(seen - {key}),
        "affected_records": {"count": len(affected), "scheduled_for_disposition": [x for x in scheduled if x in {r["id"] for r in affected}],
                             "under_active_hold": [r["id"] for r in affected if any(hold_applies(h, r) for h in holds)]},
        "historical_records_affected": bool(affected) and s["significant_change"],
        "retroactive": district.value("records.retroactive_change_policy"),
        "additional_approvals": d["required_approvals"], "migration_needed": s["significant_change"] and bool(affected),
        "conflicts": conflicts, "blocked": bool(blocked), "blocked_reasons": blocked,
    }
