#!/usr/bin/env python3
"""Compare the captured schedule rows with TSLAC's Word edition of the same schedule, and
complete any cell that was abridged during capture.

    python3 compare_word_edition.py SD /path/to/Schedule_SD_3rd_Edition.docx          # report only
    python3 compare_word_edition.py GR /path/to/Schedule_GR_Revised_5th.docx --fill   # also complete abridged cells

The Word files are TSLAC's and are not kept in this repository; SOURCES.md records the name and SHA-256
of the copies that were compared. Needs python-docx.

What --fill does, and all it does: where a captured cell ends in "…" and the Word edition's cell
begins with the same text, the captured cell is replaced by the Word edition's full text. A cell
that is not abridged is never changed, even where the two differ: differences are printed for a
person to resolve under GOVERNANCE.md ("Do not silently overwrite").
"""
import csv, re, sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
FILES = {"SD": "sd_third_edition.tsv", "GR": "gr_revised_fifth_edition.tsv"}
CELLS = {"record_series_title": "title", "record_description": "desc", "retention_period": "ret", "applicable_remarks": "rem"}


def flat(s):
    return re.sub(r"\s+", " ", (s or "").replace("\xa0", " ")).strip()


def loose(s):
    """For comparing only: typography and case do not make two cells different."""
    s = flat(s)
    for a, b in (("–", "-"), ("—", "-"), ("’", "'"), ("‘", "'"), ("“", '"'), ("”", '"')):
        s = s.replace(a, b)
    return re.sub(r"\s*-\s*", "-", s).rstrip(".").lower()


def word_rows(path):
    import docx
    out = {}
    for t in docx.Document(path).tables:
        for r in t.rows:
            c = [flat(x.text) for x in r.cells]
            if len(c) < 5 or c[0].lower().startswith("record number"):
                continue
            num = re.sub(r"\s+", "", c[0])            # the Word file breaks "SD3500- 07d" across a line
            star = num.startswith("*")
            num = num.lstrip("*")
            if not re.match(r"^[A-Z]{2}\d{4}-\d{2,3}[a-z]{0,2}$", num) or num in out:
                continue
            out[num] = {"title": c[1], "desc": c[2], "ret": c[3], "rem": c[4], "star": star}
    return out


def main():
    code, path, fill = sys.argv[1], sys.argv[2], "--fill" in sys.argv
    tsv = HERE / "source" / FILES[code]
    # Read and written the way build_data.py reads it: tabs, no quoting, short rows left short.
    with open(tsv, newline="") as f:
        raw = list(csv.reader(f, delimiter="\t", quoting=csv.QUOTE_NONE))
    fields = raw[0]
    rows = [dict(zip(fields, r + [""] * (len(fields) - len(r)))) for r in raw[1:] if r]
    word = word_rows(path)
    same = filled = 0
    differ, unresolved, markers, missing = [], [], [], []
    for r in rows:
        w = word.get(r["record_series_number"])
        if w is None:
            missing.append(r["record_series_number"])
            continue
        if (r["asterisk"].strip() == "*") != w["star"]:
            markers.append(r["record_series_number"])
        for col, key in CELLS.items():
            have, full = flat(r[col]), w[key]
            if "…" in have:
                head = loose(have.split("…")[0])
                if have.rstrip().endswith("…") and loose(full).startswith(head):
                    if fill:
                        r[col] = full
                    filled += 1
                else:
                    unresolved.append((r["record_series_number"], col))
            elif loose(have) == loose(full):
                same += 1
            else:
                differ.append((r["record_series_number"], col, have[:70], full[:70]))
    extra = [k for k in word if k not in {r["record_series_number"] for r in rows}]
    print(f"{code}: {len(rows)} captured rows, {len(word)} rows in the Word edition")
    print(f"  cells identical: {same}; abridged cells the Word edition completes: {filled}{' (written)' if fill else ''}")
    print(f"  abridged cells not completed: {len(unresolved)} {unresolved[:8]}")
    print(f"  cells that differ: {len(differ)}")
    for d in differ:
        print("   ", d[0], d[1], "| captured:", d[2], "| Word:", d[3])
    print(f"  change marker differs: {len(markers)} {markers}")
    print(f"  captured but not in the Word edition: {missing}")
    print(f"  in the Word edition but not captured: {extra}")
    if fill:
        with open(tsv, "w", newline="") as f:
            for cells in [fields] + [[r[k] for k in fields] for r in rows]:
                if any("\t" in c or "\n" in c for c in cells):
                    raise SystemExit("a cell holds a tab or a line break; not written")
                while len(cells) > 1 and cells[-1] == "" and cells is not fields:
                    cells = cells[:-1]
                f.write("\t".join(cells) + "\n")


if __name__ == "__main__":
    main()
