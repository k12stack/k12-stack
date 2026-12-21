# Review of the earlier k12stack repos

Reviewed November 2026 before archiving. Archived repos stay readable (GitHub › repo › Settings › Unarchive to reopen).
This page records what each had and what K12 Stack should take from it, so nothing useful is lost.

| Repo | What it was | Status |
|---|---|---|
| WEB | The k12stack.org website (Next.js 14) | Active: it is the live site |
| PMS | Project management portal (React + Vite, one 580 KB `App.jsx`, own Supabase project) | Archived |
| WOS | Work order app v7 (React + Vite, one 450 KB `K12Stack_WO.jsx`) | Archived |
| CORE | "Base system": the same work order app loaded from `main.jsx` | Archived |
| Credential-Compliance | Staff credential tracker (React + Supabase) | Archived |
| EMS, FRS, WCS, Website | Empty (no files) | Archived |
| RRO | Roberts Rules coach for board trustees (Next.js + Expo + Supabase + Claude) | Active: separate product |
| Pyannote | Fork of pyannote.audio, speaker diarization (for RRO meeting audio) | Active: used by RRO |

## Ideas to bring into K12 Stack

### From PMS (Project Management Stack, next phases)
Already built in K12 Stack: RFIs, submittals, change orders, pay applications, retainage, board report, public dashboard.
Worth adding next, in roughly this order:
1. **Contractor portal**: vendors see only their project, submit pay applications and compliance documents, answer RFIs. PMS had this as a third portal; K12 Stack would add a vendor sign-in like the renter accounts in Facility Rentals.
2. **Schedule**: milestones and a Gantt view with a today line and planned-versus-actual progress; a "PM grade" for each project manager based on schedule and budget performance.
3. **Daily logs, field photos, weather, safety observations and punch lists** (field records; Supabase Storage for photos).
4. **Risk register, earned value (EVM) and cash-flow drawdown** for the bond program.
5. **Compliance**: Davis-Bacon certified payroll for federally funded work, HUB/SBE participation, HB 3 background checks for contractor staff on campuses, insurance and bonding expirations.
6. **Board packets** generated from the board report.
7. **Vendor scorecards** feeding Purchasing's vendor records.
8. **Integrations**: PMS mapped about 277 fields to Procore, Kahua, Autodesk ACC and e-Builder. Useful for migrating a district off Kahua: import projects, budgets, commitments and RFIs through the Core bulk import.

### From WOS / CORE (Work Order Stack)
Already built: work orders, response deadlines, inspections, assets and PM, voice and AI intake, campus health.
Worth adding:
1. **Technician home screen** for phones: my work today, start and stop, offline queue.
2. **Dispatch map** of open work by campus.
3. **Supervisor analytics**: completion times, backlog by craft, technician workload.
4. **Vendor work orders**: send work to contractors and track their response.
5. **Model choice for AI**, including a local model (Ollama) for districts that keep everything on their own server.
6. A campus list as a ready-made location import (load it through Core › Import, not in code).

### From Credential-Compliance (Human Resource Stack)
Credentials by employee with statuses (active, expiring, critical, expired), department filters, and a phone photo of the document. A good first piece of the Human Resource Stack; reminders would use the Core task and event services.

### From RRO and Pyannote (board governance, separate product)
Kept active. Later, K12 Stack's board report and public dashboard could feed RRO's meeting materials.

## Security notes found during the review
- PMS has a Supabase key written into `src/App.jsx` as a fallback, and its database policies allow everyone (`using (true)`). The PMS Supabase project (`orerbfoltsncrficdpss`) should be paused or have its key rotated and its policies tightened. Archiving the repo doesn't change the database.
- PMS demo users use real-district-style email addresses. K12 Stack's demo uses synthetic names and the demo.k12stack.org domain only.
- Single-file apps of 450 to 580 KB were hard to test and change. K12 Stack keeps each stack's rules in the database (tested in SQL) and each screen in its own small module.
