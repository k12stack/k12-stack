#!/usr/bin/env python3
"""K12 Stack routing worker.

Runs on a server the district controls, beside a routing engine (VROOM with OSRM). It asks K12 Stack for routing jobs,
has the engine solve each one on real roads, and sends the answer back. Outbound HTTPS only.

  First run:   k12_routing_worker.py --enroll ABCD-EFGH-JKLM   (the one-time setup code from a draft scenario's Road routing card)
  Then:        k12_routing_worker.py                            (asks for jobs every half minute or so)
               k12_routing_worker.py --once                     (one pass, then exit)

NO NAMES, by construction. A job is points and counts: the campus's point, each stop's point and how many riders
board there, each bus's seats and bell. K12 Stack sends no student, no home, no stop name and no record id, and this
program copies only numbers out of a job into what it sends the engine (build_request). An answer changes nothing by
itself: K12 Stack checks it against the job and a person applies it to a draft scenario.

Needs Python 3.9+. No other packages.

Field status: tested against local stand-ins for K12 Stack and for the engine (test_worker.py). It has NOT been run
against a real VROOM and OSRM, and the engine's answer format was written from recollection of VROOM's API, not
checked against its documentation. Prove it on the district's own roads before relying on it.
"""
import argparse, datetime as dt, http.client, json, os, platform, time, urllib.error, urllib.parse, urllib.request

VERSION = "0.1.0"
ENDPOINT = os.environ.get("K12_ROUTING_ENDPOINT", "")
STATE = os.environ.get("K12_STATE", "/data/routing-worker.json")
VROOM_URL = os.environ.get("K12_VROOM_URL", "http://vroom:3000")
ENGINE = os.environ.get("K12_ENGINE_LABEL", "vroom with osrm")[:80]
ENGINE_TIMEOUT = float(os.environ.get("K12_ENGINE_TIMEOUT", "300"))
MILE = 1609.344


def log(*a):
    print(dt.datetime.now().strftime("%Y-%m-%d %H:%M:%S"), *a, flush=True)


def _num(v, low, high):
    if isinstance(v, bool) or not isinstance(v, (int, float)) or not low <= v <= high:
        raise ValueError("not a number in range")
    return v


def _whole(v, low, high):
    if isinstance(v, bool) or not isinstance(v, int) or not low <= v <= high:
        raise ValueError("not a whole number in range")
    return v


def _point(p):
    return [_num(p["lng"], -180, 180), _num(p["lat"], -90, 90)]      # the engine takes longitude first


# ---------------------------------------------------------------- the engine's request and answer
def build_request(job):
    """Turn a job into the engine's problem. Only numbers are copied; anything else in the job is left behind."""
    try:
        to_school = {"To school": True, "From school": False}[job["direction"]]
        campus = _point(job["campus"])
        service = round(_num(job.get("stop_minutes", 0), 0, 10) * 60)
        stops, vehicles = job["stops"], job["vehicles"]
        if not isinstance(stops, list) or not isinstance(vehicles, list) or not stops or not vehicles:
            raise ValueError("no stops or no buses")
        jobs = [{"id": _whole(s["n"], 1, 100000), "location": _point(s), "service": service,
                 ("pickup" if to_school else "delivery"): [_whole(s["riders"], 0, 1000)]} for s in stops]
        fleet = [{"id": _whole(v["n"], 1, 100000), "capacity": [_whole(v["seats"], 0, 1000)], ("end" if to_school else "start"): campus} for v in vehicles]
    except (KeyError, TypeError) as e:
        raise ValueError(f"the job is not points and counts: {type(e).__name__}")
    return {"vehicles": fleet, "jobs": jobs, "options": {"g": True}}


def to_answer(job, solved):
    """Turn the engine's answer into K12 Stack's: per bus, the stops in order and the drive of each leg.
    To school, leg q is the drive from stop q to the next point (the last one to the campus). From school, leg q is
    the drive to stop q from the point before it (the first one from the campus)."""
    try:
        if not isinstance(solved, dict):
            return {"error": "The routing engine's answer could not be read."}
        if solved.get("code", 0) != 0:
            return {"error": ("The routing engine said: " + str(solved.get("error") or f"code {solved.get('code')}"))[:200]}
        left = solved.get("unassigned") or []
        if not isinstance(left, list):
            raise ValueError("unassigned is not a list")
        if left:
            return {"error": f"The routing engine could not place {len(left)} stop{'' if len(left) == 1 else 's'} on a bus."}
        to_school = job["direction"] == "To school"
        routes = []
        for r in solved["routes"]:
            steps = r["steps"]
            visits = [s for s in steps if s.get("type") == "job"]
            if not visits:
                continue
            order = [int(s["id"] if "id" in s else s["job"]) for s in visits]
            if to_school:
                marks = visits + [next(s for s in steps if s.get("type") == "end")]
                pairs = list(zip(marks[:-1], marks[1:]))
            else:
                start = next((s for s in steps if s.get("type") == "start"), {"duration": 0, "distance": 0})
                marks = [start] + visits
                pairs = list(zip(marks[:-1], marks[1:]))
            route = {"vehicle": int(r["vehicle"]), "stops": order,
                     "leg_minutes": [round(max(0, _num(b["duration"], 0, 1e7) - _num(a["duration"], 0, 1e7)) / 60, 2) for a, b in pairs]}
            if all("distance" in s for s in marks):
                route["leg_miles"] = [round(max(0, _num(b["distance"], 0, 1e9) - _num(a["distance"], 0, 1e9)) / MILE, 2) for a, b in pairs]
            routes.append(route)
        if not routes:
            return {"error": "The routing engine's answer had no route in it."}
        return {"engine": ENGINE, "routes": routes}
    except (KeyError, TypeError, ValueError, AttributeError, StopIteration):
        return {"error": "The routing engine's answer could not be read."}


