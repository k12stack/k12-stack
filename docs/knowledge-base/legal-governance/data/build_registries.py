#!/usr/bin/env python3
"""Build the legal and governance engine's machine-readable registries.

Outputs (all in this folder):
  modules.json               module catalog the engine maps impacts onto
  texas-baseline-rules.json  Texas + federal baseline legal rules (central, versioned, read-only to districts)
  settings-registry.json     every legal/governance setting a district configures, with explanations
  dependency-registry.json   derived: setting -> dependent settings, modules, workflows, approvals, migration, rollback
  parent-permissions.json    independent parent/guardian permission categories and their legal bases
  platform-safeguards.json   the non-negotiable safeguards (architecture, not district-configurable)

Run:   python3 docs/knowledge-base/legal-governance/data/build_registries.py
Check: python3 docs/knowledge-base/legal-governance/data/build_registries.py --check

Nothing here is legal advice. Statuses follow ../14-legal-review-and-verification.md.
"""
import json
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
SRC = json.loads((HERE.parent / "sources" / "source-library.json").read_text(encoding="utf-8"))
SOURCES = {s["id"]: s for s in SRC["sources"]}
VERIFIED_ON = "2026-11-29"          # the day the first baseline's rules were read
FIRST_BASELINE = "TX-2026.11.0"
PIA_VERSION = "TX-2026.12.0"        # 2026-12-07: chapter 552's procedures added (pia_procedures.py); every earlier rule carried forward unchanged
BASELINE_VERSION = "TX-2026.12.1"   # 2026-12-09: educator appraisal added (appraisal_procedures.py); every earlier rule carried forward unchanged
PIA_READ_ON = "2026-12-07"
APR_READ_ON = "2026-12-09"

# ---------------------------------------------------------------- authority hierarchy
AUTHORITY_LEVELS = {
    "federal_law": 1, "federal_regulation": 1,
    "state_law": 2, "state_regulation": 2,
    "court_order": 3,
    "regulatory_requirement": 4, "regulatory_guidance": 4,
    "board_policy": 5,
    "administrative_regulation": 6,
    "department_procedure": 7,
    "user_preference": 8,
    "technical_standard": None,   # informs methods; never outranks law or policy
}

# ---------------------------------------------------------------- modules
MODULES = [
    ("core", "Core", "live", "Identity, authority, settings, events, documents, tasks, audit"),
    ("business_office", "Business and Finance", "live", "Accounting, purchasing, accounts payable"),
    ("work_orders", "Work Order", "live", "Maintenance and facilities work"),
    ("facility_rentals", "Facility Rental", "live", "Building use and rentals"),
    ("projects", "Project Management", "live", "Capital and construction projects"),
    ("hr", "Human Resource", "live", "Personnel, hiring, leave, time"),
    ("technology", "Information Technology", "live", "Inventory, network, cybersecurity"),
    ("campus", "Campus", "live", "Campus structure, staff, substitutes"),
    ("governance", "Board and Governance", "coming_soon", "Board, policy, PIA requests, records management"),
    ("public_information", "Public Information", "live", "Public information requests under Gov't Code chapter 552: intake, dates, steps, the legal screen"),
    ("communications", "Communications", "coming_soon", "Public communications, social media"),
    ("transportation", "Transportation", "coming_soon", "Routes, riders, buses, bus video"),
    ("energy", "Energy Management", "coming_soon", "Utilities and energy"),
    ("sis", "Student Information System", "planned", "Enrollment, grades, attendance, discipline, health"),
    ("lms", "Learning Management System", "planned", "Courses, assignments, gradebook, lessons"),
    ("parent_portal", "Parent Portal", "planned", "Family access, messages, fees"),
    ("document_management", "Document Management", "planned", "Files, classification, retention, disposition"),
    ("messaging", "Email, SMS and in-app messaging", "live", "email-send, sms-send outbox; in-app messages"),
    ("ai_assistant", "AI Assistant", "planned", "Server-side AI drafting, search, summaries"),
    ("search_analytics", "Search and Analytics", "planned", "Indexes, dashboards, reports"),
    ("integrations", "Integrations", "planned", "SIS/ERP/LMS sync, Microsoft 365, Google, Canva, Claude"),
    ("backups", "Backups and Archives", "planned", "Backups, replicas, exports, archives"),
    ("identity_devices", "Authentication and Devices", "live", "Sign-in, MFA, device and session policy"),
    ("elevate", "Elevate", "live", "Educator appraisal and professional growth: frameworks, visits, evidence, ratings, growth plans"),
]
ALL = [m[0] for m in MODULES]

# ---------------------------------------------------------------- rules
def rule(rid, name, domain, authority_type, citation, sources, description, significance, consequence,
         interpretation, status, *, config="fixed", settings=(), default=None, allowed=None, required=True,
         district_override="none", department_override="none", legal_review=False, depends=(),
         modules=(), departments=("All",), series=(), enforcement="block", audit="Log every evaluation that blocks or allows an action.",
         effective=None):
    src = [SOURCES[s] for s in sources]
    return {
        "rule_id": rid, "rule_name": name, "jurisdiction": "US-TX" if rid.startswith("R-TX") else ("US" if rid.startswith("R-US") else "Technical"),
        "legal_domain": domain, "applicable_departments": list(departments), "applicable_modules": list(modules),
        "record_series": list(series), "authority_type": authority_type, "authority_level": AUTHORITY_LEVELS[authority_type],
        "citation": citation, "source_ids": list(sources), "source_url": src[0]["url"], "source_revision_date": src[0]["revision"],
        "last_verified_date": VERIFIED_ON, "effective_date": effective, "superseded_date": None,
        "description": description, "legal_significance": significance, "operational_consequence": consequence,
        "legal_interpretation": interpretation, "configuration_type": config, "setting_keys": list(settings),
        "default_value": default, "allowed_values": allowed, "required": required,
        "district_override": district_override, "department_override": department_override,
        "legal_review_required": legal_review, "verification_status": status, "dependencies": list(depends),
        "downstream_impacts": list(modules), "enforcement_behavior": enforcement, "audit_requirements": audit,
        "change_history": [{"date": VERIFIED_ON, "version": FIRST_BASELINE, "change": "Added to Texas baseline."}],
    }

V, G, D, L, U = "VERIFIED", "REGULATORY GUIDANCE", "DISTRICT CONFIGURATION", "LEGAL REVIEW REQUIRED", "UNVERIFIED"
REC = ["document_management", "governance", "backups", "search_analytics"]

