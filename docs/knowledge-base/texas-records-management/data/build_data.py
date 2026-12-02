#!/usr/bin/env python3
"""Build the structured retention-series data from the transcribed source tables.

Input:  data/source/*.tsv   (transcribed from TSLAC's official web editions; see data/README.md)
Output: data/retention-series.json and data/retention-series.csv

Run:    python3 docs/knowledge-base/texas-records-management/data/build_data.py
Check:  python3 docs/knowledge-base/texas-records-management/data/build_data.py --check
        (fails if the committed JSON/CSV are out of date with the source tables)

This script never computes expiration dates. Retention periods are copied verbatim.
"""
import csv
import io
import json
import re
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
LAST_VERIFIED = "2026-12-02"

SCHEDULES = {
    "SD": {
        "file": "sd_third_edition.tsv",
        "schedule_version": "Third Edition (TSLAC web edition states effective May 23, 2018)",
        "rule": "13 TAC §7.131 (adopted as a separate rule effective December 25, 2025; formerly 13 TAC §7.125(a)(6))",
        "source_url": "https://www.tsl.texas.gov/slrm/localretention/schedule_sd",
        "source_revision_date": "2018-05-23",
    },
    "GR": {
        "file": "gr_revised_fifth_edition.tsv",
        "schedule_version": "Revised Fifth Edition (TSLAC lists effective April 17, 2016)",
        "rule": "13 TAC §7.126 (adopted as a separate rule effective December 25, 2025; formerly 13 TAC §7.125(a)(1))",
        "source_url": "https://www.tsl.texas.gov/slrm/localretention/schedule_gr",
        "source_revision_date": "2016-04-17",
    },
}

# Rows whose retention cell holds several sub-periods for numbered sub-items. The verbatim
# text is kept; a person must read the full row on the official schedule before any rule is
# configured from it. (Cells abridged during the first capture were completed from TSLAC's
# Word editions on 2026-12-02 with compare_word_edition.py and are no longer listed here.)
NEEDS_REVIEW = {
    "SD3225-02c": "Retention cell covers two numbered sub-items (consent from parent / from eligible student).",
    "SD3225-02d": "Retention cell covers two numbered sub-items.",
    "SD3300-06a": "Retention cell covers two numbered sub-items (medical / conscience-based affidavits).",
    "SD3600-03": "Retention cell holds two periods ('5 years. AV.') for sub-items not captured.",
    "GR1000-01a": "Retention cell covers numbered sub-items ('2 years. PERMANENT.').",
    "GR1000-21b": "Retention cell covers two numbered sub-items (federal / other elections).",
    "GR1000-41a": "Retention cell covers six sub-items.",
    "GR1025-30a": "Retention cell holds two periods ('FE + 5 years. PERMANENT.').",
    "GR1050-07": "Retention cell covers several sub-items.",
    "GR1050-08b": "Retention cell covers several sub-items.",
    "GR1050-22b": "Retention cell covers two sub-items.",
    "GR1050-22d": "Retention cell covers three sub-items.",
    "GR1050-32b": "Retention cell covers two sub-items.",
    "GR1050-52d": "Retention cell holds two periods.",
    "GR1075-18a": "Retention cell covers two numbered sub-items ('1 year. Life of asset.').",
    "GR1075-18b": "Retention cell covers two numbered sub-items ('1 year. 5 years.').",
}

# Where TSLAC's web edition (captured 2026-11-29) and TSLAC's Word edition (compared 2026-12-02)
# of the same schedule do not agree. Neither is silently preferred: the captured value stays,
# and the difference is carried on the row. None of these touches a retention period.
WORD_EDITION_DIFFERS = {
    "GR1000-43": "Title ends QUESTIONNAIRE in the web edition and QUESTIONNAIRES in the Word edition.",
    "GR1075-04": "The Word edition's title continues 'AND CERTIFICATION'; the web edition's stops at '(TIN)'.",
    "GR1050-07": "Remarks refer to Retention Note (f) 'in Part 3 of this schedule' in the web edition and 'on page 1 of this schedule' in the Word edition; the Word edition's text is the one kept, because the captured cell was abridged.",
    **{n: "Marked with an asterisk (changed in this edition) in the web edition and not in the Word edition."
       for n in ("GR1000-20b", "GR1000-37", "GR1000-39", "GR1050-33", "GR1050-34", "GR5750-02", "GR5825-06")},
}

