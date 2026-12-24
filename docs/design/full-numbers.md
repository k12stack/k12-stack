# Full Social Security, tax ID and bank numbers

Owner, 2026-12-23: "Yes store full Social Security, tax ID and bank numbers for staff and vendors". Staff and vendors only, never a student or
a family. Off for every real district until counsel and an outside security review are done. Migrations 0606 to 0610.

## The switch
`_numbers_mode()` answers `made-up` for the demo and practice districts, `real` when both locks are open, and `off` otherwise.
- `_real_numbers_open()` answers false. Only a migration changes it, so only a merge does.
- The district's own setting `full_numbers`, which means nothing while the first lock is shut.

In `made-up` mode a number that could be real is refused: a Social Security number has to start with 666 or 000, an EIN with 00, a routing number with 99.

## How one is kept
- `locked_numbers` holds the sealed number, a tag for matching, the last four digits, and who entered and verified it. No browser role may read the
  table. Screens get the last four, the bank's name and the state of it.
- Sealed with AES-256. The key is a vault secret, `k12_numbers_key`, on the server, mixed with the district's id so one district's key opens nothing of
  another's. The demo and its practice copies share one made-up key.
- `_open_numbers` and `_open_rows` (0613) are the only readers of a whole number. They are closed to signed-in users and called only by the functions that make a file.
- No one looks a number up. A person types it again and is told yes or no. Five misses in an hour close that for them.
- The person who entered it can't verify it. A new number takes over when it is verified, or on its start date if that is later, and the old one is
  wiped then. A legal hold keeps it, sealed.
- A number is used only while it matches the vendor file, the W-9 or the newest deposit election, and no payment hold is on (0613). A change typed on an
  older four-digit form stops the sealed number until the full one is entered and verified.
- Whose number it also is, is told only to the person about to verify it. The same person can enter one five times a day. Notes and reasons refuse a
  whole number, however it is spaced. An account under seven digits shows only its last two.
- Entering, verifying, checking and making a file each ask for a fresh authenticator code.

## Files
Made in the database from released pay or payments, handed to the browser once, and not kept. `number_files` keeps the totals, a hash, who made it and
who was left out. `number_file_items` keeps which payments, paychecks and vendors each file held (0613), so a second file has only what is not in one
yet, the whole file again is a separate choice with a reason, and a payment that is in one is not voided until someone says the money came back.
The people who make staff files are Payroll's Manager, its Director and the CFO. Accounts Payable's Manager and the CFO make vendor files. No one else does, and handing someone an approval for a while does not reach a file unless they work in that office. No file is sent anywhere by K12 Stack, and no number goes to an AI or any other outside service.

Read from the official source: the Nacha guide to a balanced ACH file, SSA's EFW2 for tax year 2026, IRS instructions for Form 941 (Rev. March 2026) and
Forms 1099-MISC and 1099-NEC (Rev. December 2026), and TRS's formatting guide, payroll manual and published examples. Two were read from a copy, and
the screens say to check them: the state total record of the W-2 file, and the column order of the IRS's 1099 upload sheet.

## For counsel
1. How long each kind of number is kept, when it is erased, and what a legal hold does to it.
2. The notice or consent staff and vendors get, and whether typing an account on My HR is enough of an authorization for direct deposit.
3. Who may enter, verify and make a file, and whether an employee may do it from a personal phone.
4. The district's agreement with its bank for the ACH file, and who answers for a rejected or wrong deposit.
5. Filing duties to TRS, the IRS and Social Security: who signs, by when, and what the district does when a file is refused.
6. Which object codes count toward a 1099, and which grant funds owe TRS the state's share.
7. What the district owes people if a number is exposed, and by when.

## For the outside security review
1. The key: who can read the vault secret, how it is changed (`_numbers_rekey`), and what a backup holds. The full copy carries the sealed rows, and the restore steps save the vault's root key apart from it: confirm the two are never kept together.
2. `_open_numbers`: that nothing else can reach a whole number, whichever role is signed in, the System Architect and the superintendent included.
3. Logs: a number reaches the database as a parameter, which Postgres leaves out of its error log unless someone turns that on. Confirm on the hosted project that
   no statement log, error report or function log holds a typed number.
4. The check-by-typing limit, the match tag, and whether the last four with a name is more than a screen needs.
5. The file after download: it sits on the person's computer in the open, as the bank and agencies require.
6. The second sign-in step on every one of these calls, and how long a code stays fresh.
7. The switch itself: that a real district can't turn it on by any setting, import, API key or practice copy.
