#!/usr/bin/env python3
"""Generate 03-records-by-department.md from data/retention-series.json.

Run after build_data.py:
    python3 docs/knowledge-base/texas-records-management/data/build_department_index.py
    python3 docs/knowledge-base/texas-records-management/data/build_department_index.py --check
"""
import json
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
OUT = HERE.parent / "03-records-by-department.md"

DEPARTMENTS = [
    ("Superintendent and Board", "Board meetings, minutes, policies, accreditation, improvement plans, district calendar."),
    ("Finance and Accounting", "Audits, budgets, bonds, ledgers, payables, receivables, grants."),
    ("Human Resources", "Personnel files, certification, appraisal, payroll, leave, benefits, hiring."),
    ("Transportation", "Driver records, rider lists, routes, bus maintenance, bus video."),
    ("Maintenance and Facilities", "Work orders, inspections, vehicle and equipment records."),
    ("Design and Construction", "Construction project records."),
    ("Technology and Information Systems", "System, security, software, network and E-Rate records; PEIMS submissions."),
    ("Curriculum and Instruction", "Curriculum guides, lesson plans, textbooks, CTE, driver education, library, G/T."),
    ("Special Education", "Special education student records, rosters, classroom video."),
    ("Student Services", "Academic, FERPA, health, attendance, counseling, 504, dyslexia, migrant, homeless."),
    ("Athletics", "UIL records, extracurricular selection, student drug testing."),
    ("Food Service", "Meal counts, free and reduced-price applications, menus, inspections."),
    ("Purchasing and Procurement", "Bids, purchase orders, contracts, vendor lists."),
    ("Campus Administration", "Campus copies of student, discipline, attendance, visitor and safety records."),
    ("Risk Management and Safety", "Accidents, insurance, claims, waivers, fire drills, hazard communication, surveillance."),
    ("Communications and Public Information", "Public relations, publications, images, Public Information Act requests."),
]

HEADER = """# 03. Records by department

Version 1.0.0 · Last verified 2026-11-29 · **Generated** by `data/build_department_index.py` from `data/retention-series.json`. Do not edit by hand.

Which department keeps a record is a **district decision** (LGC §203.022; Schedule SD introduction: the district decides which copy is the official record and where it is kept). The department lists below are K12 Stack's suggested owners for routing and review. They are not legal assignments. A series can appear under more than one department; only one department should hold the official record.

Retention periods are copied verbatim from TSLAC's web editions. Rows marked **REQUIRES REVIEW** cover several sub-items in one cell or were abridged on capture: read the full row on the official schedule before relying on it. Group headings and withdrawn series are omitted here; they are in the CSV.

Links: [Schedule SD](https://www.tsl.texas.gov/slrm/localretention/schedule_sd) · [Schedule GR](https://www.tsl.texas.gov/slrm/localretention/schedule_gr) · [full data](data/retention-series.csv)

"""


def esc(s):
    return (s or "").replace("|", "\\|")


def render():
    data = json.loads((HERE / "retention-series.json").read_text(encoding="utf-8"))
    rows = [r for r in data["series"] if r["record_type"] == "series"]
    out = [HEADER]
    out.append("## Departments\n")
    for name, _ in DEPARTMENTS:
        anchor = name.lower().replace(" ", "-")
        out.append(f"- [{name}](#{anchor})")
    out.append("")
    for name, blurb in DEPARTMENTS:
        mine = [r for r in rows if name in r["applicable_departments"]]
        out.append(f"## {name}\n")
        out.append(f"{blurb} {len(mine)} series.\n")
        out.append("| Series | Title | Description | Retention period | Status |")
        out.append("|---|---|---|---|---|")
        for r in mine:
            out.append(
                f"| {r['record_series_number']} | {esc(r['record_series_title'])} | {esc(r['record_description'])} | {esc(r['retention_period'])} | {r['verification_status']} |"
            )
        out.append("")
    unmapped = [r["record_series_number"] for r in rows if not r["applicable_departments"]]
    if unmapped:
        out.append("## Not yet mapped\n")
        out.append(", ".join(unmapped) + "\n")
    return "\n".join(out).rstrip() + "\n"


def main():
    text = render()
    if "--check" in sys.argv:
        ok = OUT.exists() and OUT.read_text(encoding="utf-8") == text
        print("up to date" if ok else "OUT OF DATE: run build_department_index.py")
        sys.exit(0 if ok else 1)
    OUT.write_text(text, encoding="utf-8")
    print(f"wrote {OUT.name}")


if __name__ == "__main__":
    main()
