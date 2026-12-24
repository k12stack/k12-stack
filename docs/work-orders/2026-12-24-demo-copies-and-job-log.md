# A rest for the demo server, and three days of the timed jobs' log (0721)

**Held.** Goes in with the next merge, on the owner's own typed yes.

**What was wrong**
- After the noon release on Dec 24, screens in the demo took up to 30 seconds. The job that makes copies ahead of time and the one that deletes old ones ran side by side, both ran into two minutes, undid everything and began again a minute later. 0562 has the copy job wait half an hour after a failure, but it did not count running out of time as one.
- The database was 412 MB of the plan's 500. 83 MB of that was `cron.job_run_details`: a row for each run of each timed job since Nov 24, about 7,700 a day, which nothing ever deleted.

**What changed**
- `ops.keep_demo_ready`: a copy that runs out of time also rests half an hour. With two or more ready, old copies go first. It never starts beside a delete.
- `demo-clear-old` may take ten minutes. Each delete is all processor work: 7 seconds on a quiet server, 45 to 115 on the live one that afternoon. At two minutes a slow try was undone and began again, and that kept the server busy.
- `ops.trim_job_log`: every night, rows older than three days go. The first time, the days to keep are set aside and the table is emptied, which gives the space back at once.

**What stays**
- A visitor who finds no copy ready still gets one made at once.
- No district's data is touched. No screen, iPhone, wiki or website change. No sample file.

**Checks**: core/tests/demo_ready_demo.test.sql, core/tests/job_log.test.sql. One shared demo is to replace the visitors' copies (Thomas, Dec 24); the copy half of this file only has to hold until then, and the log half stays.
