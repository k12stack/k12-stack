#!/usr/bin/env python3
"""Tests for the map loader, on a small made-up town written here as an .osm file, an .osm.pbf file, a .csv and a shapefile.
Run: python3 routing-worker/test_map_loader.py"""
import json, os, struct, sys, tempfile, unittest, zlib
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import k12_map_loader as m, k12_routing_worker as w
from test_worker import serve

# corners a tenth of a degree or so apart, west to east and south to north; 9 is outside the area
NODES = {1: (29.60, -95.70), 2: (29.60, -95.69), 3: (29.60, -95.68), 4: (29.61, -95.70), 5: (29.61, -95.69), 6: (29.61, -95.68), 7: (29.605, -95.69), 8: (29.6050001, -95.6900001), 9: (29.60, -95.60), 10: (29.602, -95.685), 11: (29.602, -95.684)}
WAYS = [([1, 2, 3, 9], {"highway": "residential", "name": "Elm Street"}), ([4, 5, 6], {"highway": "primary", "name": "Main Street", "oneway": "yes", "maxspeed": "45 mph"}),
        ([2, 7, 5], {"highway": "secondary", "ref": "FM 9;TX 3"}), ([3, 6], {"highway": "tertiary", "oneway": "-1", "maxspeed": "50"}), ([2, 10], {"highway": "residential", "access": "private", "name": "Gate Lane"}),
        ([10, 11], {"highway": "service"}), ([1, 4], {"highway": "footway"}), ([1, 5], {"highway": "residential", "access": "no"}), ([4, 1], {"highway": "residential", "junction": "roundabout"})]
AREA = "29.5,-95.75,29.65,-95.65"


def xml(path):
    with open(path, "w") as f:
        f.write('<osm version="0.6"><meta osm_base="2026-12-20T20:21:00Z"/>' + "".join(f'<node id="{i}" lat="{a}" lon="{b}"/>' for i, (a, b) in NODES.items()))
        for n, (refs, tags) in enumerate(WAYS): f.write(f'<way id="{n + 1}">' + "".join(f'<nd ref="{r}"/>' for r in refs) + "".join(f'<tag k="{k}" v="{v}"/>' for k, v in tags.items()) + "</way>")
        f.write("</osm>")


def vi(n):
    out = b""
    while True:
        out += bytes([n & 127 | (128 if n > 127 else 0)]); n >>= 7
        if not n: return out
def num(k, v): return vi(k << 3) + vi(v)
def sub(k, b): return vi(k << 3 | 2) + vi(len(b)) + b
def zz(vs):
    out, at = b"", 0
    for v in vs: d = v - at; at = v; out += vi((d << 1) ^ (d >> 63))
    return out
def pbf(path, need=b"DenseNodes"):
    strings = [""]
    def s(t):
        if t not in strings: strings.append(t)
        return strings.index(t)
    ways = b"".join(sub(3, num(1, n + 1) + sub(2, b"".join(vi(s(k)) for k in tags)) + sub(3, b"".join(vi(s(v)) for v in tags.values())) + sub(8, zz(refs))) for n, (refs, tags) in enumerate(WAYS))
    dense = sub(2, sub(1, zz(NODES)) + sub(8, zz([round(a * 1e7) for a, _ in NODES.values()])) + sub(9, zz([round(b * 1e7) for _, b in NODES.values()])))
    table = sub(1, b"".join(sub(1, t.encode()) for t in strings))
    def blob(kind, b):
        z = zlib.compress(b); b = num(2, len(b)) + sub(3, z); h = sub(1, kind) + num(3, len(b))
        return struct.pack(">I", len(h)) + h + b
    with open(path, "wb") as f:
        f.write(blob(b"OSMHeader", sub(4, b"OsmSchema-V0.6") + sub(4, need) + num(32, 1797798060)))
        f.write(blob(b"OSMData", table + sub(2, dense))); f.write(blob(b"OSMData", table + sub(2, ways)))


