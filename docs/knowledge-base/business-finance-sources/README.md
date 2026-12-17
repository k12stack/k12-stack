# Business and Finance source pack

The documents the Business and Finance Stack is built against. A legal or state fact goes on a screen only after
someone has read it in a file here.

## The rule

1. When a task in the work order says **SOURCE**, read the named file in this folder. Do not look for the document
   on the open web: these are long PDFs, portals behind a sign-in and bank specifications, and a wrong edition picked
   up from a search would become the stack's cited authority.
2. Record what you read in `app/sources.js`: the citation, the date you read it as `verified`, and the path of the
   file as `file`. Put the same citation and date in the migration comment.
3. If the file is not here, do what the task's "Without the file" line says and write
   `UNVERIFIED — LEGAL REVIEW REQUIRED` in the code comment, on the screen and in the pull request. Never fill the
   gap from memory.

The payroll rates (P-01 and P-03) are the one exception to rule 1. On 2026-12-17 the owner asked that the tax and
TRS rates be read from their publishers' own sites, since they are public. Each was read there and confirmed on a
second official page; `P-01/SOURCE.md`, `P-03/SOURCE.md` and `payroll-rates-update.md` say how, and when to check again.

`stacks/tests/source-pack.test.mjs` holds the build to this: a source marked verified after 2026-12-01 must name a
file that exists under `docs/knowledge-base/`.

## Layout

One folder per id in `SOURCES.md`. Each folder holds the document and a `SOURCE.md` with:

- the document's full name and its edition or year
- where it came from (the agency page or the person who supplied it)
- the date it was downloaded
- for a district's own policy: the district, the policy code and its adoption date
- every fact taken from it, with its section and page, and what uses it

A document the repository should not redistribute (an agency's or a bank's own publication) stays out. Its
`SOURCE.md` then carries the file name, size and SHA-256 of what was read, so the same file can be fetched and
checked, and `app/sources.js` names the `SOURCE.md` as the `file`.

Supplying a file is the owner's job, or that of someone who knows which document is the real one. When one is added,
change its status in `SOURCES.md` from `not supplied` to the date it was added.

## What a file does not settle

- Lease and subscription accounting and depreciation need an accountant to confirm the calculation. They stay
  `LEGAL REVIEW REQUIRED` with or without a document.
- What only a district can answer is a setting with a basis, not a source: the board threshold and approval limits,
  whether the board meets more often than monthly, a capital asset threshold, mileage and per-diem rates, and
  whether the board has adopted higher federal procurement thresholds.

Synthetic data only: a sample export or bank file placed here must not contain a real account number, tax id or
person.
