# Work order: a copy of a Google or Microsoft file for each student

Opened 2026-12-24. Built whole and switched off in every district and in the demo. Held on its own branch for the owner's merge.

Done when a teacher can choose one Doc, Sheet, Slides, Word, Excel or PowerPoint file, each student has a copy of their own, the copy closes when
the work is turned in and opens again when it comes back, on the website and the iPhone, with nothing sent until a district turns three keys.

## What was missing
- A teacher could only hand out one link to one shared file. Students made copies by hand, or wrote over each other.
- Nothing closed a student's file when the work was turned in.

## Built (0688, and the server function `class-copies`)
- **One copy each.** In the teacher's own drive, in one folder, shared with that student alone. A group shares one. A student added later gets theirs by
  itself. The list is worked a few at a time, so a class can stop and go on. One failure never stops the rest, and pressing twice never makes two.
- **The copy follows the work.** Turned in, it closes to changes. Taken back or sent back, it opens. Graded, closed or too late, it stays to read. If
  Google or Microsoft can't be reached, turning in still works, the change is tried again every five minutes, and the teacher reads that the student can
  still change the file. If a student could change it after turning in, the teacher is told until when.
- **Signing in.** Each teacher signs in once, at Google or Microsoft itself, through the district's own registration. Google shows its own file picker in
  the same step. For Microsoft, K12 Stack lists the teacher's own files by name and keeps none of the list. The same way serves the website and the iPhone.