class Roads(unittest.TestCase):
    def setUp(self): self.dir = tempfile.TemporaryDirectory(); self.p = lambda n: os.path.join(self.dir.name, n)
    def tearDown(self): self.dir.cleanup()
    def rows(self):
        xml(self.p("t.osm")); return m.main(["roads", self.p("t.osm"), "--area", AREA, "--dry-run"])

    def test_streets_are_cut_at_corners(self):
        r = self.rows(); by = {}
        for x in r: by.setdefault(x[4], []).append(x)
        self.assertEqual(len(by["Elm Street"]), 2)                                   # cut where the cross street meets it, and at the edge of the area
        self.assertEqual([x[5] for x in by["Main Street"]], [1, 1]); self.assertEqual({x[7] for x in by["Main Street"]}, {45})
        self.assertEqual(len(by["FM 9"]), 1); self.assertEqual(by["FM 9"][0][5], 0)    # a point no other street touches is not a corner
        self.assertEqual([x[0] for x in r], list(range(1, len(r) + 1)))
        self.assertTrue(all(len(x[8]) >= 4 and len(x[8]) % 2 == 0 for x in r))

    def test_one_way_private_and_shut_roads(self):
        r = self.rows()
        back = next(x for x in r if x[4] is None and x[7] == 31)                       # 50 km an hour, drawn against the traffic
        self.assertEqual((back[5], back[8][:2], back[8][-2:]), (1, [29610000, -95680000], [29600000, -95680000]))
        self.assertEqual([x[6] for x in r if x[4] == "Gate Lane"], [0])
        self.assertEqual(sum(1 for x in r if x[4] is None and x[7] == 20 and x[5] == 1), 1)     # the roundabout goes one way
        self.assertEqual(len(r), 2 + 2 + 1 + 1 + 1 + 1)                               # no footway, no driveway, no closed road

    def test_miles(self):
        a = next(x for x in self.rows() if x[4] == "Elm Street"); self.assertAlmostEqual(a[3], 0.6008, 3)

    def test_the_packed_file_reads_the_same(self):
        a = self.rows(); pbf(self.p("t.osm.pbf"))
        self.assertEqual(m.main(["roads", self.p("t.osm.pbf"), "--area", AREA, "--dry-run", "--jobs", "1"]), a)
        self.assertEqual(m.read_pbf(self.p("t.osm.pbf"), m.area(AREA), 1)[2], "2026-12-20")

    def test_a_file_it_cannot_read_stops(self):
        pbf(self.p("x.osm.pbf"), b"LocationsOnWays")
        with self.assertRaises(ValueError): m.read_pbf(self.p("x.osm.pbf"), m.area(AREA), 1)
        for bad in ("1,2,3", "30,-95,29,-96", "20,-100,30,-90"):
            with self.assertRaises(SystemExit): m.area(bad)

    def test_a_line_loses_only_points_that_say_nothing(self):
        self.assertEqual(m.simpler([(0, 0), (5, 1000), (0, 2000), (3000, 2000)]), [(0, 0), (0, 2000), (3000, 2000)])

    def test_what_is_sent(self):
        xml(self.p("t.osm")); seen = []
        def cloud(method, path, headers, body):
            seen.append((path, headers.get("Authorization"), body)); return 200, {"map": "m1", "file": "f1", "kept": len(body.get("rows", [])), "ready": True}
        srv, url = serve(cloud)
        with open(self.p("s.json"), "w") as f: json.dump({"worker_id": "w", "secret": "s"}, f)
        old = (w.ENDPOINT, w.STATE, m.MAX_ROWS); w.ENDPOINT, w.STATE, m.MAX_ROWS = url, self.p("s.json"), 3
        try: rows = m.main(["roads", self.p("t.osm"), "--area", AREA])
        finally: w.ENDPOINT, w.STATE, m.MAX_ROWS = old; srv.shutdown()
        self.assertEqual([b["step"] for _, _, b in seen], ["start", "rows", "rows", "rows", "finish"])
        self.assertEqual({(p, a) for p, a, _ in seen}, {("/road-map", "Worker w.s")})
        self.assertEqual(seen[0][2], {"step": "start", "source": "OpenStreetMap", "made_on": "2026-12-20", "credit": m.CREDIT})
        self.assertEqual([r for _, _, b in seen for r in b.get("rows", [])], rows); self.assertEqual(seen[-1][2]["segments"], len(rows))