# K12 Stack's suggested department owners. This is a product recommendation for routing,
# not a legal assignment; each district sets its own custodians.
DEPT_RULES = [
    ("SD3200", ["Student Services", "Campus Administration"]),
    ("SD3225", ["Student Services", "Campus Administration"]),
    ("SD3250-0", ["Special Education"]),
    ("SD3250-08", ["Curriculum and Instruction", "Student Services"]),
    ("SD3250-16", ["Curriculum and Instruction"]),
    ("SD3250-2", ["Student Services"]),
    ("SD3250-3", ["Student Services"]),
    ("SD3250-4", ["Student Services", "Finance and Accounting"]),
    ("SD3275", ["Student Services", "Campus Administration"]),
    ("SD3300", ["Student Services"]),
    ("SD3325", ["Curriculum and Instruction", "Campus Administration"]),
    ("SD3350", ["Campus Administration", "Student Services"]),
    ("SD3375", ["Curriculum and Instruction"]),
    ("SD3400", ["Curriculum and Instruction"]),
    ("SD3425", ["Superintendent and Board", "Curriculum and Instruction", "Campus Administration"]),
    ("SD3450", ["Food Service"]),
    ("SD3475", ["Curriculum and Instruction", "Purchasing and Procurement"]),
    ("SD3500", ["Transportation"]),
    ("SD3525", ["Risk Management and Safety", "Campus Administration"]),
    ("SD3550", ["Finance and Accounting"]),
    ("SD3575", ["Human Resources"]),
    ("SD3600", ["Technology and Information Systems", "Student Services"]),
    ("SD3625-04", ["Athletics"]),
    ("SD3625-05", ["Athletics", "Campus Administration"]),
    ("SD3625-06", ["Athletics", "Student Services"]),
    ("SD3625-07", ["Campus Administration", "Risk Management and Safety"]),
    ("SD3625-08", ["Risk Management and Safety"]),
    ("SD3625-03", ["Superintendent and Board"]),
    ("SD3625", ["Curriculum and Instruction", "Superintendent and Board"]),
    ("SD3650", ["Curriculum and Instruction", "Campus Administration"]),
    ("GR1000-0", ["Superintendent and Board"]),
    ("GR1000-33", ["Communications and Public Information"]),
    ("GR1000-34", ["Communications and Public Information"]),
    ("GR1000-37", ["Communications and Public Information"]),
    ("GR1000-39", ["Communications and Public Information"]),
    ("GR1000-25", ["Purchasing and Procurement"]),
    ("GR1000-29", ["Risk Management and Safety"]),
    ("GR1000-46", ["Risk Management and Safety"]),
    ("GR1000-20", ["Risk Management and Safety"]),
    ("GR1000-42", ["Risk Management and Safety"]),
    ("GR1000", ["Superintendent and Board"]),
    ("GR1025", ["Finance and Accounting"]),
    ("GR1050", ["Human Resources"]),
    ("GR1075-0", ["Purchasing and Procurement"]),
    ("GR1075-16", ["Design and Construction"]),
    ("GR1075-15", ["Risk Management and Safety"]),
    ("GR1075-17", ["Risk Management and Safety"]),
    ("GR1075-22", ["Campus Administration", "Risk Management and Safety"]),
    ("GR1075-25", ["Risk Management and Safety"]),
    ("GR1075-4", ["Technology and Information Systems"]),
    ("GR1075", ["Maintenance and Facilities"]),
    ("GR5750", ["Risk Management and Safety"]),
    ("GR58", ["Technology and Information Systems"]),
]

FIELDS = [
    "jurisdiction", "schedule_code", "schedule_version", "schedule_rule",
    "record_series_number", "edition_change_marker", "part", "record_series_title",
    "record_description", "description_abridged", "retention_period", "retention_trigger",
    "applicable_remarks", "remarks_abridged", "record_type", "legal_authority",
    "source_url", "source_revision_date", "last_verified_date", "verification_status",
    "verification_note", "binding_text_check", "district_local_extension", "applicable_departments",
]


def departments(num):
    for prefix, depts in DEPT_RULES:
        if num.startswith(prefix):
            return depts
    return []


# retention_trigger is a K12 Stack search label derived from the verbatim text, not a legal
# reading. Compound periods ("whichever sooner/later", "or", several sentences) are never
# simplified to a single trigger.
TRIGGERS = [
    (r"whichever|, or |\. [A-Z0-9]|; ", "compound (read retention period text)"),
    (r"^PERMANENT", "none (permanent)"),
    (r"^AV", "administrative value ends (district determines)"),
    (r"^US", "superseded"),
    (r"^FE", "fiscal year end"),
    (r"^CE", "calendar year end"),
    (r"^LA", "life of asset"),
    (r"date of withdrawal", "student withdrawal"),
    (r"[Cc]essation of services", "cessation of services"),
    (r"date of separation", "employee separation"),
    (r"after (the )?expiration or termination", "expiration or termination of instrument"),
    (r"^\d+ (years?|months?|days?)\.?$", "creation of record (calendar years unless stated; see schedule introduction)"),
]


