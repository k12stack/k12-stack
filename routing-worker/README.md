# K12 Stack routing worker

A small program that runs **on a server the district controls**, beside a routing engine. It asks K12 Stack for
routing jobs, has the engine solve each one on real roads, and sends the answer back. It makes outbound HTTPS calls
only. Nothing in the cloud reaches into the district's server.

Without a worker, K12 Stack still plans: the built-in planner estimates miles in a straight line times a factor. A
worker replaces that estimate with a drive on real roads.

## It never sees a name
This is by construction, not by a setting:
- A job is **points and counts**: the campus's point, each stop's point and how many riders board there, each bus's
  seats and bell time. Stops and buses are numbered from one. K12 Stack keeps what each number means and does not
  send it (`stacks/transportation/tests/routing.test.sql` reads a job back and checks it holds no name and no record id).
- A student's home is never a point in a job. Riders are counted at their stop.
- The worker copies only numbers out of a job into what it sends the engine (`test_worker.py` checks this).

## An answer changes nothing by itself
K12 Stack checks every answer against the job it was for: every stop once, no bus over its seats, a drive time for
every leg. An answer that fails is marked failed with the reason. An answer that passes waits for a person, who
applies it to a **draft** scenario. The dry run, the publish check and a person's publish come after that, as for any
scenario. If the scenario changed after the request, the answer is refused as out of date.

## Set up
1. Run a routing engine the worker can reach: VROOM's HTTP service, backed by OSRM loaded with road data for the
   district's area. Choosing, sizing and updating that engine and its road data is the district's work; this
   repository does not ship or pin it.
2. In K12 Stack, Transportation › Stops and routes › Scenarios, open a draft scenario. On **Road routing**, choose
   **Add a routing worker**. You get a one-time code, good for one hour, and the address to use.
3. `docker build -t k12-routing-worker routing-worker/`
4. `docker run -v k12routing:/data -e K12_ROUTING_ENDPOINT=<address shown with the code> k12-routing-worker --enroll ABCD-EFGH-JKLM`
5. `docker run -d --restart unless-stopped -v k12routing:/data -e K12_ROUTING_ENDPOINT=<address> -e K12_VROOM_URL=<the engine's address> k12-routing-worker`

| Setting | What it is | Default |
|---|---|---|
| `K12_ROUTING_ENDPOINT` | The address K12 Stack shows beside the setup code | none |
| `K12_VROOM_URL` | Where the worker posts a problem for the engine to solve | `http://vroom:3000` |
| `K12_ENGINE_LABEL` | What K12 Stack shows as the engine behind an answer | `vroom with osrm` |
| `K12_ENGINE_TIMEOUT` | Seconds to wait for the engine | `300` |
| `K12_STATE` | Where the worker keeps its id and secret (owner-only file) | `/data/routing-worker.json` |

The worker's secret is shown to it once and kept only in that file. Removing the worker in K12 Stack ends its access
at once; a job it had taken goes back to waiting for another worker.

## What the worker sends the engine, and reads back
For a morning group, each bus ends at the campus and each stop is a pickup of its rider count. For an afternoon
group, each bus starts at the campus and each stop is a delivery. The minutes a bus spends at a stop come from the
district's setting. The worker reads back, per bus, the stops in order with the travel time so far, and the distance
so far when the engine gives one, and turns them into the drive of each leg.

## What has and has not been proven
- **Tested** (`python3 routing-worker/test_worker.py`): building the engine's problem from a job, both directions;
  that only numbers are copied; turning an engine answer into legs; engine errors, unplaced stops and unreadable
  answers; enrolment and the owner-only state file; one full pass against local stand-ins for K12 Stack and for the
  engine. The database side is tested in `stacks/transportation/tests/routing.test.sql`.
- **Not yet proven**: the worker has **never been run against a real VROOM and OSRM**. The stand-in engine in the
  tests answers in the shape this worker was written to read, and that shape (routes, steps, travel time and distance
  so far) was written from recollection of VROOM's API. It was not checked against VROOM's documentation, so the
  field names and the default address above may need correcting. Prove it on the district's own roads, and compare a
  few answers with a drive you know, before relying on it.
- **Not proven either**: the door the worker calls (`supabase/functions/routing-worker`) has not been deployed, and
  the container image has not been built.
- **Not built**: time and distance tables for the built-in planner, road distance from a home for eligibility (that
  would mean sending a home's point outside the database, which the design does not allow), time windows, a limit on
  ride time, bus turn-around between tiers, and traffic.
