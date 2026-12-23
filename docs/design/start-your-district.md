# Start your district

Held work, December 23, 2026. Nothing here is live, and real sign-ups are closed on the server.

## What it does

1. The demo has a "Start your district" button. A visitor names what they want to do first and gets a practice district of their own. It holds made-up data, is deleted after 7 days and can never become a real district (0500).
2. The setup board lists, for each stack that is on, what it needs to start, what makes it better and what can wait. Each sheet can be loaded, given to someone or skipped. The data behind it is `stacks/start.js`; `scripts/setup-catalog.mjs` writes it into 0541, and `--check` fails when the two differ.
3. A file is matched to a sheet by its column names and the shape of its values (0542, `stacks/file-aliases.json`). A person confirms every match. In a practice district the file is read on the device and never sent.
4. A load can be taken back for `load_keep_days` (14). It is refused when something was built on the rows or changed since. Money, pay and official records are corrected, never taken back (0544).
5. Every stack runs alone (0510 to 0534). Where the next stack is off, the work waits on a list: send it as a file, load the answer by its number, or bring it in when the stack is turned on (0543).
6. Turning a stack off hides it and keeps every record.

## Rules it keeps

- A person can load only what their role could already load, and export only what they can already see.
- Columns for Social Security, bank, card and sign-in details are refused, and so is a row that holds a Social Security number.
- A list that names people asks for a reason, and every download is in the log.
- A practice district loads our made-up rows only.
- Sign-ups have three positions in `signup_doors`: closed, invited, open. Only the server's owner moves them.

## Waiting for the owner

- The six functions that work before a person belongs to a district (docs/organizations.md).
- Finance settings follow whoever heads the finance office, only in districts that signed themselves up.
- When sign-ups open, and who holds a real district's data.

## Where it lives

| Part | Website | iPhone | Database |
| --- | --- | --- | --- |
| Start, board, files | `app/setup.js`, `app/setup-files.js` | the setup screens | 0500, 0540 to 0542, 0544 |
| Lists out and answers back | `app/setup.js` | Lists to send | 0543 |
| API settings | `app/api-settings.js` | API | 0545, `docs/design/api.md` |
