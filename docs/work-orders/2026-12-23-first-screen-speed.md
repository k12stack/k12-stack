# The first screen, faster (Dec 23, 2026)

The owner's words: "It took like 20 seconds for the demo to load into this screen. That's way too long." and "I don't want to compromise integrity of the program but would like it as efficient and fast as feasible."

## What held it up, on the live demo

| Step | Before | Why |
|---|---|---|
| A new visitor's first role | 30 to 38 s; two at once failed | A private copy of 823 tables was made while they waited |
| "Start over" | 23 to 31 s | The old copy was deleted while they waited |
| The to-do list | 2 to 3.5 s after a quiet spell, 0.3 s right after | What it reads had left the small database's memory |
| Everything else on the first screen | about 3 s | The page asked who the person is, then the people, then the list, each after the last, and did it again when it moved to `/me` |

## What changed

- 0554 and 0562 (live Dec 23): five copies are ready before anyone asks. Measured after that on the live demo: a first visit took 2.1 and 4.4 s from the click to the list.
- 0563: copies are made and deleted while nobody is using the demo. Somebody who arrived while one was being made waited 11 s for the list of people.
- 0563: "Start over" closes the copy at once and a job deletes it minutes later; a job keeps the first screen's data in memory on a demo server; the to-do list looks its remembered facts up faster.
- The website: a returning demo visitor goes straight to `/me`. The page shows the last list it had for that made-up person at once, says it is checking, and replaces it. It asks for the person, the list and the people together. Nothing is kept for a real account.
- The iPhone app: the same person's kept list shows at once, and their new list is asked for beside who they are.

## What did not change

Every to-do list, Stacks list, question list and notification was compared before and after for all 97 demo logins, word for word, and the audit log too: identical. Who may read what is decided by the same functions.

One thing is different on purpose: after "Start over" the old copy exists for a few more minutes. Nobody can open it in that time.

## Still slow, and why

The demo runs on the free database plan: 0.5 GB of memory and a shared processor. The same work takes several times as long there as on a laptop. Making or deleting a copy still costs it 20 to 45 seconds, and the jobs now wait for a quiet moment. Somebody who arrives in the middle of one still waits longer.
