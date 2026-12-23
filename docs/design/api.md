# The K12 Stack API

Held work, December 23, 2026. Off until a System Architect turns it on.

## Who may use it

- **A district key** belongs to one named program. An architect chooses its stacks. It reads a stack only after the head of that office agrees, and never more than that head can see.
- **A person's key** is for someone an architect added, with an end date. It uses that person's own row rules, and it stops when their access ends.

## How a call works

`supabase/functions/api` takes the key in the Authorization header, hashes it and asks `api_read` or `api_write`. The organization is part of the key, so nothing searches across districts. Only the hash is kept.

- `GET /v1` says what this key may read or send.
- `GET /v1/lists/{list}?from=0&limit=200` returns up to 500 rows.
- `POST /v1/sheets/{sheet}` sends rows through the same checks as a file. Add `?check=1` to try them without saving. Only sheets marked `api_ok` take rows.

Limits: 60 calls a minute, 5,000 a day. Keys end within a year. Every call is logged, refused ones too, without the rows.

## Private details

Every column that names a person, reaches a person or was typed by one is left out. An architect may allow one column to one named program, with a reason and an end date (`api_allowances`); the other architects and the head of that office are told.

Never in the API: student records, pay, grades, appraisals, approvals, payments, signatures and sealed records.

`core/tests/api_demo.test.sql` reads every list and fails if a staff, student or guardian name, email or phone number comes out.