- **What leaves.** The id of the file, a name for each copy (the file's own name and a number), and each student's school email address with the one call
  that shares their copy. The screen says so. A file named after a person is called "Class work". A student's name goes only when policy lists `student_names`.
- **What stays here.** Where each copy is and who can open it. The file itself is never read or copied into K12 Stack.
- **Ending a sign-in.** Disconnect ends it for the teacher, the System Architect can end anyone's in Core, and it ends by itself when a person leaves (0350).
  It is ended at Google too. Microsoft gives no address to end one app's sign-in, so K12 Stack forgets it.
- **Who sees what.** The class's teachers open every copy from the grading desk. The student opens their own. A family and a campus leader read where the
  file is and get no link, because the file is shared with the student alone.
- The demo says "Not connected in this demo".
- Website: `app/class-copies.js`. iPhone: `ClassCopies.swift`, `ClassCopiesViews.swift`.

## Three keys
| Key | Who turns it | Where |
|---|---|---|
| The connection is on, with its public ids | System Architect | Core, Connections |
| Policy lists the service with `curriculum` and `student_email` (`student_names` only if wanted) | The district's legal settings: proposed, then approved by a second person | `ai.connectors` |
| The person teaches the class | The class's staff list | Checked every time |

Sending a student's email address to an outside company also needs the owner's written exception to the personal information rule.

## To switch it on
The owner, once for each server:
1. Give the written exception for students' school email addresses, or say no and leave it off.
2. Deploy the function `class-copies` (`verify_jwt` is false in `supabase/config.toml`; why is in `docs/security.md`).
3. Set its secrets: `TOKEN_ENCRYPTION_KEY` (the one Canva uses), `KICK_SECRET` (the one the other scheduled runs use), `APP_URL`, `ALLOWED_ORIGIN`, and
   `CLASS_COPIES_REDIRECT_URI`, which is this function's own address ending in `/class-copies/callback`.
4. Set each district's client secret when it sends it: `GOOGLE_FILES_CLIENT_SECRET` or `MICROSOFT_FILES_CLIENT_SECRET`. On a server that holds several districts
   add `_` and the first eight characters of the district's id in capital letters.

A district that uses Google:
1. In its own Google Cloud project, inside its own Workspace organization, set the user type to Internal. Only its own people can then sign in.
2. Turn on the Google Drive API and the Google Picker API.
3. Make an OAuth client of the type Web application. Its only redirect address is the one in `CLASS_COPIES_REDIRECT_URI`, exactly.
4. Ask for one permission, `drive.file`. It reaches only files the teacher picks and files K12 Stack makes.
5. In the Workspace admin console, allow the client for teachers. Students never sign in to it. Check that teachers may share files with students.
6. Give the client id to the System Architect, and the client secret to whoever keeps the server's secrets, never by email.
7. Turn the keys above, then try it with one made-up student account first.

A district that uses Microsoft:
1. In its own Entra tenant, register an app for this tenant only.
2. Add a Web redirect address, the one in `CLASS_COPIES_REDIRECT_URI`, exactly.
3. Add the delegated Microsoft Graph permissions `Files.ReadWrite` and `offline_access`. Have an administrator consent for the tenant if it asks.
4. Make a client secret and note the day it runs out. Copies stop that day until a new one is set.
5. Give the client id and the tenant id to the System Architect, and the secret to whoever keeps the server's secrets.
6. Turn the keys above, then try it with one made-up student account first.

## What it costs, as the companies' own pages say
| | Cost | Page, read Dec 23 and 24, 2026 |
|---|---|---|
| Google Drive API | "Usage on this tier never produces charges on a Google Cloud bill" (Standard Tier). A Scaled Tier is to be billed from April 1, 2027 | developers.google.com/drive/api/guides/limits |
| Google, an Internal app | Publishing status doesn't apply to it. No fee is named | support.google.com/cloud/answer/15549945 |
| Google, an app for more than one organization | Brand verification, 2 to 3 business days as Google estimates. Not needed when each district uses its own | support.google.com/cloud/answer/13463817 |
| Microsoft, registering an app | The page names no fee. It asks for an Azure account with a subscription, which can be opened free | learn.microsoft.com/en-us/entra/identity-platform/quickstart-register-app |
| Room | The copies count against the teacher's own drive | Not read |

How it works at each was read at developers.google.com/workspace/drive/picker/guides/desktop-mobile-picker, developers.google.com/workspace/drive/api/guides/manage-sharing,
learn.microsoft.com/en-us/graph/api/driveitem-copy and learn.microsoft.com/en-us/graph/api/driveitem-invite.

## Defaults a district or the owner may change
| Question | Default |
|---|---|
| Google and Microsoft | Off everywhere |
| A file's name | The file's own name and a number, with no student name |
| Whose drive | The teacher's who chose the file |
| Which account | Google: one on the teacher's own school email domain. Microsoft: one in the district's own tenant |
| A student with no school email address | The copy is made, not shared, and the teacher is told |
| After it is turned in | The student can read it and not change it |
| A co-teacher | Sees the list and can go on with it. A file opens for them once the owner shares the folder |
| Trying again | By itself, a few minutes apart and then longer. After eight tries at making a copy, the teacher presses Try again |
| Stopping | The students' access is taken away and the files stay. Not once a student has turned one in |

## If the class ends, or the teacher leaves
The copies stay in the district's own Google or Microsoft, in the teacher's drive, under the district's own rules there. Students keep what they had: to read, once
the work is closed. When a teacher leaves, K12 Stack can no longer open or close their copies, so close the work first. If the district deletes the teacher's
account, what happens to the files is decided in Google or Microsoft. Move them there first.

## For counsel
All of these are UNVERIFIED — LEGAL REVIEW REQUIRED.
- Whether a student's school email address, given to Google or Microsoft under the district's own contract, needs anything more.
- How long the copies are kept, and whose rule decides: they are student work held outside K12 Stack.
- Who answers a parent's or a records request for them, and how a hold on records reaches a file in a teacher's drive. A hold in K12 Stack keeps the row that says where
  the file is. It does not keep the file.
- Whether a copy a student could still change for some minutes after turning it in may be graded as turned in.

## Checked, and not
- Every right and state in SQL (`classroom_copies.test.sql`), and the server function against stand-ins for Google and Microsoft. No real account was used and nothing was
  registered, so none of it has met the real services.
- To try first with a real district account: that Google's picker comes back to a Web application client (its page describes the flow for phone and desktop apps and
  names no limit on the redirect address), that a second sign-in still reaches the copies made before it, and that a district's own sharing rules let teachers share with students.
- Whether `Files.ReadWrite` needs an administrator's consent could not be read on Microsoft's page. A tenant can always ask for it.
- The iPhone screens were written with no compiler at hand. GitHub builds them.

## Left out on purpose
Files in a shared drive or a SharePoint library as the source at Microsoft, choosing several files at once, a copy for a parent, comments carried between the two, making
copies for a quiz, handing the files over when a teacher leaves, and reading what a student wrote.