RULES = [
    # ---- records retention and destruction (Texas)
    rule("R-TX-REC-001", "A record is defined by content, not format", "records_retention", "state_law", "Tex. Loc. Gov't Code §201.003",
         ["SRC-TX-LGC-201"], "Any recorded information created or received in the transaction of public business is a local government record, in any medium.",
         "Retention, holds and PIA duties attach to emails, chats, texts, video, AI output and files alike.",
         "Every module that stores content must be able to classify it to a record series.", "Plain text of the definition; exclusions in §201.003(8) not read.",
         V, enforcement="inform", modules=ALL),
    rule("R-TX-REC-002", "Retention periods are minimums; districts may lengthen, never shorten", "records_retention", "state_law", "Tex. Loc. Gov't Code §203.042(b)",
         ["SRC-TX-LGC-203"], "A district's retention period may not be less than one set by law, regulation, rule of court or a TSLAC schedule.",
         "A district setting that shortens a TSLAC period is unlawful.", "The engine rejects any district or department retention value shorter than the baseline.",
         "Plain text.", V, config="district_configurable", settings=["records.local_extensions"], district_override="lengthen_only",
         department_override="lengthen_within_district_limits", modules=REC + ALL),
    rule("R-TX-REC-003", "Adopted TSLAC schedules have the effect of law", "records_retention", "state_law", "Tex. Gov't Code §441.158(b)",
         ["SRC-TX-GOV-441"], "Schedules adopted by TSLAC rule prescribe retention periods that have the same effect as if prescribed by law.",
         "Series periods in the baseline outrank district policy.", "Baseline series are fixed minimums.", "Plain text.", V, modules=REC),
    rule("R-TX-REC-004", "Schedules must be adopted before use for destruction", "records_retention", "regulatory_guidance", "TSLAC Local Government Retention Schedules (notice on index page)",
         ["SRC-TX-TSLAC-INDEX"], "Unless a district has adopted the schedules, their periods may not be used to destroy its records.",
         "Destruction needs a recorded adoption.", "Disposition is blocked for any series whose schedule the district hasn't marked adopted.",
         "TSLAC's notice; the statutory basis is the records control schedule and certification (LGC §203.041; Gov't Code §441.169).",
         G, config="district_configurable", settings=["records.schedule_sd.adopted", "records.schedule_gr.adopted", "records.schedule_tx.adopted", "records.schedule_editions"],
         default="needs_verification", allowed=["yes", "no", "needs_verification"], legal_review=True, modules=REC),
    rule("R-TX-REC-005", "Conditions for lawful destruction", "destruction", "state_law", "Tex. Loc. Gov't Code §202.001(a)",
         ["SRC-TX-LGC-202"], "A record may be destroyed if it is on a valid records control schedule and its period expired (or it was microfilmed/stored electronically under Ch. 204-205), is on an approved obsolete-records list, or is unscheduled and TSLAC got 10 days' notice.",
         "Destruction outside these conditions is unlawful.", "Gate 2 and 3 of the destruction check.", "Plain text.", V, modules=REC + ALL),
    rule("R-TX-REC-006", "Unscheduled records need 10 days' notice to TSLAC", "destruction", "state_law", "Tex. Loc. Gov't Code §202.001(a)(3); Tex. Gov't Code §441.169(3)",
         ["SRC-TX-LGC-202", "SRC-TX-GOV-441"], "Before destroying a record that appears on no TSLAC schedule, notify TSLAC at least 10 days ahead.",
         "Unscheduled records can't follow the normal path.", "Blocked until a notice date at least 10 days old is recorded.", "Plain text.", V, modules=REC),
    rule("R-TX-REC-007", "No destruction while in litigation", "legal_holds", "state_law", "Tex. Loc. Gov't Code §202.002(a)",
         ["SRC-TX-LGC-202"], "A record known by the custodian to be in litigation may not be destroyed until the litigation is settled.",
         "Litigation holds are mandatory.", "An active litigation hold blocks every in-scope destruction and auto-delete.",
         "When litigation is 'known' and when anticipation of litigation creates a duty is not stated in the text.", V, modules=ALL, depends=["holds.triggers"]),
    rule("R-TX-REC-008", "No destruction while a PIA request is unresolved", "legal_holds", "state_law", "Tex. Loc. Gov't Code §202.002(b)",
         ["SRC-TX-LGC-202"], "A record subject to a Public Information Act request may not be destroyed until the request is resolved.",
         "Every PIA request is a hold.", "Responsive records are held automatically when a request is logged.", "Plain text.", V, modules=ALL),
    rule("R-TX-REC-009", "No destruction during claims, audits, negotiations or reviews", "legal_holds", "state_regulation", "13 TAC §7.131 (Local Schedule SD introduction)",
         ["SRC-TX-TAC-13-7", "SRC-TX-TSLAC-SD"], "A record may not be destroyed while any litigation, claim, negotiation, audit, PIA request, administrative review or other action involving it is pending, even if its period expires meanwhile.",
         "Broader than §202.002.", "Hold triggers cover these categories; whether a given event qualifies is configurable.",
         "Schedule text read on TSLAC's web edition; which events count is a district/counsel decision.", V, modules=ALL, depends=["holds.triggers"]),
    rule("R-TX-REC-010", "Restricted records: burn, pulp or shred only", "secure_destruction", "state_law", "Tex. Loc. Gov't Code §§202.003(b), 202.006(b)",
         ["SRC-TX-LGC-202"], "Records whose access is restricted by Ch. 552 or other state law, and extra copies of them, may be destroyed only by burning, pulping or shredding.",
         "Confidential paper records have fixed methods.", "Paper: only those methods selectable. Electronic: method equivalence requires counsel.",
         "The statute names physical methods; how it applies to electronic records is not stated.", L, config="district_configurable",
         settings=["edisposal.methods_by_class"], legal_review=True, modules=["document_management", "backups", "technology", "integrations"]),
    rule("R-TX-REC-011", "Unlawful destruction is a crime", "destruction", "state_law", "Tex. Loc. Gov't Code §202.008",
         ["SRC-TX-LGC-202"], "Knowingly or intentionally destroying a record in violation of the subtitle is a Class A misdemeanor.",
         "Personal exposure for staff.", "Shown in destruction screens.", "Plain text.", V, enforcement="inform", modules=REC),
    rule("R-TX-REC-012", "Board records program and Records Management Officer", "governance", "state_law", "Tex. Loc. Gov't Code §§203.021, 203.025, 203.026",
         ["SRC-TX-LGC-203"], "The board establishes a records program by order and designates an RMO (entered in minutes, filed with TSLAC within 30 days).",
         "Disposition authority flows from the program.", "The engine requires an RMO record before any disposition.", "Plain text.", V,
         config="district_configurable", settings=["records.rmo"], modules=["governance", "core"]),
    rule("R-TX-REC-013", "Electronic storage and source-document destruction", "electronic_records", "state_law", "Tex. Loc. Gov't Code §§205.002, 205.008",
         ["SRC-TX-LGC-205"], "Records may be stored electronically instead of on paper; after storage under TSLAC rules the source may be destroyed, but the data and the means to read it must be kept for the full period.",
         "Scan-then-destroy is possible only under TSLAC's rules.", "Scan-then-destroy stays off until the district confirms compliance with TSLAC's electronic records rules.",
         "TSLAC's technical rules (13 TAC Ch. 7) were not read.", L, config="district_configurable", settings=["edisposal.scan_then_destroy"], legal_review=True,
         modules=["document_management", "backups"]),
    rule("R-TX-REC-014", "AV leaves the period to the district", "av_retention", "state_regulation", "13 TAC §7.131 (Schedule SD introduction: AV)",
         ["SRC-TX-TSLAC-SD"], "AV (as long as administratively valuable) gives the district discretion to set a period.",
         "AV is not authority to destroy now.", "An AV series without an approved district interpretation is UNCONFIGURED and blocks automated destruction.",
         "Discretion is the district's; the choice must still fit the schedule and law.", D, config="district_configurable", settings=["records.av_interpretations"],
         default="UNCONFIGURED", legal_review=True, modules=REC + ["work_orders", "projects", "messaging"]),
    rule("R-TX-REC-015", "Schedule SD prevails over GR and TX", "records_retention", "state_regulation", "13 TAC §7.131 (Schedule SD, Retention Note a)",
         ["SRC-TX-TSLAC-SD"], "When SD and GR or TX set different periods for the same record, SD controls.", "Conflict rule for overlapping series.",
         "The engine resolves SD-vs-GR conflicts to SD automatically.", "Plain text.", V, modules=REC),
    rule("R-TX-REC-016", "Federal program records held for pending audits", "legal_holds", "state_regulation", "13 TAC §7.131 (Schedule SD, Retention Note b)",
         ["SRC-TX-TSLAC-SD"], "If an audit questions an expenditure or a student's eligibility in a federal program, keep all affecting records until it is settled.",
         "Audit holds are mandatory for federal programs.", "Audit is a hold trigger that can't be switched off.", "Plain text.", V,
         modules=["business_office", "sis", "document_management"]),
    rule("R-TX-REC-017", "Some series require destruction by a deadline", "destruction", "state_regulation", "13 TAC §7.131 (SD3575-11; SD3350-03)",
         ["SRC-TX-TSLAC-SD"], "Criminal history checks of school employees must be destroyed within the period stated; law enforcement arrest notifications are destroyed at the end of the school year.",
         "A district extension on these series would conflict with law.", "Extensions are rejected; a destroy-by task is created; holds still apply and an approver still signs.",
         "Plain text; interaction with holds requires counsel.", V, series=["SD3575-11", "SD3350-03"], modules=["hr", "sis", "document_management"]),
    rule("R-TX-REC-018", "Disposition records are permanent", "destruction", "state_regulation", "13 TAC §7.126 (Schedule GR, GR1000-40b)",
         ["SRC-TX-TSLAC-GR"], "Records documenting the disposition of records under the records control schedule are PERMANENT.",
         "Destruction logs can never be destroyed.", "Disposition logs are append-only and excluded from all disposition.", "Plain text.", V, series=["GR1000-40b"], modules=REC),
    rule("R-TX-REC-019", "Breach notification applies to districts", "privacy", "state_law", "Tex. Loc. Gov't Code §205.010",
         ["SRC-TX-LGC-205"], "A local government holding sensitive personal information must follow Bus. & Com. Code §521.053 breach notification.",
         "Incidents trigger notice duties.", "Security incidents create a preservation hold and a notice task.", "Plain text; §521.053 not read.", V,
         modules=["technology", "core"]),
    # ---- public information and personal devices
    rule("R-TX-PIA-001", "Official-business communications on any device are public information", "personal_devices", "state_law", "Tex. Gov't Code §552.002(a-1)-(a-2)",
         ["SRC-TX-GOV-552"], "Any electronic communication about official business is public information, on any device.",
         "Personal phones and accounts are in scope.", "Device and account settings can't remove the duty to preserve.", "Plain text.", V,
         modules=["identity_devices", "messaging", "governance", "ai_assistant"]),
    rule("R-TX-PIA-002", "Staff must forward or preserve public information on private devices", "personal_devices", "state_law", "Tex. Gov't Code §552.004(b)",
         ["SRC-TX-GOV-552"], "A current or former employee keeping public information on a privately owned device must forward it to the district or preserve it in original form.",
         "Transfer procedures are required.", "The district configures how staff transfer records; the duty itself can't be turned off.", "Plain text.", V,
         config="district_configurable", settings=["devices.record_transfer_procedure", "devices.departure_procedure"], modules=["identity_devices", "hr", "messaging"]),
    rule("R-TX-PIA-003", "Employees have no property right in public information", "personal_devices", "state_law", "Tex. Gov't Code §552.233(a)",
         ["SRC-TX-GOV-552"], "Current or former employees have no personal or property right to public information they created or received officially.",
         "Supports departure procedures.", "Departure checklist includes records return.", "Plain text.", V, modules=["hr", "identity_devices"]),
    rule("R-TX-PIA-004", "AG decision request within 10 business days", "public_information", "state_law", "Tex. Gov't Code §552.301(b)",
         ["SRC-TX-GOV-552"], "To withhold information under an exception, ask the AG within 10 business days of receiving the written request.",
         "Missed deadlines have consequences (§552.302, not read).", "PIA tasks carry the deadline.", "Plain text.", V, modules=["governance"]),
    rule("R-TX-PIA-005", "Education records follow FERPA under the PIA", "privacy", "state_law", "Tex. Gov't Code §§552.026, 552.114",
         ["SRC-TX-GOV-552"], "The PIA doesn't require release of education records except as FERPA allows; student records are confidential.",
         "Student data is confidential by default in disclosures.", "Student-linked records carry a FERPA confidentiality class.", "Opening text read.", V,
         modules=["governance", "sis", "lms", "parent_portal", "search_analytics"]),
    # ---- FERPA, Texas parental rights, conservatorship
    rule("R-US-FERPA-001", "Who is a parent under FERPA", "parental_rights", "federal_regulation", "34 CFR §99.3 (Parent)",
         ["SRC-US-FERPA-99"], "A parent includes a natural parent, a guardian, or someone acting as a parent in the absence of a parent or guardian.",
         "Guardians and people acting as parents have rights too.", "Guardian identity types include these three.", "Plain text.", V, modules=["sis", "parent_portal"]),
    rule("R-US-FERPA-002", "Either parent has full FERPA rights unless specifically revoked", "parental_rights", "federal_regulation", "34 CFR §99.4",
         ["SRC-US-FERPA-99"], "The school gives full FERPA rights to either parent unless it has evidence of a court order, state statute or legally binding document that specifically revokes them.",
         "Not having possession of the child doesn't remove records access.", "Default for a verified parent is access to education records; only a documented, specific revocation changes it.",
         "Plain text. Interaction with Tex. Educ. Code §26.002 requires counsel (see conflict CF-001).", V, config="district_configurable",
         settings=["parents.default_record_access"], default="grant_unless_specifically_revoked", modules=["parent_portal", "sis", "lms"]),
    rule("R-US-FERPA-003", "Rights pass to the student at 18", "parental_rights", "federal_regulation", "34 CFR §99.3 (Eligible student); §99.5 (not read)",
         ["SRC-US-FERPA-99"], "An eligible student is one who is 18 or attends postsecondary education. FERPA rights then belong to the student.",
         "Parent access changes at 18.", "An 18th-birthday workflow re-evaluates parent access; exceptions (e.g., dependents) need counsel.",
         "Definition read; §99.5 and §99.31(a)(8) not read.", L, config="district_configurable", settings=["parents.age18_transfer"], legal_review=True,
         modules=["parent_portal", "sis"]),
    rule("R-US-FERPA-004", "Record of disclosures", "privacy", "federal_regulation", "34 CFR §99.32",
         ["SRC-US-FERPA-99", "SRC-TX-TSLAC-SD"], "Schools record requests for and disclosures of education records (with exceptions); Schedule SD sets how long (SD3225-02).",
         "Portal views by non-parents and data shares must be logged.", "Disclosure log on every education-record view outside the student's parents and school officials.",
         "Only part of §99.32 was captured; exact exceptions need counsel.", L, legal_review=True, series=["SD3225-02a", "SD3225-02b"],
         modules=["parent_portal", "sis", "integrations", "ai_assistant"]),
    rule("R-TX-EDC-001", "Texas definition of parent excludes people denied access by court order", "parental_rights", "state_law", "Tex. Educ. Code §26.002",
         ["SRC-TX-EDC-26"], "'Parent' includes a person standing in parental relation; it excludes a person whose parent-child relationship was terminated or who is not entitled to possession of or access to the child under a court order. Rights pass to a student at 18 (with exceptions).",
         "A court order can remove Chapter 26 parental rights.", "A verified court order denying possession of or access to the child marks Chapter 26 rights LEGAL REVIEW REQUIRED; it never silently removes FERPA access.",
         "How this interacts with 34 CFR §99.4 for education records requires counsel.", L, legal_review=True, modules=["parent_portal", "sis"]),
    rule("R-TX-EDC-002", "Parents may access all written records about their child", "parental_rights", "state_law", "Tex. Educ. Code §26.004(b)",
         ["SRC-TX-EDC-26"], "A parent is entitled to all written district records about the child, including attendance, test scores, grades, discipline, counseling, psychological, admission, health, evaluations, behavior reports, intervention records and school library records.",
         "Discipline and counseling records are in scope for parents.", "Default parent permissions include these categories unless an order or law restricts them.",
         "Plain text (2025 amendments add library records).", V, modules=["parent_portal", "sis", "lms"]),
    rule("R-TX-EDC-003", "Full information and one-day criminal-offense notice", "parental_rights", "state_law", "Tex. Educ. Code §26.008(a)",
         ["SRC-TX-EDC-26"], "A parent is entitled to full information about the child's school activities and notice within one school business day after an employee first suspects a criminal offense against the child (subject to §38.004).",
         "Some notices can't be suppressed by preference.", "Notification preferences can't switch off required notices.", "Plain text; §38.004 exception not read.", V,
         modules=["parent_portal", "messaging", "sis"]),
    rule("R-TX-FAM-001", "Conservator rights at all times", "parental_rights", "state_law", "Tex. Fam. Code §153.073",
         ["SRC-TX-FAM-153"], "Unless limited by court order, a parent conservator has at all times the right to information on the child's education, access to educational records, to consult school officials, to attend school activities, and to be an emergency contact, among others.",
         "Records access, consultation, attendance and emergency contact are separate rights.", "Each maps to its own permission category; an order may limit some and not others.",
         "Plain text; what a particular order limits needs human review.", V, modules=["parent_portal", "sis", "campus"]),
    rule("R-TX-FAM-002", "Rights during periods of possession", "parental_rights", "state_law", "Tex. Fam. Code §153.074",
         ["SRC-TX-FAM-153"], "Unless limited by court order, a conservator has certain rights and duties while in possession of the child.",
         "Possession is distinct from records access.", "Physical possession and pickup are their own categories.", "Opening text read.", V, modules=["campus", "transportation", "sis"]),
    rule("R-TX-FAM-003", "Sole managing conservator's exclusive education rights", "parental_rights", "state_law", "Tex. Fam. Code §153.132(7)-(8)",
         ["SRC-TX-FAM-153"], "Unless limited by court order, a sole managing conservator has the exclusive right to make decisions about the child's education and to designate the school and enroll the child.",
         "Decision-making authority is not the same as records access.", "Educational decision-making is a separate permission, set from the order.",
         "Joint managing conservatorship rules not read; orders vary.", L, legal_review=True, modules=["sis", "parent_portal", "lms"]),
    rule("R-TX-FAM-004", "Court may order residence information removed", "parental_rights", "state_law", "Tex. Fam. Code §153.012",
         ["SRC-TX-FAM-153"], "A court may order the custodian of records to delete references to a conservator's residence before releasing records to another conservator.",
         "Some orders require address redaction.", "A per-order address-redaction flag hides the other conservator's address everywhere.", "Plain text.", V,
         config="district_configurable", settings=["parents.address_redaction"], modules=["parent_portal", "sis", "transportation", "messaging"]),
    rule("R-US-IDEA-001", "Special education information: notice and destruction on request", "destruction", "federal_regulation", "34 CFR §300.624",
         ["SRC-US-IDEA-300"], "Inform parents when special education PII is no longer needed; destroy it at the parents' request, but a permanent record of name, address, phone, grades, attendance, classes, grade level and year completed may be kept.",
         "Special education disposition needs parent notice.", "Disposition of SD3250-02 records creates a parent-notice task before approval.", "Plain text.", V,
         series=["SD3250-02"], modules=["sis", "document_management", "parent_portal"]),
    # ---- electronic destruction technical reference
    rule("R-TECH-NIST-001", "NIST SP 800-88 media sanitization (technical reference)", "secure_destruction", "technical_standard", "NIST SP 800-88 Rev. 2 (Sept. 2025)",
         ["SRC-US-NIST-800-88"], "Federal technical guidance on sanitizing media, including cryptographic erase.",
         "Not binding law for Texas districts.", "Offered as the default sanitization standard; districts may choose another.", "Guidance; content not read.", G,
         config="district_configurable", settings=["edisposal.sanitization_standard"], default="NIST SP 800-88 Rev. 2", required=False,
         district_override="full", enforcement="warn", modules=["technology", "backups", "document_management"]),
    # ---- interpretations kept visible
    rule("R-TX-AI-001", "AI prompts and outputs are classified by content", "ai_governance", "state_law", "Tex. Loc. Gov't Code §201.003; Tex. Gov't Code §552.002 (applied)",
         ["SRC-TX-LGC-201", "SRC-TX-GOV-552"], "No statute read addresses AI by name. AI content is a record or public information when it meets the general definitions.",
         "Neither 'all prompts are records' nor 'none are' is supportable.", "Classification uses the configured factors; unclassified AI content is retained until classified.",
         "Application of general law to AI is an interpretation.", L, config="district_configurable", settings=["ai.record_classification_policy"], legal_review=True,
         modules=["ai_assistant", "document_management", "search_analytics"]),
    rule("R-US-COPPA-001", "Children's online privacy (COPPA)", "ai_governance", "federal_regulation", "16 CFR Part 312",
         ["SRC-US-FERPA-99"], "Not read. Placeholder so the requirement stays visible.", "May restrict AI and online tools for children under 13.",
         "Student AI features stay off for under-13 users until reviewed.", "Not verified.", U, legal_review=True, modules=["ai_assistant", "lms"]),
    rule("R-TX-PRIV-001", "Texas student data privacy (Educ. Code Ch. 32, Subch. D)", "ai_governance", "state_law", "Tex. Educ. Code Ch. 32, Subch. D",
         ["SRC-TX-EDC-26"], "Not read. Placeholder so the requirement stays visible.", "May limit vendor and AI use of student data.",
         "Vendor AI use of student data is off by default.", "Not verified.", U, legal_review=True, modules=["ai_assistant", "integrations", "lms"]),
]
# ---------------------------------------------------------------- chapter 552 procedures (baseline TX-2026.12.0)
# One baseline rule per entry in pia_procedures.py. The entry's count, unit and starting event ride along in `procedure`,
# which the Public Information Stack reads; no day count is written anywhere else. R-TX-PIA-004 was already the rule for
# section 552.301(b), so it keeps its id and gains its `procedure`; the rest are numbered from R-TX-PIA-101 in order.
from pia_procedures import PROCEDURES   # noqa: E402

