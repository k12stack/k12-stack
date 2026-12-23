# Work order: speed at the size of a large district

Opened 2026-12-22, the fifth of the nine repairs (see `2026-12-22-end-access.md`). Held in the same pull request.

## What was wrong
Loaded with a made-up district of 60 campuses, 40,000 students, 52,000 adults, 5,000 staff and 9,000 classes, about 60 of
the reads that open a screen didn't answer in 3 seconds, and the hosted database stops one at 8. Four causes:

- **Who is asking was worked out again for every row.** Which district, who is signed in (with the second sign-in step) and
  what they may do cost 0.5 to 600 ms a time. A list that checks each student asked 40,000 times.
- **Two questions walked every employee:** who reports to this manager, and who may approve this.
- **The database compiled large queries before running them,** which took longer than running them.
- **No way in to the large tables** by campus, by student, by class or by adult.

And one that lost names without saying so: the hosted database answers a list with at most 1,000 rows, so a district with
5,000 staff saw 1,000 of them in Core › People and in every list of people to pick from.

## Built (0353)

| What | How |
|---|---|
| Who, where and may, once per request | `_fact_get`, `_fact_put`: remembered for one statement, for the same account, claims and district, and dropped when any table they rest on changes (`a_who_changed`) |
| People under a manager | `_hr8_reports()` walks down from the manager instead of up from each employee |
| Who may approve | `_who_may()` asks `check_authority()` only about people a rule or a delegation could reach |
| Lists by campus | The enrollment, attendance, grades, discipline, programs and schedule screens settle who is asking first |
| Indexes, and no compiling | At the end of 0353 |
| Long lists on the website | `app/all-rows.js` asks for the rest when a full page comes back. The iPhone app doesn't read tables, so it had no limit to meet |

No rule about who may see or do anything changes.

## How it was checked
- Every read that opens a screen, for sixteen kinds of people, and every read of one student, class, campus or person. On a
  test machine with four running at once, the slowest took about a second and most took under half of one.
- **Never an old answer.** The whole database suite was run with a version that worked every remembered fact out again each
  time it was used and compared. The only differences were while a demo copy was being deleted, where nothing is
  remembered now.
- `core/tests/fast_facts_demo.test.sql`: a role ended, undone and given back inside one request; two people in one request;
  an account turned off; every table the facts read is watched; the same reports and the same approvers as before.

## Not built
- HR › People sends the whole staff list, 3 MB for 5,000 people. It opens in about a second here. On a slow line it will
  take longer, and it should be loaded a page at a time.
- 40,000 students, not the 80,000 the build order names. The cost now grows with one campus or one manager's people, not with
  the district, but the larger size is still to be tried.
- The hosted database was not measured. These numbers are from a test machine.
