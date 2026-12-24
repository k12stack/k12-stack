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

## Load the district's roads and addresses
`k12_map_loader.py` is a second small program that uses the same setup. It needs no routing engine. It reads public
files on a computer in the district and sends roads and address points into the district's own database, where homes are
measured and placed (`stacks/transportation/README.md`). It reads and sends nothing about a student.
1. In K12 Stack, Transportation › Map › **Roads and addresses**, choose **Get a setup code for the map loader**.
2. `K12_ROUTING_ENDPOINT=<address> python3 k12_routing_worker.py --enroll ABCD-EFGH-JKLM`
3. Roads: get the Texas file from an OpenStreetMap download service, then
   `python3 k12_map_loader.py roads texas-latest.osm.pbf --area 29.30,-96.10,29.80,-95.40`. The area is south, west,
   north, east; make it a few miles wider than the district.
4. Addresses: get the county's, the 9-1-1 district's or the State's address points, then
   `python3 k12_map_loader.py addresses points.shp --source "County 9-1-1 address points" --made-on 2026-10-01`.
5. Add `--dry-run` to either to see what is in the file and send nothing. On the Map, a person puts each in use.

Needs Python 3.9 or later and nothing else. OpenStreetMap asks for its credit, which the screens show.

## Prove it
`prove.py` compares the database's road search and this worker with a real OSRM and VROOM over the same road file. Use a
throwaway copy of the database and never a real home: it picks random places on the roads. Start one OSRM server whose car
profile weighs distance and leaves out private roads, and one that weighs time, then
`python3 prove.py FILE.osm.pbf --area S,W,N,E --db k12_proof --shortest http://127.0.0.1:5001 --quickest http://127.0.0.1:5002`.

## What has and has not been proven
- **Tested** (`python3 routing-worker/test_worker.py`): building the engine's problem from a job, both directions;
  that only numbers are copied; turning an engine answer into legs; engine errors, unplaced stops and unreadable
  answers; enrolment and the owner-only state file; one full pass against local stand-ins for K12 Stack and for the
  engine. The database side is tested in `stacks/transportation/tests/routing.test.sql`.
- **Run against a real OSRM 26.10 and VROOM on made-up roads** (`prove.py`, 2026-12-24). The worker needed no change: 60
  stops, both directions, every stop once. Of 600 pairs of places, the database's shortest way and OSRM's were never more
  than 0.01 mile apart, and never on different sides of two miles.
- **Not yet proven: Texas roads.** Neither the loader nor the road search has read a real road file. The computer that
  built this may not download one. Run `prove.py` on the district's own area, and compare a few answers with a drive you
  know, before relying on it.
- **Not proven either**: the door the worker calls (`supabase/functions/routing-worker`) has not been deployed, and
  the container image has not been built.
- **Not built**: time and distance tables for the built-in planner, time windows, a limit on
  ride time, bus turn-around between tiers, and traffic.