def _procedure(p):
    return {"key": p["key"], "kind": p["kind"], "who": p["who"], "url": p["source_url"], "in_force_since": p["in_force_since"], "amended_by": p["amended_by"],
            "note": p["note"], "params": p["params"], "counted": p["counted"], "sort": p["sort"]}

_n = 100
for _p in PROCEDURES:
    assert _p["status"] in (V, U), _p["key"]
    if _p["status"] == V:
        assert _p["citation"] and _p["source_url"] and _p["read_on"] == PIA_READ_ON and _p["in_force_since"], _p["key"]
        assert not _p["counted"] or (_p["params"].get("count") and _p["params"].get("unit") in ("business_day", "calendar_day")), _p["key"]
    else:
        assert not _p["citation"] and not _p["params"] and not _p["counted"], _p["key"]   # a rule that was not read has no citation and no number
    if _p["key"] == "tx.pia.ruling_request":
        _r = next(r for r in RULES if r["rule_id"] == "R-TX-PIA-004")
        _r.update({"citation": _p["citation"], "description": _p["says"], "last_verified_date": PIA_READ_ON, "effective_date": _p["in_force_since"],
                   "applicable_modules": ["governance", "public_information"], "downstream_impacts": ["governance", "public_information"],
                   "legal_significance": "If the district does not ask in time and give the requestor what subsections (d) and (e-1) require, the information is presumed public and must be released unless there is a compelling reason to withhold it (§552.302, the rule tx.pia.presumption).",
                   "operational_consequence": "The Public Information Stack counts the 10th business day on each request and records when the district asked.",
                   "legal_interpretation": "Plain text of the section, read in full 2026-12-07. Not reviewed by an attorney.", "procedure": _procedure(_p)})
        _r["change_history"].append({"date": PIA_READ_ON, "version": PIA_VERSION, "change": "Section 552.301 read in full. Restated from the whole of subsections (a) and (b); counting data added; the Public Information module added."})
        continue
    _n += 1
    _mods = ["public_information", "governance"] if _p["key"] == "tx.pia.board_member_access" else ["public_information"]
    _srcs = ["SRC-TX-GOV-552", "SRC-TX-GOV-662"] if _p["key"] in ("tx.pia.business_day", "tx.pia.optional_holiday", "tx.pia.observed_holiday") else ["SRC-TX-GOV-662"] if _p["key"] == "tx.holidays" else ["SRC-TX-GOV-552"]
    _r = rule(f"R-TX-PIA-{_n}", _p["title"], "public_information", "state_law", _p["citation"] or "Not read", _srcs, _p["says"],
              _p["note"] or ("States a duty or a consequence; nothing is counted from it." if not _p["counted"] else "A date is counted from it."),
              "The Public Information Stack counts this date on each request it applies to." if _p["counted"] else "Shown on the Legal screen. Not counted.",
              "Plain text of the subsection, read 2026-12-07. Not reviewed by an attorney." if _p["status"] == V else "Not read. UNVERIFIED — LEGAL REVIEW REQUIRED.",
              _p["status"], legal_review=_p["status"] == U, modules=_mods, effective=_p["in_force_since"],
              enforcement="block" if _p["key"] == "tx.pia.designated_day" else "inform",
              audit="Every step recorded on a request is an entry in its history." if _p["kind"] != "calendar" else "Every change to the district's nonbusiness days is logged.")
    _r.update({"last_verified_date": _p["read_on"], "procedure": _procedure(_p),
               "change_history": [{"date": PIA_READ_ON, "version": PIA_VERSION, "change": "Added to Texas baseline: chapter 552's procedures, read in full." if _p["status"] == V else "Listed as not read."}]})
    if _p["key"] == "tx.holidays":
        _r["source_url"] = _p["source_url"]
    RULES.append(_r)
