# Wave 1 summary for the owner (2026-12-03)

Branch `w1/wave-1`, migrations 0142–0150. Nothing has been applied to the Supabase project. Payroll runs on synthetic
data only (decision 0003, G1); no full Social Security, bank or routing number is stored anywhere (G4).

## Live once merged and applied
| Area | What works | Design note |
|---|---|---|
| Sign-in | Microsoft (Entra), Google and email; ClassLink and Clever as OpenID Connect providers; district rules for providers, email domains and Microsoft tenants; a staff record links only to a verified email | `docs/design/sign-in.md`, `docs/design/rostering-sync.md` |
| Notifications | One bell for every stack; each person's channels and quiet hours; required topics can't be turned off; numbers in a message are masked | `docs/design/communications.md` |
| Communications Stack | Audiences from Core and Student Records (parent rights applied), drafts and versions, second-person approval above a threshold, scheduled sends, emergency alert templates with named senders, family inbox, delivery reports | `docs/design/communications.md` |
| State reporting service | Collections, feeds from each stack, runs, every department signs its own part, sealing with a hash, submission receipts, daily would-fail checks | `docs/design/state-reporting.md` |
| Payroll | Learns pay only from HR's events; pay groups, codes, deductions with yearly limits, deposit elections (last four), adjustments with a second person, deterministic draft runs with explanations and exceptions, approve, release, numbered checks, the ledger entry, pay stubs and notices, void and reissue, parallel run and cut-over | `docs/design/payroll.md` |
| Sync | Where each kind of data lives; preview, apply, undo; conflicts stop one record; never deletes; read-only screens while kept elsewhere; scheduled runs with an end-share limit; OneRoster 1.2 and Ed-Fi pulls | `docs/design/rostering-sync.md` |

## Labelled "Pause and confirm", and the file that clears it
| What waits | Where it shows | File |
|---|---|---|
| Federal withholding, Social Security, Medicare; whether each code is taxable | Every pay run (blocks approval) | P-01 (IRS Pub. 15-T and 15, with worked examples) |
| TRS rates and creditable codes; the TRS report | Every pay run; Payroll reports | P-03 |
| Whether the district takes part in Social Security | Payroll overview | A CFO setting (no file) |
| Withholding orders deducted by limit and priority | A run with an order on file | P-06 |
| Quarterly federal, W-2, state wage files | Payroll totals worksheet (unverified) | P-04, P-05 |
| Another payroll system's register layout | Parallel run uses K12 Stack's template | P-07 |
| Direct deposit | Every paycheck is a check | V-19 (the bank's file layout) |
| Texts for messages and alerts | Compose and Alerts | C-01 |
| The first state collection and its deadlines | Core › Reporting | R-01 |
| A paper W-4 entered by Payroll | Elections | P-01 |

## Owner steps
1. Review and merge `w1/wave-1` (it touches money: payroll and its ledger posting). Then **Apply migrations** and
   **Load demo**.
2. Microsoft: register the Entra app and turn on the Azure provider in Supabase (`docs/design/sign-in.md`).
3. ClassLink and Clever: add `custom:classlink` and `custom:clever` in Supabase Auth and list them in
   `K12_CONFIG.customProviders` (`docs/design/rostering-sync.md`).
4. One random value as the Vault secret `k12_kick_secret` and the Edge Function secret `KICK_SECRET`.
5. Deploy `oneroster-pull` if you want network rosters or scheduled sync (`docs/security.md`).
6. Supply the source files above; each one turns a "Pause and confirm" into a working step.
7. Before real payroll: the entity that owns the project, a named second reviewer, and a signed parallel-run cut-over.
   Until then nothing in K12 Stack claims to replace a district's payroll or ERP.
