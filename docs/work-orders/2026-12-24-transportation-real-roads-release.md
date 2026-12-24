# Release steps for real roads, addresses and turn by turn (0760 to 0763)

**Held.** Every step marked with a yes waits for the owner's own typed yes. A yes to one is not a yes to the next.

## Before
- **The iPhone app builds.** It has not been compiled yet: GitHub had no Mac. Run "K12 Stack app, compile and test (no signing)" on
  `transport/real-roads` in Codemagic. It changes nothing.
- **The road check on Texas roads** (`routing-worker/prove.py`). It has run on made-up roads only. The demo does not depend on it. A district does.
- **The one shared demo first, or in the same merge** (pull request 333, 0730 and 0731). The two merge with no conflict in the files. Together they
  need one long test and one loading of the demo, and the made-up roads are kept in two copies instead of one for each visitor.

## The steps, in order

| # | Step | What it changes | What it deletes | Yes |
|---|---|---|---|---|
| 1 | Merge pull request 334 into `main` | The code on `main`. The long test runs. The website does not change yet: a release with database files waits for step 2 | Nothing | Yes |
| 2 | Actions › Apply migrations, first with apply off to read the list, then on. It should list 0760 to 0763 and nothing unexpected | The live database. **0760** five indexes and faster reads. **0761** the road tables, one setting, and "Measured on the road map" as a way to measure. **0762** the address tables, "Address lookup" as a source of a home point, and a new import sheet. **0763** the turn-by-turn table, one setting, and route descriptions on the records schedule. Under 0.5 MB. Wording of one setting changes | No records. It drops two old indexes that the new ones replace, and replaces two checks on allowed values with longer lists | Yes |
| 3 | The website goes out by itself when step 2 ends and the tests on `main` have passed | The live website and demo show the new screens. Until step 4 they say no road map is in use | Nothing | With step 2 |
| 4 | Actions › Load demo district. **If the shared demo is live:** it loads every sample file from empty. **If it is not:** name only `demo_transportation_roads.sql` | The demo's made-up roads, addresses, Lakeview's distances and Route 1's description. 1.6 MB for each copy of the demo | **From empty:** all of the original demo district's sample rows are deleted and loaded again, and today's shared demo starts over, so visitors' changes from that day go. **The one file:** no rows. It blanks the home point of up to six made-up riders, so Place homes has work to show | Yes |
| 5 | Look at it as the Routing Specialist and the Director of Transportation, on the website | Nothing | Nothing | |
| 6 | Signed iPhone build to TestFlight in Codemagic | The app people install. An older app keeps working and lacks the new screens | Nothing | Yes |
| 7 | App Store release of that build | The app everyone has | Nothing | Yes |
| 8 | Publish the wiki text in `2026-12-24-transportation-real-roads-wiki.md`, and the website line if it fits | One new wiki page and lines on four others | Nothing | Yes |

## Can wait
- **Deploying the `routing-worker` function.** Only a computer that loads real roads calls it, and the demo's roads come from step 4. Deploy it with
  its own yes when the first district loads a map. Until then "Get a setup code for the map loader" gives a code that has nothing to answer it.
- **A server for route planning.** Only a district that wants routes proposed on real roads needs one, and it runs it.

## If something goes wrong
- **Step 2 stops partway:** the website stays as it was, because it moves only when no database file is left to apply. Fix it and run the step again.
- **The screens misbehave after step 3:** in Vercel, promote the deployment before this one. The database can stay: the old screens work with it.
- **The demo's roads are wrong:** a person removes the road map and the address book on the Map screen. Home points and records stay.
- Distances a district has recorded and confirmed stay on record, even if the screens go back.

## What has to match on the day

| | Needs |
|---|---|
| Website and demo | Steps 1 to 4 |
| iPhone app | Steps 6 and 7. From step 3 until people update, the website has screens their app does not |
| Wiki | Step 8. The text is written and held |
| k12stack.org | Its transportation words were not checked |
