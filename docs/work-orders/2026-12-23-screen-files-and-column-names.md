# Work order: one way out for a screen's list, and only our words about a visitor's file

Opened 2026-12-23 from a check of the wiki against the live program. Migration 0564. Held for the owner's yes.

## What was wrong
- The start-up wizard (0543) put "Save the lists on this screen as a file" under every list, lists of students and staff included. It asked no
  reason, and it wrote the file even when the record of it failed. The Download button from 0368 already did this with the server's yes.
- A file read in the wizard was described to the server by its column names, in the file's own words, and by the pattern of its values. A
  pattern holds no letter and no digit of the value. A column's name can be anything, and in a file with no line of names it is a person's row.
  The screens said the file stayed on the device.

## Built

| Part | Now |
|---|---|
| A screen's list | Leaves by the Download button only, on screens someone cleared. The server decides, writes the record, and then the file is made. `note_screen_export` is dropped; its past lines stay |
| Any other screen, one added later included | No file. Someone with lists of that stack to take out is pointed to Lists to send, which asks why when a list names people. On the phone it is in the screen's menu |
| Every screen classified | `OFFERED` in `app/download.js`, or `stacks/private-screens.js`. A test fails when a screen in the manifest is in neither, or in both |
| Column names | The device asks which names K12 Stack knows (`known_headers`) and sends those. A longer name that holds one of ours is sent as ours with the column's number ("last name 3"). Any other is "column 7". Names that say identity, bank, card or sign-in numbers stay on the device |
| What the screens say | What is sent, in words, and under "See exactly what was sent to suggest this", line by line. The same on the website and the phone |

## Worth knowing
- A phone with an older build still sends a file's own column names until it is updated. The server keeps none of them in a practice district.
- A match saved before this under a file's own column names is not found again; the person confirms the match once more.
- The wiki's lines on practice districts and on downloads, and any such line on k12stack.org, need the wording above.

## Found, not changed here: dates that run ahead in a visitor's copy
A copy moves every date forward by the whole weeks since the demo district was seeded (December 2, 2026 on the live demo, so 21 days on
December 23). A sample loaded on a later day is dated from that day and is moved forward all the same. Measured on a copy set up that way:
14,665 dated rows stood in the future, and a teacher's access "ended" on January 7, 2027. After emptying the demo district, putting back
what the migrations give it and loading every seed again, none did, with the same people, students, work orders and departures.