def trigger(ret):
    for pattern, label in TRIGGERS:
        if re.search(pattern, ret):
            return label
    return "see retention period text"


def authority(rule, remarks):
    cites = re.findall(r"(By (?:law|regulation|Regulation|law and regulation|regulation and law)[^.]*?(?:\.\s|$))", remarks)
    parts = [rule] + [c.strip() for c in cites]
    return "; ".join(parts)


def build_rows():
    out = []
    for code, meta in SCHEDULES.items():
        text = (HERE / "source" / meta["file"]).read_text(encoding="utf-8")
        reader = csv.reader(io.StringIO(text), delimiter="\t", quoting=csv.QUOTE_NONE)
        header = next(reader)
        for raw in reader:
            if not raw or not raw[0].strip():
                continue
            r = dict(zip(header, raw + [""] * (len(header) - len(raw))))
            num = r["record_series_number"].strip()
            title = r["record_series_title"].strip()
            ret = r["retention_period"].strip()
            rem = r["applicable_remarks"].strip()
            if title.startswith("[WITHDRAWN"):
                rtype, status, note = "withdrawn", "VERIFIED", "Withdrawn on the official schedule; use the cross-referenced series."
            elif not ret:
                rtype, status, note = "group_heading", "VERIFIED", "Group heading; retention is set on the lettered sub-series."
            elif num in NEEDS_REVIEW:
                rtype, status, note = "series", "REQUIRES REVIEW", NEEDS_REVIEW[num]
            else:
                rtype, status, note = "series", "VERIFIED", "Number, title and retention period transcribed from the TSLAC web edition and compared with TSLAC's Word edition of the schedule on 2026-12-02."
            if num in WORD_EDITION_DIFFERS:
                note += " Editions differ: " + WORD_EDITION_DIFFERS[num]
            out.append({
                "jurisdiction": "Texas",
                "schedule_code": code,
                "schedule_version": meta["schedule_version"],
                "schedule_rule": meta["rule"],
                "record_series_number": num,
                "edition_change_marker": r["asterisk"].strip() == "*",
                "part": r["part"].strip(),
                "record_series_title": title,
                "record_description": r["record_description"].strip() or None,
                "description_abridged": "…" in r["record_description"],
                "retention_period": ret or None,
                "retention_trigger": trigger(ret) if ret else None,
                "applicable_remarks": rem or None,
                "remarks_abridged": "…" in rem,
                "record_type": rtype,
                "legal_authority": authority(meta["rule"], rem),
                "source_url": meta["source_url"],
                "source_revision_date": meta["source_revision_date"],
                "last_verified_date": LAST_VERIFIED,
                "verification_status": status,
                "verification_note": note,
                "binding_text_check": "Compared with TSLAC's Word edition of the schedule on 2026-12-02. PENDING: compare with the figure adopted at " + meta["rule"].split(" (")[0],
                "district_local_extension": None,
                "applicable_departments": departments(num),
            })
    return out


def render(rows):
    js = json.dumps({
        "about": "Texas local government retention series for public school districts. Retention periods are verbatim and are minimums. Never compute an expiration date from a row whose verification_status is not VERIFIED. See ../02-retention-schedules.md.",
        "generated_by": "data/build_data.py",
        "last_verified_date": LAST_VERIFIED,
        "count": len(rows),
        "series": rows,
    }, ensure_ascii=False, indent=2) + "\n"
    buf = io.StringIO()
    w = csv.DictWriter(buf, fieldnames=FIELDS, lineterminator="\n")
    w.writeheader()
    for r in rows:
        flat = dict(r)
        flat["applicable_departments"] = "; ".join(r["applicable_departments"])
        w.writerow(flat)
    return js, buf.getvalue()


def main():
    rows = build_rows()
    js, cs = render(rows)
    jp, cp = HERE / "retention-series.json", HERE / "retention-series.csv"
    if "--check" in sys.argv:
        ok = jp.exists() and cp.exists() and jp.read_text(encoding="utf-8") == js and cp.read_text(encoding="utf-8") == cs
        print("up to date" if ok else "OUT OF DATE: run build_data.py")
        sys.exit(0 if ok else 1)
    jp.write_text(js, encoding="utf-8")
    cp.write_text(cs, encoding="utf-8")
    counts = {}
    for r in rows:
        counts[(r["schedule_code"], r["verification_status"], r["record_type"])] = counts.get((r["schedule_code"], r["verification_status"], r["record_type"]), 0) + 1
    for k in sorted(counts):
        print(k, counts[k])


if __name__ == "__main__":
    main()
