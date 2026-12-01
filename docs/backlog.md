# Backlog

Work that is worth doing and is not in the current work order. One line each. Nothing here is approved to build: an item moves into a work order first.

## Core
- Require a shared secret from pg_net when calling `email-send` and `sms-send`, so only the database can start a send run (docs/security.md › Edge Functions).
- Owner decision: deploy `wo-intake`, `lti`, `mcp` and `canva` with their secrets, or leave them off; if off, their screens should say "Not connected in this demo" instead of failing.
- Core overview: the "Set up a district in this order" steps render as squeezed ovals at 1440px wide (seen 2026-12-01).

## Business and Finance
- Split app/pages/money.js (94 KB) by department, Purchasing and Accounts Payable, and bring the budget test's per-file limit (app/tests/budget.test.mjs, 100 KB) down to 90 KB.
- BF-20: closing to fund balance.
- The remaining BF items in `docs/design/finance-ledger.md`.

## Work Order

## Facility Rental

## Project Management

## Human Resource

## Employee
- The substitute events are named `student.sub.*`, from before the split. Rename to the Employee Stack's module, with a migration that moves subscriptions.

## Teaching and Learning

## Student Records

## Information Technology

## Energy Management

## Transportation

## Board and Governance

## Communications

## District AI Assistant

## Website
- Task 4b, still to do: recapture every live stack's screenshot from the demo and add Employee, Teaching and Learning, Student Records and Information Technology.
