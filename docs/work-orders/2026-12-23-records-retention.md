# Work order: records retention and legal hold screens

Opened 2026-12-23. File 0364. Held for the owner's merge.

Done when a records officer can do their job on screen: mark records, see what is due, ask for destruction, get it approved by someone else,
carry it out, and place or end a hold, on the website and the iPhone.

## What was wrong (each reproduced on the demo)
- The rules were in the database (0009, 0010, 0026) and not one screen used them.
- Nothing was ever "due": the list missed records whose time had passed, and carrying out an approved request failed with a database error.
- Anyone on staff could change the date another person had given a record, and anyone could carry out an approved destruction.
- Any department's head could sign as "department head" for another department's records.
- The certificate said every copy was gone while the stored file was still there.
- People told to keep records under a hold were never told.

## Built (0364)
- **Records** (Board and Governance). Mark records with a series from the state library's schedules; what is due; a request to destroy; who
  signed; the certificate. The superintendent names, and ends, the records officer and counsel.
- **Nothing is counted from a period that isn't VERIFIED.** A series that needs a person's judgment says so and gets no date.
- **Destruction needs other people.** The person who asks never approves. The records officer always signs, and counsel or the department head
  where the district's rule says so. The server checks it, and checks every record again when it is carried out.
- **A hold always stops it**, one placed after the approval too.
- **The certificate is honest.** It lists each other copy. It is not complete until the stored file is removed, a paper copy is confirmed gone
  by a person, and the backups have aged out.
- **Legal holds.** Counsel or the records officer places one by person, kind of record, words or series, with a reason and a review date. Only
  counsel ends one. The people keeping the records are told, and say they read it, from their to-do list.
- To-dos for signing a request, reading a hold and reviewing one.

## Defaults a district may change, for the owner to confirm
- With no records officer named, nothing can be destroyed.
- Records due are listed 200 at a time, and marked forty at a time.

## For counsel first
- Which series each kind of record belongs to. K12 Stack suggests none: a person types the number.
- Student records: none of the stack's tables for students is on the list. They wait for the student records schedule to be read series by
  series.
- Whether the district has adopted the schedules (Local Gov't Code §203.041). Until the superintendent records it, nothing is due.

## Not tested
- No browser ran here, and the iPhone code has not been compiled: there is no Swift compiler here.
- Removing a file from hosted storage. The rule that allows only that file, and only the people on the request, was tested in the database.

## Still to do
- A screen for the audio and video schedule's own periods.
- In a private demo copy, a hold placed by a public information request names records by the first copy's ids, as before this work.

## Wiki and website lines
- The records officer sees what is due to be destroyed, asks, and someone else approves. The certificate lists every copy.
- A legal hold stops destruction by anyone, tells the people who keep the records, and asks for a review.
- K12 Stack never guesses a retention period. It counts only from a rule a person checked at the source.
