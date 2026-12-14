#!/usr/bin/env python3
"""Tests for the routing worker, against small local stand-ins for K12 Stack and for the routing engine.
Run: python3 routing-worker/test_worker.py
The stand-in engine answers in the shape this worker was written to read. That shows the worker is consistent with
itself. It does not show that a real VROOM and OSRM answer that way: the worker has never been run against them."""
import http.server, json, os, stat, sys, tempfile, threading, unittest, urllib.parse
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import k12_routing_worker as w

JOB_TO = {"campus": {"lat": 29.60, "lng": -95.60}, "direction": "To school", "margin_minutes": 10, "stop_minutes": 1,
          "stops": [{"n": 1, "lat": 29.63, "lng": -95.63, "riders": 3}, {"n": 2, "lat": 29.62, "lng": -95.62, "riders": 2}],
          "vehicles": [{"n": 1, "seats": 40, "bell": "07:30"}, {"n": 2, "seats": 20, "bell": "07:30"}]}
JOB_FROM = dict(JOB_TO, direction="From school")
# what the engine is expected to send back: per route, steps with the travel seconds and metres so far
ENGINE_TO = {"code": 0, "unassigned": [], "routes": [{"vehicle": 1, "steps": [
    {"type": "job", "id": 1, "duration": 0, "distance": 0}, {"type": "job", "id": 2, "duration": 240, "distance": 2414},
    {"type": "end", "duration": 600, "distance": 6035}]}]}
ENGINE_FROM = {"code": 0, "unassigned": [], "routes": [{"vehicle": 2, "steps": [
    {"type": "start", "duration": 0, "distance": 0}, {"type": "job", "job": 2, "duration": 180, "distance": 1609.344},
    {"type": "job", "job": 1, "duration": 480, "distance": 4828.032}]}]}


def serve(handler):
    """A local HTTP server on a free port. handler(method, path, headers, body) -> (status, object)."""
    class H(http.server.BaseHTTPRequestHandler):
        def _do(self):
            n = int(self.headers.get("Content-Length") or 0)
            body = json.loads(self.rfile.read(n)) if n else None
            status, out = handler(self.command, self.path, self.headers, body)
            data = json.dumps(out).encode()
            self.send_response(status); self.send_header("Content-Type", "application/json"); self.send_header("Content-Length", str(len(data))); self.end_headers()
            self.wfile.write(data)
        do_GET = do_POST = _do
        def log_message(self, *a): pass
    srv = http.server.ThreadingHTTPServer(("127.0.0.1", 0), H)
    threading.Thread(target=srv.serve_forever, daemon=True).start()
    return srv, f"http://127.0.0.1:{srv.server_address[1]}"


def strings_in(x):
    if isinstance(x, dict): return [s for v in x.values() for s in strings_in(v)]
    if isinstance(x, list): return [s for v in x for s in strings_in(v)]
    return [x] if isinstance(x, str) else []


class Request(unittest.TestCase):
    def test_to_school_ends_at_the_campus_and_picks_up(self):
        r = w.build_request(JOB_TO)
        self.assertEqual(r["vehicles"], [{"id": 1, "capacity": [40], "end": [-95.60, 29.60]}, {"id": 2, "capacity": [20], "end": [-95.60, 29.60]}])
        self.assertEqual(r["jobs"], [{"id": 1, "location": [-95.63, 29.63], "service": 60, "pickup": [3]}, {"id": 2, "location": [-95.62, 29.62], "service": 60, "pickup": [2]}])

    def test_from_school_starts_at_the_campus_and_drops_off(self):
        r = w.build_request(JOB_FROM)
        self.assertEqual(r["vehicles"][0], {"id": 1, "capacity": [40], "start": [-95.60, 29.60]})
        self.assertEqual(r["jobs"][1], {"id": 2, "location": [-95.62, 29.62], "service": 60, "delivery": [2]})

    def test_only_points_and_counts_go_to_the_engine(self):
        job = json.loads(json.dumps(JOB_TO))
        job["stops"][0]["name"] = "Mill Lane"; job["vehicles"][0]["driver"] = "Dana"; job["note"] = "anything"
        r = w.build_request(job)
        self.assertEqual(strings_in(r), [], "the request holds numbers only")
        self.assertEqual(sorted(r), ["jobs", "options", "vehicles"])

    def test_a_job_that_is_not_points_and_counts_is_refused(self):
        for bad in ({}, dict(JOB_TO, direction="Sideways"), dict(JOB_TO, stops=[]), dict(JOB_TO, vehicles=[]),
                    dict(JOB_TO, stops=[{"n": 1, "lat": "29.6", "lng": -95.6, "riders": 1}]), dict(JOB_TO, campus={"lat": 129, "lng": -95.6}),
                    dict(JOB_TO, vehicles=[{"n": 1, "seats": True}]), dict(JOB_TO, stops=[{"n": 1, "lat": 29.6, "lng": -95.6, "riders": 1.5}])):
            with self.assertRaises(ValueError):
                w.build_request(bad)


