#!/usr/bin/env python3
"""Compares K12 Stack's own road distances and its routing worker with OSRM and VROOM, on real or made-up roads.

It uses public roads and random places on them: no home, no address and no student. It needs a throwaway copy of the
database with every migration and one district in it, two OSRM servers over the same road file (one whose profile
weighs distance, one that weighs time), and the vroom command (the pyvroom package brings one). How to start those is in README.md, under "Prove it".

  python3 prove.py FILE.osm.pbf --area S,W,N,E --db k12_proof --shortest http://127.0.0.1:5001 --quickest http://127.0.0.1:5002
"""
import argparse, http.server, json, os, random, statistics, subprocess, sys, tempfile, threading, time, urllib.request
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import k12_map_loader as loader, k12_routing_worker as worker

ap = argparse.ArgumentParser(); ap.add_argument("file"); ap.add_argument("--area", required=True); ap.add_argument("--db", required=True)
ap.add_argument("--shortest", required=True); ap.add_argument("--quickest", required=True); ap.add_argument("--schools", type=int, default=6); ap.add_argument("--homes", type=int, default=150); ap.add_argument("--seed", type=int, default=7)
a = ap.parse_args(); random.seed(a.seed)


def sql(q):
    return subprocess.run(["psql", "-X", "-q", "-At", "-v", "ON_ERROR_STOP=1", "-d", a.db], input="select set_config('k12.org', (select id::text from organizations order by created_at limit 1), false) \\g /dev/null\n" + q, capture_output=True, text=True, check=True).stdout.strip()


def osrm(base, points, extra="overview=false"):
    with urllib.request.urlopen(f"{base}/route/v1/driving/" + ";".join(f"{x:.6f},{y:.6f}" for y, x in points) + "?" + extra, timeout=60) as r: return json.loads(r.read())


t = time.time()
rows = loader.main(["roads", a.file, "--area", a.area, "--dry-run"]); print(f"read and cut in {time.time() - t:.0f} s")
t = time.time(); m = sql("insert into tr_road_maps (source) values ('Proof') returning id;")
for part in loader.pieces(rows):
    with tempfile.NamedTemporaryFile("w", suffix=".json") as f:
        f.write(json.dumps(part)); f.flush()
        sql(f"\\set r `cat {f.name}`\nselect _tr_road_rows('{m}', :'r');")
print("built:", sql(f"select coalesce(_tr_road_finish('{m}', {len(rows)}), 'ready'); analyze tr_road_segments;"), f"in {time.time() - t:.0f} s,", sql("select pg_size_pretty(pg_total_relation_size('tr_road_segments') + pg_total_relation_size('tr_road_graph'))"))