# ---------------------------------------------------------------- educator appraisal (baseline TX-2026.12.1)
# One baseline rule per entry in appraisal_procedures.py, numbered from R-TX-APR-101 in order. The Elevate Stack reads
# the entry's numbers from `procedure` (0191); no count is written anywhere else.
from appraisal_procedures import PROCEDURES as APR_PROCEDURES   # noqa: E402
_n = 100
for _p in APR_PROCEDURES:
    assert _p["status"] == V and _p["citation"] and _p["source_url"] and _p["read_on"] == APR_READ_ON and _p["in_force_since"], _p["key"]
    assert not _p["counted"] or _p["params"], _p["key"]
    _n += 1
    _srcs = (["SRC-TX-TAC-150"] if "TAC" in _p["citation"] else []) + (["SRC-TX-EDC-21H"] if "Educ. Code" in _p["citation"] else [])
    _r = rule(f"R-TX-APR-{_n}", _p["title"], "educator_appraisal", "state_regulation" if _srcs[0] == "SRC-TX-TAC-150" else "state_law", _p["citation"], _srcs, _p["says"],
              _p["note"] or ("A date or check is counted from it." if _p["counted"] else "States a duty; nothing is counted from it."),
              "The Elevate Stack counts this on each appraisal it applies to." if _p["counted"] else "Shown in the Elevate Stack beside the work it governs. Not counted.",
              f"Plain text of the subsection, read {APR_READ_ON}. Not reviewed by an attorney.", V, modules=["elevate"], effective=_p["in_force_since"],
              enforcement={"gate": "block", "check": "block"}.get(_p["kind"], "inform"),
              audit="Every step recorded on an appraisal is an entry in its history.")
    _r.update({"last_verified_date": APR_READ_ON, "source_url": _p["source_url"],
               "procedure": {"key": _p["key"], "kind": _p["kind"], "who": _p["applies"], "url": _p["source_url"], "in_force_since": _p["in_force_since"], "amended_by": _p["amended_by"],
                             "note": _p["note"], "params": _p["params"], "counted": _p["counted"], "sort": _p["sort"]},
               "change_history": [{"date": APR_READ_ON, "version": BASELINE_VERSION, "change": "Added to Texas baseline: educator appraisal, 19 TAC chapter 150 and Education Code chapter 21 subchapter H, read in full."}]})
    RULES.append(_r)
