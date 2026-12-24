# Today is the district's day, and one change to merge

## What was wrong
The database kept its clock on UTC. From 6 PM to midnight in Texas (7 PM in summer), "today" was already tomorrow in about 360 functions and 25
column defaults. A payment released at 7 PM carried tomorrow's date; on December 31 it fell in the next tax year. Screens that filled in
today's date did the same. Eight tests failed every evening because they asked for the database's day where the function under test asks for the district's.

## What changed
- 0611 sets the database's clock to Central. Times on file are the same moments. Only the day they are read as changes. Loading undo keeps UTC.
- `app/today.js` gives the person's own day, and a test stops a screen from asking for London's.
- The iPhone app already used the phone's own day.
- Rows dated a day late before this are left as they are.
- A district on Mountain time: functions that ask for the district's time zone use it. The rest read Central, an hour ahead of it.

## The one change
Joins #322 (hiring, contracts, pay plans, service records, everyday grading) with #323 (business office at size, files, locked numbers).
Nothing in either was left out. 22 database files add 34 tables, 15 settings and 5 phone screens, and remove no table, column or row.

## The demo
Three new files are enough: `demo_everyday_grading.sql demo_hr_group.sql demo_office_files.sql`. The Load demo district job can now load only the files it is
given. On a copy they added 776 rows, changed 21, and built the waiting pay run again, which replaces its 84 lines and notes. Loading all of the
files again would also rebuild two bank statements and add 11 repeated review rows, so don't.

## After the merge, in order
1. Apply the migrations, then read `current_setting('TimeZone')` on a new connection. Open connections renew within half an hour.
2. Load the three demo files.
3. Signed iPhone build.
4. Wiki and website lines.
