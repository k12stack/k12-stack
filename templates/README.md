# Bulk import templates

Everything a district sets up can be loaded in bulk: the org chart, job titles, staff and their roles, approval paths, settings, shared records, vendors, contracts, budgets, assets, inventory, inspection points, rental venues and blackouts, bookings, capital projects and project budgets.

- `k12-stack-import-templates.xlsx`: one sheet per kind, with a How to use sheet, required columns in yellow, help on every header, dropdowns where only certain values are allowed, and one example row.
- `csv/<kind>.csv`: the same, one file per kind (header plus the example row).
- `import-spec.json`: the column definitions the app and the database share.

## How a load works
1. On **Core › Import**, pick the kind, then upload the sheet (CSV or Excel).
2. **Check** runs every row through the same server functions as the screens, then undoes everything and lists problems by row.
3. **Load** does the same and keeps the result, but only if every row passes. One bad row means nothing is saved.
4. Every load runs with your own permissions and is recorded in the import history and the audit log.

An unchanged example row is skipped. Load in the order on the How to use sheet: org chart, job titles, people, then org chart again to set department heads, then the rest.

## Changing a template
Edit `scripts/import_spec.py`, then run `python3 scripts/build_templates.py`. It rewrites the CSVs, the workbook, `import-spec.json` and `supabase/seed/import_kinds.sql`; copy that last file's rows into a new migration. The tests check that the CSVs and the spec agree.