# 1. the shortest way, as the two-mile measure takes it
s, w, n, e = [x / 1e6 for x in loader.area(a.area)]
open_ = [r for r in rows if r[6]]
def near(y, x, d): return [r for r in open_ if abs(r[8][0] / 1e6 - y) < d and abs(r[8][1] / 1e6 - x) < d * 1.15]
def spot(r):
    k = random.randrange(0, len(r[8]) // 2 - 1); f = random.random()
    return (r[8][2 * k] + f * (r[8][2 * k + 2] - r[8][2 * k])) / 1e6 + random.uniform(-2e-4, 2e-4), (r[8][2 * k + 1] + f * (r[8][2 * k + 3] - r[8][2 * k + 1])) / 1e6 + random.uniform(-2e-4, 2e-4)
gap, line, none, took, diffs = [], 0, 0, [], []
inner = [r for r in open_ if s + .06 < r[8][0] / 1e6 < n - .06 and w + .07 < r[8][1] / 1e6 < e - .07 and r[7] <= 45] or open_
for _ in range(a.schools):
    school = spot(random.choice(inner)); homes = [spot(random.choice(near(*school, .05) or open_)) for _ in range(a.homes)]
    t = time.time()
    got = json.loads(sql(f"""with c as (select * from _tr_road_near('{m}', {school[0]}, {school[1]})), d as materialized (select _tr_road_reach('{m}', c.seg, c.along, 60) d from c),
      h as (select o, g.*, x.a, x.b, x.miles, x.one_way from jsonb_array_elements('{json.dumps(homes)}') with ordinality p(v, o) cross join lateral _tr_road_near('{m}', (p.v ->> 0)::numeric, (p.v ->> 1)::numeric) g join tr_road_segments x on x.map = '{m}' and x.n = g.seg)
      select jsonb_agg(case when h.seg = c.seg and (h.along >= c.along or not h.one_way) then abs(h.along - c.along) else least(d.d[h.a] + h.along, case when not h.one_way then d.d[h.b] + h.miles - h.along end) end order by o) from h, c, d;"""))
    took.append(time.time() - t)
    for h, ours in zip(homes, got):
        r = osrm(a.shortest, [school, h])
        theirs = r["routes"][0]["distance"] / 1609.344 if r.get("code") == "Ok" else None
        if ours is None or theirs is None: none += (ours is None) != (theirs is None); continue
        gap.append(abs(ours - theirs)); diffs.append((abs(ours - theirs), ours, theirs, school, h)); line += (ours >= 2) != (theirs >= 2) and abs(ours - 2) > 0.1
gap.sort()
print(f"\nshortest way, {len(gap)} pairs of random places within a few miles: half agree within {statistics.median(gap):.3f} miles, nine in ten within {gap[int(.9 * len(gap))]:.3f}, within 0.05: {100 * sum(g <= .05 for g in gap) / len(gap):.1f}%, on the other side of two miles once close calls are set apart: {line}, found by only one: {none}")
print(f"a school and {a.homes} homes took {statistics.mean(took):.2f} s")
for d in sorted(diffs, reverse=True)[:4]: print(f"  furthest apart: ours {d[1]:.2f}, OSRM {d[2]:.2f}, from {d[3][0]:.5f},{d[3][1]:.5f} to {d[4][0]:.5f},{d[4][1]:.5f}")

# 2. the drive between stops, as the turn-by-turn takes it
places = [spot(random.choice(near(*spot(random.choice(inner)), .04) or open_)) for _ in range(40)]
t = time.time()
ways = json.loads(sql(f"""select jsonb_agg(case when w.pieces is not null then (select sum(abs((x ->> 3)::float8 - (x ->> 2)::float8) * g.miles) from jsonb_array_elements(w.pieces) x join tr_road_segments g on g.map = '{m}' and g.n = (x ->> 0)::int) end order by leg)
  from _tr_road_ways('{m}', '{json.dumps([{"kind": "stop", "lat": y, "lng": x} for y, x in places])}') w;"""))
took = time.time() - t
r = osrm(a.quickest, places, "overview=false&continue_straight=true"); legs = [l["distance"] / 1609.344 for l in r["routes"][0]["legs"]] if r.get("code") == "Ok" else []
both = [(x, y) for x, y in zip(ways, legs) if x is not None]
print(f"\nquickest way through {len(places)} places: {sum(x for x, _ in both):.1f} miles here, {sum(y for _, y in both):.1f} by OSRM's own speeds, {len(both)} of {len(places) - 1} legs found, {took:.1f} s")

# 3. the routing worker, against the real VROOM
class Real(http.server.BaseHTTPRequestHandler):
    def do_POST(self):
        with tempfile.NamedTemporaryFile("wb", suffix=".json", delete=False) as f: f.write(self.rfile.read(int(self.headers["Content-Length"])))
        host, port = a.quickest.split("//")[1].split(":")
        got = subprocess.run(["vroom", "-g", "-a", f"car:{host}", "-p", f"car:{port}", "-i", f.name], capture_output=True, text=True)       # as vroom-express runs it
        try: out = json.loads(got.stdout)
        except ValueError: out = {"code": 1, "error": (got.stderr or got.stdout)[-300:]}
        code = 200 if out.get("code") == 0 else 500
        data = json.dumps(out).encode(); Real.last = out
        self.send_response(code); self.send_header("Content-Type", "application/json"); self.send_header("Content-Length", str(len(data))); self.end_headers(); self.wfile.write(data)
    def log_message(self, *x): pass
srv = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Real); threading.Thread(target=srv.serve_forever, daemon=True).start(); worker.VROOM_URL = f"http://127.0.0.1:{srv.server_address[1]}"
school = spot(random.choice(inner)); stops = [spot(random.choice(near(*school, .05) or open_)) for _ in range(60)]
for way in ("To school", "From school"):
    job = {"campus": {"lat": school[0], "lng": school[1]}, "direction": way, "margin_minutes": 10, "stop_minutes": 1, "stops": [{"n": i + 1, "lat": y, "lng": x, "riders": random.randint(1, 9)} for i, (y, x) in enumerate(stops)], "vehicles": [{"n": i + 1, "seats": 71, "bell": "07:30"} for i in range(8)]}
    t = time.time(); got = worker.solve(job)
    if "error" in got: print("worker:", way, got["error"], json.dumps(Real.last)[:400]); continue
    print(f"worker with the real engine, {way.lower()}: {len(stops)} stops on {len(got['routes'])} of 8 buses, {sum(sum(r['leg_minutes']) for r in got['routes']):.0f} minutes and {sum(sum(r.get('leg_miles', [])) for r in got['routes']):.1f} miles, every stop once: {sorted(x for r in got['routes'] for x in r['stops']) == list(range(1, 61))}, {time.time() - t:.1f} s")
sql(f"delete from tr_road_maps where id = '{m}';")