class Answer(unittest.TestCase):
    def test_to_school_legs_run_from_each_stop_to_the_next_point(self):
        a = w.to_answer(JOB_TO, ENGINE_TO)
        self.assertEqual(a, {"engine": w.ENGINE, "routes": [{"vehicle": 1, "stops": [1, 2], "leg_minutes": [4.0, 6.0], "leg_miles": [1.5, 2.25]}]})

    def test_from_school_legs_run_to_each_stop_from_the_point_before(self):
        a = w.to_answer(JOB_FROM, ENGINE_FROM)
        self.assertEqual(a["routes"], [{"vehicle": 2, "stops": [2, 1], "leg_minutes": [3.0, 5.0], "leg_miles": [1.0, 2.0]}])

    def test_miles_are_left_out_when_the_engine_gives_no_distance(self):
        eng = json.loads(json.dumps(ENGINE_TO))
        for s in eng["routes"][0]["steps"]: s.pop("distance")
        a = w.to_answer(JOB_TO, eng)
        self.assertEqual(a["routes"], [{"vehicle": 1, "stops": [1, 2], "leg_minutes": [4.0, 6.0]}])

    def test_a_stop_the_engine_could_not_place_is_an_error_not_a_partial_answer(self):
        a = w.to_answer(JOB_TO, dict(ENGINE_TO, unassigned=[{"id": 2}]))
        self.assertEqual(list(a), ["error"]); self.assertIn("1 stop", a["error"])

    def test_an_engine_error_is_passed_on_as_an_error(self):
        a = w.to_answer(JOB_TO, {"code": 2, "error": "Unfound route(s) from location [-95.63,29.63]"})
        self.assertEqual(list(a), ["error"]); self.assertIn("Unfound route", a["error"])
        self.assertLessEqual(len(a["error"]), 200)

    def test_an_answer_the_worker_cannot_read_is_an_error(self):
        for odd in ({"code": 0}, {"code": 0, "routes": [{"vehicle": 1}]}, {"code": 0, "routes": [{"vehicle": 1, "steps": [{"type": "job", "id": 1}]}]},
                    {"code": 0, "routes": [{"vehicle": 1, "steps": [{"type": "job", "id": 1, "duration": 0}]}]}, "nonsense", None):
            a = w.to_answer(JOB_TO, odd)
            self.assertEqual(list(a), ["error"], odd)

    def test_an_engine_answer_with_odd_parts_is_an_error_not_a_crash(self):
        for odd in ({"code": 0, "routes": [{"vehicle": 1, "steps": ["job", 1]}]}, {"code": 0, "routes": ["x"]}, {"code": 0, "routes": None},
                    {"code": 0, "unassigned": "none", "routes": []}):
            self.assertEqual(list(w.to_answer(JOB_TO, odd)), ["error"], odd)

    def test_routes_with_no_stop_are_dropped(self):
        eng = json.loads(json.dumps(ENGINE_TO)); eng["routes"].append({"vehicle": 2, "steps": [{"type": "end", "duration": 0, "distance": 0}]})
        self.assertEqual(len(w.to_answer(JOB_TO, eng)["routes"]), 1)