assert len({r["rule_id"] for r in RULES}) == len(RULES) and len({r["procedure"]["key"] for r in RULES if "procedure" in r}) == len(PROCEDURES) + len(APR_PROCEDURES)

# R-US-COPPA-001 and R-TX-PRIV-001 cite no source read; clear their source pointers so nothing implies verification.
for r in RULES:
    if r["verification_status"] == U:
        r["source_ids"], r["source_url"], r["source_revision_date"], r["last_verified_date"] = [], None, None, None

# ---------------------------------------------------------------- settings
CATS = {"M": "mandatory_legal_requirement", "R": "regulatory_requirement", "P": "district_policy_decision",
        "O": "configurable_operational_practice", "S": "recommended_safeguard", "X": "unresolved_legal_interpretation"}

def setting(key, name, cat, section, vtype, default, explanation, significance, consequence, *, allowed=None, rules=(), owner="chief_of_staff",
            modifiable=True, review="recommended", modules=(), depends=(), workflows=(), validation=(), conflicts=(), approvals=None,
            migration="Applies to records classified after the effective date. Existing records keep their computed state until a migration is approved.",
            rollback="Restore the previous version; records evaluated in between are re-evaluated, never destroyed by the rollback.",
            significant=True):
    return {
        "key": key, "name": name, "category": CATS[cat], "ui_section": section, "value_type": vtype, "default_value": default,
        "allowed_values": allowed, "governing_rules": list(rules), "owner": owner, "district_modifiable": modifiable,
        "legal_review": review, "explanation": explanation, "legal_significance": significance, "operational_consequence": consequence,
        "affected_modules": list(modules), "dependent_settings": list(depends), "affected_workflows": list(workflows),
        "required_validation": list(validation), "potential_conflicts": list(conflicts),
        "required_approvals": approvals or (["records_management_officer", "legal_counsel"] if review == "required" else ["records_management_officer"]),
        "migration_behavior": migration, "rollback_behavior": rollback, "significant_change": significant,
    }