class Addresses(unittest.TestCase):
    setUp, tearDown = Roads.setUp, Roads.tearDown
    WANT = [["N Elm St", "ROSEWOOD", "77001", [104, 101], [29600000, 29601000], [-95700000, -95701000]], ["Oak Ln", None, "77002", [7], [29602000], [-95702000]]]

    def test_csv(self):
        with open(self.p("a.csv"), "w") as f:
            f.write("Add_Number,FullStName,Post_Comm,Post_Code,Latitude,Longitude,Unit\n104,N Elm  St,Rosewood,77001-1234,29.6,-95.7,\n101,N Elm St,Rosewood,77001,29.601,-95.701,1\n"
                    "101,N ELM ST,ROSEWOOD,77001,29.6011,-95.701,2\n7,Oak Ln,,77002,29.602,-95.702,\n,Oak Ln,,77002,29.6,-95.7,\n9,Oak Ln,,77002,,,\n0,Oak Ln,,77002,29.6,-95.7,\n")
        self.assertEqual(m.streets(self.p("a.csv"), None, {}), (self.WANT, 3, 4))

    def test_shapefile_with_the_street_in_parts(self):
        names = [("Add_Number", 6), ("St_PreDir", 6), ("St_Name", 20), ("St_PosTyp", 6), ("Post_Comm", 20), ("Post_Code", 5)]
        data = [(104, "N", "Elm", "St", "Rosewood", "77001", 29.6, -95.7), (101, "N", "Elm", "St", "Rosewood", "77001", 29.601, -95.701), (7, "", "Oak", "Ln", "", "77002", 29.602, -95.702)]
        with open(self.p("a.dbf"), "wb") as f:
            size = 1 + sum(n for _, n in names)
            f.write(struct.pack("<BBBBIHH20x", 3, 126, 1, 1, len(data), 32 + 32 * len(names) + 1, size))
            for n, l in names: f.write(n.encode().ljust(11, b"\0") + b"C" + b"\0" * 4 + bytes([l, 0]) + b"\0" * 14)
            f.write(b"\r")
            for d in data: f.write(b" " + b"".join(str(v).encode().ljust(l) for v, (_, l) in zip(d, names)))
        with open(self.p("a.shp"), "wb") as f:
            f.write(b"\0" * 100)
            for i, d in enumerate(data): f.write(struct.pack(">ii", i + 1, 10) + struct.pack("<idd", 1, d[7], d[6]))
        self.assertEqual(m.streets(self.p("a.shp"), None, {}), (self.WANT, 3, 0))
        with open(self.p("a.prj"), "w") as f: f.write('PROJCS["NAD_1983_StatePlane_Texas_South_Central"]')
        with self.assertRaises(SystemExit): m.streets(self.p("a.shp"), None, {})

    def test_geojson_lines_and_named_columns(self):
        with open(self.p("a.geojson"), "w") as f:
            f.write(json.dumps({"type": "Feature", "properties": {"hn": "7", "road": "Oak Ln", "postcode": "77002"}, "geometry": {"type": "Point", "coordinates": [-95.702, 29.602]}}) + "\n")
        self.assertEqual(m.streets(self.p("a.geojson"), None, {"number": "hn", "street": "road"})[0], [self.WANT[1]])
        with self.assertRaises(SystemExit): m.streets(self.p("a.geojson"), None, {"number": "nope"})


if __name__ == "__main__":
    unittest.main()