def ask_engine(problem):
    req = urllib.request.Request(VROOM_URL, method="POST", data=json.dumps(problem).encode())
    req.add_header("Content-Type", "application/json")
    try:
        with urllib.request.urlopen(req, timeout=ENGINE_TIMEOUT) as r:
            return json.loads(r.read() or b"{}")
    except urllib.error.HTTPError as e:              # the engine answers a problem it cannot solve with an error status and a body
        try: return json.loads(e.read())
        except Exception: return {"code": e.code, "error": f"HTTP {e.code}"}


def solve(job):
    try:
        problem = build_request(job)
    except ValueError:
        return {"error": "This worker could not read the job."}
    try:
        solved = ask_engine(problem)
    except (OSError, ValueError):
        return {"error": "The routing engine could not be reached or did not answer in time."}
    return to_answer(job, solved)


# ---------------------------------------------------------------- K12 Stack
def call(method, path, body=None, cred=None):
    if not ENDPOINT:
        raise SystemExit("Set K12_ROUTING_ENDPOINT to the address shown beside the setup code.")
    req = urllib.request.Request(ENDPOINT + path, method=method, data=json.dumps(body).encode() if body is not None else None)
    req.add_header("Content-Type", "application/json")
    req.add_header("User-Agent", f"k12-routing-worker/{VERSION}")
    if cred:
        req.add_header("Authorization", f"Worker {cred['worker_id']}.{cred['secret']}")
    try:
        with urllib.request.urlopen(req, timeout=120) as r:
            return json.loads(r.read() or b"{}")
    except urllib.error.HTTPError as e:
        try: msg = json.loads(e.read()).get("error")
        except Exception: msg = str(e)
        raise RuntimeError(f"K12 Stack said: {msg}")


def bounded_wait(v):
    if isinstance(v, bool) or not isinstance(v, (int, float)):
        return 30
    return int(min(600, max(10, v)))


def enroll(code):
    cred = call("POST", "/enroll", {"code": code, "version": VERSION, "host": platform.node()})
    os.makedirs(os.path.dirname(STATE) or ".", exist_ok=True)
    with open(os.open(STATE, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600), "w") as f:
        json.dump({"worker_id": cred["worker_id"], "secret": cred["secret"]}, f)
    log("Enrolled. The secret is saved in", STATE, "and is not shown again.")


def one_pass(cred):
    """Ask for the jobs that wait, solve each, send each answer. Returns the seconds to wait before the next pass."""
    got = call("GET", "/jobs?" + urllib.parse.urlencode({"version": VERSION, "engine": ENGINE}), cred=cred)
    if not isinstance(got, dict):
        raise RuntimeError("K12 Stack's answer could not be read.")
    jobs = got.get("jobs")
    for item in jobs if isinstance(jobs, list) else []:
        if not isinstance(item, dict) or not isinstance(item.get("id"), str):
            continue
        try:                                             # one job's trouble never stops the others in the pass
            try:
                answer = solve(item.get("job"))
            except Exception:
                answer = {"error": "This worker could not solve the job."}
            said = call("POST", "/answer", {"job": item["id"], "answer": answer}, cred)
            log("job", item["id"], "error: " + answer["error"] if "error" in answer else f"{len(answer['routes'])} routes", "->",
                "accepted" if isinstance(said, dict) and said.get("accepted") else f"not accepted: {said.get('problem') if isinstance(said, dict) else said}")
        except (RuntimeError, OSError, ValueError, http.client.HTTPException) as e:
            log("job", item["id"], "answer not taken:", e)
    return bounded_wait(got.get("poll_seconds"))


def main():
    ap = argparse.ArgumentParser(description="K12 Stack routing worker (points and counts only)")
    ap.add_argument("--enroll"); ap.add_argument("--once", action="store_true")
    a = ap.parse_args()
    if a.enroll:
        enroll(a.enroll); return
    try:
        with open(STATE) as f: cred = json.load(f)
    except OSError:
        raise SystemExit("Not enrolled yet. Run with --enroll and the setup code from a draft scenario's Road routing card.")
    while True:
        wait = 30
        try: wait = one_pass(cred)
        except (RuntimeError, OSError, ValueError, http.client.HTTPException) as e: log("could not reach K12 Stack:", e)
        if a.once: return
        time.sleep(wait)


if __name__ == "__main__":
    main()