SETTINGS = [
    # A. adopted schedules
    *[setting(f"records.schedule_{c}.adopted", f"Schedule {c.upper()} adopted", "R", "Records Retention Schedules", "enum", "needs_verification",
              f"Whether the board has adopted TSLAC Local Schedule {c.upper()}.", "TSLAC periods can't be used for destruction until adopted.",
              f"While not 'yes', no {c.upper()} series can be destroyed.", allowed=["yes", "no", "needs_verification"], rules=["R-TX-REC-004"],
              review="required", modules=REC + ALL, depends=["records.schedule_editions", "records.rmo"], workflows=["disposition", "retention_calculation"],
              validation=["adoption_date and board_reference required when 'yes'"], conflicts=["Series mapped to an unadopted schedule"])
      for c in ("sd", "gr", "tx")],
    setting("records.schedules.other", "Other adopted schedules", "R", "Records Retention Schedules", "list", [],
            "Other TSLAC schedules the district follows (for example PS for a district police department).", "Each must be adopted to be used.",
            "Series from listed schedules become available for classification.", allowed=["PS", "EL", "PW", "HR", "UT", "CC", "DC", "LC", "JC"],
            rules=["R-TX-REC-004"], review="required", modules=REC),
    setting("records.schedule_editions", "Schedule editions in use", "R", "Records Retention Schedules", "object",
            {"SD": "Third Edition", "GR": "Revised Fifth Edition", "TX": "Third Edition"},
            "Edition of each adopted schedule, with adoption date, board approval reference, local amendments, effective date and last compliance check.",
            "A district stays on the edition it adopted until it adopts a new one.", "Changing edition re-maps series and can change periods.",
            rules=["R-TX-REC-004", "R-TX-REC-003"], review="required", modules=REC + ALL, depends=["records.series_classification_map"],
            workflows=["retention_calculation", "disposition"], validation=["edition must exist in the baseline"],
            migration="Requires an approved migration plan; impact preview lists every series whose period changes and every scheduled disposition affected."),
    setting("records.rmo", "Records Management Officer", "M", "Legal Framework", "person", None,
            "The person or position the board designated as RMO, with the minutes reference and TSLAC filing date.",
            "Required by LGC §203.025.", "No disposition can run without an RMO.", rules=["R-TX-REC-012"], owner="board", review="none",
            modules=["governance", "core"], depends=["disposition.approval_matrix"], approvals=["board_action"]),
    setting("records.local_extensions", "Local retention extensions", "P", "Record Series", "object", {},
            "Longer periods the district keeps for particular series, by department if needed.", "Allowed only to lengthen (LGC §203.042).",
            "Extends eligibility dates for affected records.", rules=["R-TX-REC-002", "R-TX-REC-017"], modules=REC + ALL,
            validation=["never shorter than baseline", "not allowed on maximum-period series"], conflicts=["R-TX-REC-017 destroy-by series"]),
    setting("records.av_interpretations", "AV interpretations", "P", "AV Rules", "object", {},
            "For each AV series: interpretation (fixed period, department period within limits, event-based, purpose completed, until superseded, permanent, legal review before disposition), responsible authority, rationale, departments, approval date, next review date.",
            "AV is discretion, not authority to destroy now.", "Unconfigured AV series are never auto-destroyed.", rules=["R-TX-REC-014"],
            allowed=["fixed_period", "department_period_within_limits", "event_based", "purpose_completed", "until_superseded", "permanent", "legal_review_before_disposition"],
            modules=REC + ["work_orders", "projects", "messaging", "hr", "sis"], workflows=["disposition"],
            validation=["all six documentation fields required", "department period must fall inside district limits"]),
    setting("records.series_classification_map", "Record kind to series map", "O", "Record Series", "object", {},
            "Which series each kind of record in each module belongs to. One project, incident or transaction can hold several series.",
            "Classification is the first destruction gate.", "Unmapped kinds can't be destroyed.", rules=["R-TX-REC-001", "R-TX-REC-005"],
            modules=ALL, workflows=["classification", "disposition", "holds"], validation=["series must exist in an adopted schedule"]),
    setting("records.retroactive_change_policy", "Retroactive change policy", "S", "Records Retention Schedules", "enum", "prospective_only",
            "Whether a retention change applies to existing records.", "Shortening is never allowed; lengthening existing records is usually safe.",
            "Controls migration after a retention change.", allowed=["prospective_only", "lengthen_existing_with_approval"], modules=REC, significant=True),
    # destruction authority
    setting("disposition.approval_matrix", "Destruction approval matrix", "P", "Approval Authority", "object",
            {"routine_administrative": {"initiator": "department_custodian", "reviewer": "records_management_officer", "final": "district_authority"},
             "student_records": {"initiator": "authorized_custodian", "reviewer": "records_management_officer", "final": "district_authority"},
             "financial_records": {"initiator": "finance_custodian", "reviewer": "records_management_officer", "final": "district_authority"},
             "legal_investigation": {"initiator": "department_or_legal", "reviewer": "legal_counsel", "final": "legal_or_district_authority"},
             "under_hold": {"initiator": None, "reviewer": "legal_counsel", "final": "hold_release_then_normal_authorization"}},
            "Who identifies, initiates, verifies series, verifies expiration, confirms no hold, and approves, by record category. These are examples, not legal requirements.",
            "Destruction is an official action.", "Requests route to these roles; missing roles block the request.", rules=["R-TX-REC-005", "R-TX-REC-012"],
            review="required", modules=REC + ["core"], workflows=["disposition"], validation=["no one approves their own request", "each category has a final authority"]),
    *[setting(f"disposition.{k}", n, "P", "Destruction & Disposition", "boolean", d, e, s, c, rules=["R-TX-REC-005"], modules=REC, workflows=["disposition"])
      for k, n, d, e, s, c in [
          ("require_rmo", "RMO approval required", True, "Whether the RMO must approve every destruction.", "The RMO administers the program (LGC §203.023).", "Adds the RMO to every approval."),
          ("require_department_head", "Department head approval required", True, "Whether the owning department's director approves.", "District choice.", "Adds a step."),
          ("require_superintendent", "Superintendent or designee approval required", False, "Whether the superintendent or a designee approves.", "District choice.", "Adds a step."),
          ("dual_approval", "Two approvers required", True, "Two different people must approve.", "Safeguard.", "Blocks single-person destruction."),
          ("certificate_required", "Destruction certificate required", True, "A certificate or log entry is produced for each batch.", "Disposition records are PERMANENT (GR1000-40b).", "Certificates stored permanently."),
      ]],
    setting("disposition.require_legal_categories", "Categories requiring legal approval", "P", "Destruction & Disposition", "list",
            ["legal_investigation", "special_education", "personnel_discipline"], "Record categories that need counsel's approval to destroy.",
            "Counsel review lowers risk for sensitive records.", "Adds counsel to those requests.", rules=["R-US-IDEA-001"], modules=REC + ["sis", "hr"]),
    setting("disposition.automation_allowed", "Automated destruction allowed", "S", "Destruction & Disposition", "enum", "never",
            "Whether destruction may run without a person approving each batch.", "AI can never authorize destruction; scheduled jobs may only prepare lists.",
            "With 'never', the system prepares eligibility lists and waits for approval.", allowed=["never", "after_batch_approval"], modules=REC + ["ai_assistant"],
            conflicts=["Any value that lets AI or a job approve"], review="required"),
    # holds
    setting("holds.triggers", "Hold triggers", "X", "Legal Holds", "object",
            {"filed_litigation": "automatic", "public_information_request": "automatic", "audit": "automatic", "subpoena": "automatic",
             "anticipated_litigation": "legal_review", "threatened_claim": "legal_review", "tort_claim": "legal_review",
             "administrative_investigation": "legal_review", "tea_proceeding": "legal_review", "ocr_investigation": "legal_review",
             "employee_investigation": "legal_review", "student_discipline_investigation": "legal_review", "special_education_dispute": "legal_review",
             "complaint_grievance": "legal_review", "workplace_incident": "legal_review", "transportation_accident": "legal_review",
             "construction_dispute": "legal_review", "contract_dispute": "legal_review", "insurance_claim": "legal_review"},
            "For each preservation event: automatic hold, hold after legal review, or no hold. Each has its own responsible authority and scope template.",
            "Litigation, PIA requests and audits are mandatory holds; the rest depend on facts and counsel.",
            "Automatic triggers suspend destruction in scope immediately.", rules=["R-TX-REC-007", "R-TX-REC-008", "R-TX-REC-009", "R-TX-REC-016"],
            allowed=["automatic", "legal_review", "none"], review="required", modules=ALL, workflows=["holds", "disposition", "auto_delete"],
            validation=["filed_litigation, public_information_request and audit cannot be 'none'"]),
    setting("holds.release_authority", "Who may release a hold", "P", "Legal Holds", "list", ["legal_counsel"],
            "Roles that may release a hold.", "Release ends suspension; it never destroys anything.", "After release, eligibility is recalculated.",
            rules=["R-TX-REC-009"], review="required", modules=ALL, workflows=["holds"], validation=["AI and System Architect never allowed"]),
    setting("holds.review_interval_days", "Hold review interval (days)", "O", "Legal Holds", "number", 90, "How often holds are re-reviewed.",
            "Good practice.", "Creates review tasks.", modules=["governance"], significant=False, review="none"),
    # electronic destruction
    setting("edisposal.methods_by_class", "Disposition methods by confidentiality class", "X", "Electronic Records", "object",
            {"public": ["approved_logical_deletion"], "confidential": ["cryptographic_erasure", "media_sanitization", "physical_destruction", "vendor_certified_destruction"],
             "paper_confidential": ["shred", "pulp", "burn"]},
            "Methods allowed for each class.", "Paper methods for restricted records are fixed by LGC §202.003(b); electronic equivalence needs counsel.",
            "A normal delete, recycle-bin removal or loss of access is never accepted as secure destruction.", rules=["R-TX-REC-010", "R-TECH-NIST-001"],
            review="required", modules=["document_management", "backups", "technology", "integrations"], depends=["edisposal.backup_expiry_days"]),
    setting("edisposal.sanitization_standard", "Sanitization standard", "S", "Electronic Records", "text", "NIST SP 800-88 Rev. 2",
            "Technical standard for media sanitization.", "Technical guidance, not law.", "Vendors and IT follow it.", rules=["R-TECH-NIST-001"], modules=["technology", "backups"]),
    setting("edisposal.backup_expiry_days", "Backup expiry (days)", "O", "Electronic Records", "number", 35,
            "How long backups keep copies of destroyed records before they age out.", "Copies in backups are still copies.",
            "Disposition is complete only when backups expire; the log records the expected date.", modules=["backups", "document_management"]),
    setting("edisposal.immutable_backup_exception", "Immutable backup exception", "X", "Electronic Records", "boolean", True,
            "Whether immutable backups may keep copies until natural expiry after destruction.", "Needs counsel.", "Documented in the disposition log.",
            modules=["backups"], review="required"),
    setting("edisposal.scan_then_destroy", "Destroy paper after scanning", "X", "Electronic Records", "boolean", False,
            "Whether source paper may be destroyed after scanning.", "Lawful only under TSLAC's electronic storage rules (LGC §205.008).",
            "Off until the district attests compliance.", rules=["R-TX-REC-013"], review="required", modules=["document_management"]),
    # personal devices and accounts
    *[setting(f"devices.{k}", n, "P", "Personal Devices & Accounts", "boolean", d, e,
              "Prohibiting a practice doesn't end the duty to preserve records created through it (Gov't Code §§552.002, 552.004).", c,
              rules=["R-TX-PIA-001", "R-TX-PIA-002"], modules=["identity_devices", "messaging", "technology"])
      for k, n, d, e, c in [
          ("personal_devices_allowed", "Personal devices allowed for district business", True, "Whether staff may use their own devices.", "If yes, transfer procedure applies."),
          ("personal_email_allowed", "Personal email allowed", False, "Whether personal email may be used for district business.", "Violations create a remediation task, not deletion."),
          ("personal_messaging_allowed", "Personal messaging apps allowed", False, "Whether personal messaging apps may be used.", "Same."),
          ("personal_cloud_prohibited", "Personal cloud storage prohibited", True, "Whether personal OneDrive, Google Drive or Dropbox is prohibited.", "Same."),
          ("managed_device_required", "Managed device required for district apps", False, "Whether K12 Stack requires a managed device.", "Blocks sign-in from unmanaged devices."),
          ("local_download_allowed", "Local downloads allowed", True, "Whether data may be downloaded to a device.", "Affects exports."),
          ("local_encryption_required", "Local encryption required", True, "Whether devices must encrypt local data.", "Checked at sign-in where possible."),
      ]],
    setting("devices.remote_wipe", "Remote wipe", "X", "Personal Devices & Accounts", "enum", "district_data_only_after_records_check",
            "Whether and when a device may be wiped.", "Wiping can destroy records under hold.", "A wipe needs a hold check first.",
            allowed=["never", "district_data_only_after_records_check", "full_device_with_consent"], review="required", modules=["identity_devices", "technology"]),
    setting("devices.record_transfer_procedure", "Record transfer procedure", "M", "Personal Devices & Accounts", "text", "forward_to_district_within_business_days",
            "How staff move official records from personal devices or accounts to the district.", "Required by §552.004(b).",
            "Drives reminders and departure checklists.", rules=["R-TX-PIA-002"], review="recommended", modules=["identity_devices", "hr", "messaging"]),
    setting("devices.departure_procedure", "Departure procedure", "M", "Personal Devices & Accounts", "text", "records_return_checklist",
            "Steps when staff leave or replace a device: records return, hold check, account removal.", "§§552.004(b), 552.233.", "HR separation event starts the checklist.",
            rules=["R-TX-PIA-002", "R-TX-PIA-003"], modules=["hr", "identity_devices"]),
    # AI
    *[setting(f"ai.{k}", n, c, "AI Governance", t, d, e, s, o, rules=r, review=rv, modules=["ai_assistant", "integrations", "search_analytics"])
      for k, n, c, t, d, e, s, o, r, rv in [
          ("approved_vendors", "Approved AI vendors", "P", "list", [], "Vendors the district has approved, with data-processing terms on file.", "Contracts govern use of district data.", "Unlisted vendors are blocked.", [], "recommended"),
          ("approved_models", "Approved models", "P", "list", [], "Models allowed per vendor.", "District choice.", "Others blocked.", [], "none"),
          ("approved_use_cases", "Approved use cases", "P", "list", ["drafting", "classification_suggestions", "policy_explanation"], "What staff may use AI for.", "District choice.", "Other uses blocked.", [], "none"),
          ("prohibited_data", "Prohibited data categories", "P", "list", ["special_education", "court_orders", "student_health", "legal_privileged", "social_security_numbers"], "Data that may never be sent to an AI model.", "Privacy and privilege.", "Requests containing these are blocked.", ["R-TX-PRIV-001"], "required"),
          ("student_data", "Student information in AI", "X", "enum", "district_hosted_only", "Whether student PII may be processed and where.", "FERPA and Texas law (not fully verified).", "Off for external vendors by default.", ["R-TX-PIA-005", "R-TX-PRIV-001"], "required"),
          ("vendor_retention", "Vendor data retention allowed", "P", "enum", "none", "Whether vendors may keep prompts or outputs.", "Contract term.", "Vendors without zero retention are blocked for confidential data.", [], "recommended"),
          ("training_permitted", "Model training on district data", "P", "boolean", False, "Whether vendors may train on district data.", "Contract term.", "Must be false for student data.", ["R-TX-PRIV-001"], "required"),
          ("data_residency", "Data residency", "P", "enum", "us_only", "Where AI processing may occur.", "Contract term.", "Non-compliant vendors blocked.", [], "none"),
          ("prompt_retention", "Prompt retention", "X", "enum", "classify_by_content", "How long prompts are kept.", "Prompts may be records (R-TX-AI-001).", "Unclassified prompts are kept until classified.", ["R-TX-AI-001"], "required"),
          ("output_retention", "Output retention", "X", "enum", "classify_by_content", "How long outputs are kept.", "Same.", "Same.", ["R-TX-AI-001"], "required"),
          ("human_review", "Human review required", "S", "boolean", True, "Whether a person reviews AI output before it becomes official.", "AI drafts; people decide.", "Always true for official actions.", [], "none"),
          ("record_classification_policy", "AI record classification factors", "X", "list", ["purpose", "content", "official_function", "documents_decision", "adopted_or_distributed", "supports_transaction", "contains_protected_info"], "Factors used to decide if AI content is a record.", "No blanket rule is supportable.", "Classification suggestions cite these factors.", ["R-TX-AI-001"], "required"),
          ("connectors", "External connector permissions", "P", "object", {}, "Which AI connectors (for example Microsoft 365, Google, Canva, Claude) may read which data.", "Data sharing.", "Unlisted connectors blocked.", [], "recommended"),
      ]],
    # confidentiality
    setting("privacy.confidentiality_classes", "Confidentiality classes", "P", "Confidentiality & Privacy", "object",
            {"public": 0, "internal": 1, "confidential": 2, "ferpa": 3, "special_education": 4, "legal_privileged": 4, "court_order": 4},
            "Classes and their order. Higher classes restrict search, exports, AI and integrations.", "Student and confidential records have legal protections.",
            "Changing a class re-filters search, exports, AI and integrations.", rules=["R-TX-PIA-005", "R-TX-REC-010"], review="required",
            modules=["core", "search_analytics", "ai_assistant", "integrations", "document_management", "parent_portal", "sis"]),
    # parents
    setting("parents.default_record_access", "Default education-record access for a verified parent", "R", "Parent & Guardian Rights", "enum",
            "grant_unless_specifically_revoked", "What a verified parent can see before any order is reviewed.", "34 CFR §99.4.",
            "Changing this away from the default conflicts with federal law.", allowed=["grant_unless_specifically_revoked"], rules=["R-US-FERPA-002"],
            modifiable=False, review="none", modules=["parent_portal", "sis", "lms"]),
    setting("parents.order_review_required", "Court orders require legal review", "S", "Court Orders", "boolean", True,
            "Whether every uploaded order is reviewed by counsel or a trained administrator before permissions change.", "AI never interprets orders.",
            "Permissions stay as they are, flagged LEGAL REVIEW REQUIRED, until a person reviews.", rules=["R-TX-EDC-001", "R-TX-FAM-001"],
            modules=["parent_portal", "sis", "campus", "transportation"]),
    setting("parents.address_redaction", "Address redaction when ordered", "M", "Court Orders", "boolean", True,
            "Hide a conservator's residence from the other conservator when an order requires it.", "Tex. Fam. Code §153.012.",
            "Applies to portal, exports, messages and transportation.", rules=["R-TX-FAM-004"], modifiable=False, review="none",
            modules=["parent_portal", "sis", "transportation", "messaging"]),
    setting("parents.age18_transfer", "Rights transfer at 18", "X", "Parent & Guardian Rights", "enum", "student_controls_with_review",
            "What happens to parent access when the student turns 18.", "FERPA and TEC §26.002 transfer rights; exceptions need counsel.",
            "Starts a review task at 18.", allowed=["student_controls_with_review"], rules=["R-US-FERPA-003", "R-TX-EDC-001"], review="required",
            modules=["parent_portal", "sis"]),
    setting("parents.invitations_enabled", "Primary caregiver invitations", "P", "Parent & Guardian Rights", "boolean", True,
            "Whether the primary caregiver may invite non-parents (with scopes). Invitations never grant or remove a legal parent's rights.",
            "Invitations are parent consent to disclosure; disclosures are logged (34 CFR §99.32; SD3225-02).", "Invitees see only granted scopes.",
            rules=["R-US-FERPA-004"], review="recommended", modules=["parent_portal", "messaging"]),
    setting("parents.review_reminder_days", "Court order review reminder (days)", "O", "Court Orders", "number", 30,
            "How many days before an order's expiration to remind the campus.", "Orders expire or change.", "Creates review tasks.",
            modules=["parent_portal", "campus"], significant=False, review="none"),
]

