# After the live check: five smaller faults

All 28 repairs of 0720 were checked on the live site on Dec 24. The check turned up five smaller faults. No migration, no new table or setting.

- **Sample times six hours early.** The demo was loaded on a server set to Greenwich time, so "8:00" in a seed file was stored as 2:00 or 3:00 in the morning in Texas. Rentals showed it first; class work, bus inspections, tickets, work orders, safety records and board packets had it too, and a date with no time was the evening before. `scripts/load-demo.sh` now loads in district time, and `demo_day_times.sql`, the last seed file, puts rows loaded before at the hour their own file gives them. It changes nothing on a district loaded since. Existing demo rows change only when Load demo district runs.
- **Buttons under a table were cut off.** A table in a card reached over what followed it. It now leaves room.
- **No loading sign on leaving a front page.** The old page stayed until the new one was ready, however long. It now gives way after half a second.
- **The sample invoice named an order that a visitor's copy doesn't have.** Each copy renumbers its orders. The sample is now read with the number this copy gave the order. The packing slip is the same.
- The website's theme button is in the WEB repository.

Checks: `core/tests/demo_day_times_demo.test.sql`; in `app/tests/journeys.mjs`, no button is covered on any screen, "Scan a document in a visitor's copy" and "Slow to leave a front page".

Left as they are: histories that only grow (an appraisal's, a records request's, the audit log).