class Door(unittest.TestCase):
    def setUp(self):
        self.seen = []; self.answers = []; self.engine_seen = []
        def k12(method, path, headers, body):
            self.seen.append((method, path, headers.get("Authorization"), body))
            if path == "/enroll": return 200, {"worker_id": "11111111-2222-3333-4444-555555555555", "secret": "s" * 43, "note": "x"}
            if path.startswith("/jobs"): return 200, {"jobs": [{"id": "aaaaaaaa-0000-0000-0000-000000000001", "job": JOB_TO}], "poll_seconds": 45}
            if path == "/answer": self.answers.append(body); return 200, {"accepted": True, "problem": None}
            return 404, {"error": "Not found."}
        def engine(method, path, headers, body):
            self.engine_seen.append((method, path, body)); return 200, ENGINE_TO
        self.k12, k12_url = serve(k12); self.engine, engine_url = serve(engine)
        self.dir = tempfile.TemporaryDirectory()
        w.ENDPOINT = k12_url; w.VROOM_URL = engine_url; w.STATE = os.path.join(self.dir.name, "state", "worker.json")
        self.cred = {"worker_id": "11111111-2222-3333-4444-555555555555", "secret": "s" * 43}

    def tearDown(self):
        self.k12.shutdown(); self.engine.shutdown(); self.dir.cleanup()

    def test_enroll_saves_the_secret_for_the_owner_only(self):
        w.enroll("ABCD-EFGH-JKLM")
        method, path, auth, body = self.seen[0]
        self.assertEqual((method, path, auth), ("POST", "/enroll", None)); self.assertEqual(body["code"], "ABCD-EFGH-JKLM"); self.assertEqual(body["version"], w.VERSION)
        self.assertEqual(stat.S_IMODE(os.stat(w.STATE).st_mode), 0o600)
        with open(w.STATE) as f: self.assertEqual(json.load(f), self.cred)

    def test_one_pass_reads_a_job_asks_the_engine_and_sends_the_answer(self):
        wait = w.one_pass(self.cred)
        self.assertEqual(wait, 45)
        method, path, auth, _ = self.seen[0]
        q = urllib.parse.parse_qs(urllib.parse.urlparse(path).query)
        self.assertEqual((method, auth), ("GET", "Worker 11111111-2222-3333-4444-555555555555." + "s" * 43))
        self.assertEqual(q, {"version": [w.VERSION], "engine": [w.ENGINE]})
        self.assertEqual(self.engine_seen, [("POST", "/", w.build_request(JOB_TO))])
        self.assertEqual(self.answers, [{"job": "aaaaaaaa-0000-0000-0000-000000000001",
                                         "answer": {"engine": w.ENGINE, "routes": [{"vehicle": 1, "stops": [1, 2], "leg_minutes": [4.0, 6.0], "leg_miles": [1.5, 2.25]}]}}])

    def test_an_engine_that_cannot_be_reached_is_reported_as_an_error(self):
        self.engine.shutdown(); self.engine.server_close()
        w.one_pass(self.cred)
        self.assertEqual(len(self.answers), 1); self.assertEqual(list(self.answers[0]["answer"]), ["error"])
        self.assertIn("routing engine", self.answers[0]["answer"]["error"])

    def test_a_job_the_worker_cannot_read_is_reported_as_an_error_and_never_reaches_the_engine(self):
        bad = dict(JOB_TO, stops=[{"n": 1, "lat": "x", "lng": 0, "riders": 1}])
        def k12(method, path, headers, body):
            if path.startswith("/jobs"): return 200, {"jobs": [{"id": "aaaaaaaa-0000-0000-0000-000000000002", "job": bad}]}
            self.answers.append(body); return 200, {"accepted": False, "problem": "x"}
        srv, url = serve(k12); w.ENDPOINT = url
        try:
            self.assertEqual(w.one_pass(self.cred), 30)
        finally:
            srv.shutdown()
        self.assertEqual(self.engine_seen, []); self.assertEqual(list(self.answers[0]["answer"]), ["error"])

    def test_a_refused_answer_does_not_stop_the_other_jobs_of_the_pass(self):
        ids = ["aaaaaaaa-0000-0000-0000-00000000000%d" % i for i in (1, 2, 3)]
        def k12(method, path, headers, body):
            if path.startswith("/jobs"): return 200, {"jobs": [{"id": i, "job": JOB_TO} for i in ids] + ["junk", {"id": "x", "job": "junk"}]}
            self.answers.append(body["job"])
            return (400, {"error": "That request was cancelled."}) if body["job"] == ids[0] else (200, {"accepted": True})
        srv, url = serve(k12); w.ENDPOINT = url
        try:
            w.one_pass(self.cred)
        finally:
            srv.shutdown()
        self.assertEqual(self.answers[:3], ids, "every job got its answer though the first was refused")

    def test_the_wait_between_passes_is_kept_within_bounds(self):
        self.assertEqual(w.bounded_wait(1), 10); self.assertEqual(w.bounded_wait(99999), 600); self.assertEqual(w.bounded_wait("soon"), 30); self.assertEqual(w.bounded_wait(None), 30)


if __name__ == "__main__":
    unittest.main()