# ---------------------------------------------------------------- parent permissions
PARENT_PERMS = [
    ("identity", "Parent or legal guardian identity", "34 CFR §99.3; Tex. Educ. Code §26.002", ["R-US-FERPA-001", "R-TX-EDC-001"], "Verified by the campus from enrollment and legal documents."),
    ("conservatorship_status", "Conservatorship status", "Tex. Fam. Code ch. 153", ["R-TX-FAM-001", "R-TX-FAM-003"], "Recorded from the order; never inferred."),
    ("view_education_records", "View educational records (grades, attendance, report cards)", "34 CFR §99.4; Tex. Educ. Code §26.004; Tex. Fam. Code §153.073(a)(3)", ["R-US-FERPA-002", "R-TX-EDC-002", "R-TX-FAM-001"], "Granted to either parent unless specifically revoked."),
    ("view_discipline", "View discipline information", "Tex. Educ. Code §26.004(b)(4)", ["R-TX-EDC-002"], "Included in written records; other students' information never shown."),
    ("receive_information", "Receive school communications and information", "Tex. Educ. Code §26.008; Tex. Fam. Code §153.073(a)(1)", ["R-TX-EDC-003", "R-TX-FAM-001"], "Required notices can't be switched off by preference."),
    ("educational_decisions", "Make educational decisions", "Tex. Fam. Code §153.132(7)-(8)", ["R-TX-FAM-003"], "Set from the order; joint arrangements need review."),
    ("communicate_with_staff", "Communicate with school personnel", "Tex. Fam. Code §153.073(a)(5)", ["R-TX-FAM-001"], "Separate from records access."),
    ("attend_events", "Attend school events and activities", "Tex. Fam. Code §153.073(a)(6)", ["R-TX-FAM-001"], "Can be limited by order or by campus safety restrictions."),
    ("participate_activities", "Participate in school activities (volunteer, chaperone)", "District policy", [], "District procedure; may require background check."),
    ("physical_possession", "Physical possession of the child", "Tex. Fam. Code §153.074; court order", ["R-TX-FAM-002"], "Set only from the order."),
    ("authorized_pickup", "Authorized pickup and release", "District procedures; court order", ["R-TX-FAM-002"], "Does not follow from records access."),
    ("contact_restrictions", "Restrictions on contact", "Court order", [], "Protective orders; enforced on messaging, events and pickup separately."),
    ("emergency_contact", "Emergency contact authorization", "Tex. Fam. Code §153.073(a)(7)", ["R-TX-FAM-001"], "Separate from pickup."),
    ("update_contact_info", "Update contact information", "District policy; order", [], "District procedure."),
]

