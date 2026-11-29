#!/usr/bin/env python3
"""Validate the legal-governance registries against their schemas and against each other.

    python3 docs/knowledge-base/legal-governance/reference-model/validate.py

Checks: JSON Schema validity; every rule cites a source in the library (unless UNVERIFIED);
VERIFIED rules cite only VERIFIED/REGULATORY GUIDANCE sources; every module and setting referenced
exists; every setting's governing rule exists; the district template validates.
"""
import json
import sys
from pathlib import Path

import jsonschema

KB = Path(__file__).resolve().parent.parent
load = lambda p: json.loads((KB / p).read_text(encoding="utf-8"))


def main():
    errors = []
    schema = {n: load(f"schemas/{n}.schema.json") for n in ["legal-rule", "setting-definition", "district-config"]}
    rules = load("data/texas-baseline-rules.json")["rules"]
    settings = load("data/settings-registry.json")["settings"]
    modules = {m["id"] for m in load("data/modules.json")["modules"]}
    sources = {s["id"]: s for s in load("sources/source-library.json")["sources"]}
    rule_ids = {r["rule_id"] for r in rules}
    keys = {s["key"] for s in settings}

    for r in rules:
        for e in jsonschema.Draft202012Validator(schema["legal-rule"]).iter_errors(r):
            errors.append(f"{r['rule_id']}: {e.message}")
        if r["verification_status"] != "UNVERIFIED" and not r["source_ids"]:
            errors.append(f"{r['rule_id']}: no source")
        for sid in r["source_ids"]:
            if sid not in sources:
                errors.append(f"{r['rule_id']}: unknown source {sid}")
            elif r["verification_status"] == "VERIFIED" and sources[sid]["status"] not in ("VERIFIED", "REGULATORY GUIDANCE"):
                errors.append(f"{r['rule_id']}: VERIFIED rule cites unverified source {sid}")
        if r["verification_status"] == "LEGAL REVIEW REQUIRED" and not r["legal_review_required"]:
            errors.append(f"{r['rule_id']}: status LEGAL REVIEW REQUIRED but legal_review_required is false")
        errors += [f"{r['rule_id']}: unknown module {m}" for m in r["applicable_modules"] if m not in modules]
        errors += [f"{r['rule_id']}: unknown setting {k}" for k in r["setting_keys"] if k not in keys]
    for s in settings:
        for e in jsonschema.Draft202012Validator(schema["setting-definition"]).iter_errors(s):
            errors.append(f"{s['key']}: {e.message}")
        errors += [f"{s['key']}: unknown module {m}" for m in s["affected_modules"] if m not in modules]
        errors += [f"{s['key']}: unknown rule {x}" for x in s["governing_rules"] if x not in rule_ids]
    tpl = load("templates/district-config.template.json")
    for e in jsonschema.Draft202012Validator(schema["district-config"]).iter_errors(tpl):
        errors.append(f"template: {e.message}")
    errors += [f"template: unknown setting {k}" for k in tpl["values"] if k not in keys]

    if errors:
        print("\n".join(errors))
        sys.exit(1)
    print(f"ok: {len(rules)} rules, {len(settings)} settings, {len(modules)} modules, {len(sources)} sources")


if __name__ == "__main__":
    main()