SAFEGUARDS = [
    "No automated destruction without a verified retention rule and required approval.",
    "No destruction while an applicable hold is active.",
    "No AI-only authorization for destruction or hold release.",
    "No automatic assumption that AV means immediate destruction.",
    "No assumption that personal-device records are outside district custody.",
    "No blanket assumption that every AI prompt is a public record or that none are.",
    "No single custody flag controlling every parent permission.",
    "No legal setting may silently override another higher-authority rule.",
    "No retroactive change to existing record disposition dates without controlled approval.",
    "Every legal configuration change must be auditable.",
    "Every legal rule must have a source and verification status.",
    "Unresolved legal questions must remain visible.",
    "District administrators must be able to see downstream impacts before approving material changes.",
    "Legal holds must override routine disposition.",
    "Tenant-specific legal configurations must remain isolated.",
]

# ---------------------------------------------------------------- derived dependency registry
def dependency_registry():
    by_key = {s["key"]: s for s in SETTINGS}
    reverse = {}
    for s in SETTINGS:
        for d in s["dependent_settings"]:
            reverse.setdefault(d, []).append(s["key"])
    out = []
    for s in SETTINGS:
        rules = [r for r in RULES if s["key"] in r["setting_keys"]]
        out.append({
            "setting": s["key"],
            "dependent_settings": s["dependent_settings"],
            "depended_on_by": sorted(reverse.get(s["key"], [])),
            "affected_modules": s["affected_modules"],
            "affected_workflows": s["affected_workflows"],
            "governing_rules": sorted(set(s["governing_rules"]) | {r["rule_id"] for r in rules}),
            "required_validation": s["required_validation"],
            "potential_conflicts": s["potential_conflicts"],
            "required_approvals": s["required_approvals"],
            "migration_behavior": s["migration_behavior"],
            "rollback_behavior": s["rollback_behavior"],
        })
    missing = [d for s in SETTINGS for d in s["dependent_settings"] if d not in by_key]
    assert not missing, f"unknown dependent settings: {missing}"
    return out

CONFLICTS = [
    {"conflict_id": "CF-001", "rules": ["R-US-FERPA-002", "R-TX-EDC-001"],
     "description": "FERPA gives either parent full rights unless a document specifically revokes them; Texas Educ. Code §26.002 excludes from 'parent' a person not entitled to possession of or access to the child under a court order.",
     "consequence": "An order denying possession or access may or may not end education-record access.",
     "resolution": "escalate", "action": "Keep current education-record access, mark LEGAL REVIEW REQUIRED, open a legal review task. Never change automatically."},
    {"conflict_id": "CF-002", "rules": ["R-TX-REC-002", "R-TX-REC-017"],
     "description": "Districts may lengthen retention, but some series require destruction by a deadline.",
     "consequence": "An extension on SD3575-11 or SD3350-03 would keep records the law says to destroy.",
     "resolution": "block", "action": "Reject the extension; cite both rules."},
    {"conflict_id": "CF-003", "rules": ["R-TX-REC-017", "R-TX-REC-007"],
     "description": "A destroy-by series falls under an active hold.",
     "consequence": "Destroying violates the hold; keeping misses the deadline.",
     "resolution": "escalate", "action": "Hold wins; notify counsel; record the conflict."},
]


def build():
    return {
        "modules.json": {"about": "Module catalog used by impact analysis.", "modules": [dict(zip(["id", "name", "status", "description"], m)) for m in MODULES]},
        "texas-baseline-rules.json": {"about": "Texas and federal baseline. Centrally maintained, versioned, read-only to districts.",
                                      "baseline_version": BASELINE_VERSION, "authority_levels": AUTHORITY_LEVELS, "rules": RULES, "known_conflicts": CONFLICTS},
        "settings-registry.json": {"about": "Every legal and governance setting a district configures.", "baseline_version": BASELINE_VERSION,
                                   "categories": list(CATS.values()), "settings": SETTINGS},
        "dependency-registry.json": {"about": "Derived from settings-registry.json and the rules. Do not edit by hand.", "dependencies": dependency_registry()},
        "parent-permissions.json": {"about": "Independent permission categories. A restriction in one never propagates to another without a documented rule or approved district determination.",
                                    "categories": [dict(zip(["id", "name", "legal_basis", "rules", "note"], p)) for p in PARENT_PERMS]},
        "platform-safeguards.json": {"about": "Architectural requirements. Not district-configurable.", "safeguards": [{"id": f"SG-{i+1:02d}", "text": t} for i, t in enumerate(SAFEGUARDS)]},
    }


def main():
    files = {k: json.dumps(v, ensure_ascii=False, indent=2) + "\n" for k, v in build().items()}
    if "--check" in sys.argv:
        stale = [k for k, v in files.items() if not (HERE / k).exists() or (HERE / k).read_text(encoding="utf-8") != v]
        print("up to date" if not stale else f"OUT OF DATE: {stale}")
        sys.exit(1 if stale else 0)
    for k, v in files.items():
        (HERE / k).write_text(v, encoding="utf-8")
    print(f"{len(RULES)} rules, {len(SETTINGS)} settings, {len(PARENT_PERMS)} parent permissions, {len(MODULES)} modules")


if __name__ == "__main__":
    main()
