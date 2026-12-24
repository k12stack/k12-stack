#!/usr/bin/env python3
"""K12 Stack map loader.

Reads a road file and an address file on a computer the district controls, cuts them to the district's area, and
sends the roads and address points to K12 Stack, into the district's own database. It sends public map data only:
no student, no home and no name of a person is read or sent.

  roads:      k12_map_loader.py roads texas-latest.osm.pbf --area 29.30,-96.10,29.80,-95.40
  addresses:  k12_map_loader.py addresses county-address-points.shp --source "County 9-1-1 address points" --made-on 2026-10-01
  a look:     add --dry-run to read the file, say what is in it and send nothing

--area is south,west,north,east. Make it a few miles wider than the district, so a way that leaves it and comes back is found.
Roads come from an OpenStreetMap file: .osm.pbf, or .osm (XML). Addresses come from a .csv, a .shp with its .dbf beside
it, or one GeoJSON point to a line (.geojson, .ndjson).

It uses the routing worker's setup: enroll once with k12_routing_worker.py --enroll CODE, and set K12_ROUTING_ENDPOINT.
Loading changes nothing by itself. In K12 Stack, a person opens Transportation, Map, and puts the loaded map or address
book in use.

Needs Python 3.9+. No other packages.
"""
import argparse, array, bisect, csv, datetime as dt, json, math, multiprocessing, os, re, struct, sys, xml.etree.ElementTree as ET, zlib
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import k12_routing_worker as worker

# miles per hour where a road says nothing, by kind. A bus's pace on an open road, not a car's.
ROADS = {"motorway": 60, "trunk": 50, "primary": 40, "secondary": 35, "tertiary": 30, "unclassified": 30, "residential": 20, "living_street": 10, "road": 25,
         "motorway_link": 40, "trunk_link": 35, "primary_link": 30, "secondary_link": 25, "tertiary_link": 25}
CREDIT = "© OpenStreetMap contributors"
MAX_ROWS, MAX_BYTES = 4000, 900_000


def miles(a, b, c, d):
    """Miles between two points in millionths of a degree."""
    la1, la2 = math.radians(a / 1e6), math.radians(c / 1e6)
    h = math.sin((la2 - la1) / 2) ** 2 + math.cos(la1) * math.cos(la2) * math.sin(math.radians((d - b) / 1e6) / 2) ** 2
    return 2 * 3958.8 * math.asin(min(1, math.sqrt(h)))


def area(text):
    try:
        s, w, n, e = [float(x) for x in text.split(",")]
    except ValueError:
        raise SystemExit("--area is four numbers: south,west,north,east")
    if not (-90 <= s < n <= 90 and -180 <= w < e <= 180) or n - s > 5 or e - w > 5:
        raise SystemExit("--area is south,west,north,east in degrees, at most five degrees on a side.")
    return tuple(round(x * 1e6) for x in (s, w, n, e))


# ---------------------------------------------------------------- the .osm.pbf format, read with nothing but Python
def fields(b):
    """Each (number, value) of a protobuf message. A length-delimited value is bytes, anything else a whole number."""
    i, end = 0, len(b)
    while i < end:
        k = shift = 0
        while True:
            c = b[i]; i += 1; k |= (c & 127) << shift
            if c < 128: break
            shift += 7
        t = k & 7
        if t in (0, 2):
            v = shift = 0
            while True:
                c = b[i]; i += 1; v |= (c & 127) << shift
                if c < 128: break
                shift += 7
            if t == 2: v, i = b[i:i + v], i + v
        elif t == 1: v, i = b[i:i + 8], i + 8
        elif t == 5: v, i = b[i:i + 4], i + 4
        else: raise ValueError("not a road file")
        yield k >> 3, v


def packed(b):
    out, v, shift = [], 0, 0
    add = out.append
    for c in b:
        if c < 128:
            add(v | c << shift); v = shift = 0
        else:
            v |= (c & 127) << shift; shift += 7
    return out


def deltas(b):
    out, at = [], 0
    for v in packed(b):
        at += (v >> 1) ^ -(v & 1); out.append(at)
    return out


def blobs(path):
    with open(path, "rb") as f:
        while True:
            head = f.read(4)
            if not head: return
            if len(head) < 4: raise ValueError("the file ends early")
            h = dict(fields(f.read(struct.unpack(">I", head)[0])))
            yield h[1].decode(), f.read(h[3])


def unblob(b):
    m = dict(fields(b))
    if 1 in m: return m[1]
    if 3 in m: return zlib.decompress(m[3])
    raise ValueError("This road file is packed in a way this program does not read. Use a .osm.pbf packed with zlib, or a .osm file.")


def keep(tags):
    """What a way is to a bus: (name, one way, open to all, miles per hour), or None when it is not a street."""
    kind = tags.get("highway")
    if kind not in ROADS or tags.get("area") == "yes": return None
    shut = {tags.get(k) for k in ("access", "vehicle", "motor_vehicle")}
    if "no" in shut and tags.get("motor_vehicle") not in ("yes", "permissive", "designated"): return None
    one = tags.get("oneway")
    way = -1 if one in ("-1", "reverse") else 1 if one in ("yes", "true", "1") or (one != "no" and (tags.get("junction") in ("roundabout", "circular") or kind in ("motorway", "motorway_link"))) else 0
    m = re.match(r"^\s*(\d+)\s*(mph)?", tags.get("maxspeed", ""))
    mph = ROADS[kind]
    if m: mph = min(60, int(m.group(1)) if m.group(2) else round(int(m.group(1)) * 0.6214))
    return (tags.get("name") or (tags.get("ref") or "").split(";")[0].strip() or None, way, 0 if shut & {"private", "customers", "permit", "residents"} else 1, max(5, mph))


def read_block(job):
    """One block of the file: the points in the area, and the streets."""
    data, box = job
    s, w, n, e = box
    strings, groups, gran, la0, lo0 = [], [], 100, 0, 0
    for k, v in fields(unblob(data)):
        if k == 1: strings = [x for _, x in fields(v)]
        elif k == 2: groups.append(v)
        elif k == 17: gran = v
        elif k == 19: la0 = v if v < 1 << 63 else v - (1 << 64)
        elif k == 20: lo0 = v if v < 1 << 63 else v - (1 << 64)
    pts, ways = [], []
    text = lambda i: strings[i].decode("utf-8", "replace")
    for g in groups:
        for k, v in fields(g):
            if k == 2:
                d = dict(fields(v))
                for i, la, lo in zip(deltas(d[1]), deltas(d[8]), deltas(d[9])):
                    la = (la0 + gran * la) // 1000; lo = (lo0 + gran * lo) // 1000                # billionths of a degree to millionths
                    if s <= la <= n and w <= lo <= e: pts.append((i, la, lo))
            elif k == 1:
                d = dict(fields(v)); z = lambda x: (x >> 1) ^ -(x & 1)
                la, lo = (la0 + gran * z(d[8])) // 1000, (lo0 + gran * z(d[9])) // 1000
                if s <= la <= n and w <= lo <= e: pts.append((z(d[1]), la, lo))
            elif k == 3:
                d = dict(fields(v))
                road = keep({text(a): text(b) for a, b in zip(packed(d.get(2, b"")), packed(d.get(3, b"")))}) if 2 in d else None
                if road: ways.append((road, deltas(d.get(8, b""))))
    return pts, ways


def read_pbf(path, box, jobs):
    made = None
    def data():
        nonlocal made
        for kind, b in blobs(path):
            if kind == "OSMHeader":
                h = {}
                for k, v in fields(unblob(b)):
                    if k == 4 and v.decode() not in ("OsmSchema-V0.6", "DenseNodes"): raise ValueError(f"This road file needs {v.decode()}, which this program does not read.")
                    h[k] = v
                if 32 in h: made = dt.datetime.fromtimestamp(h[32], dt.timezone.utc).date().isoformat()
            elif kind == "OSMData": yield b, box
    pts, ways = [], []
    with multiprocessing.Pool(jobs) as pool:
        for i, (p, w) in enumerate(pool.imap(read_block, data(), 8)):
            pts += p; ways += w
            if i % 2000 == 1999: worker.log(f"{i + 1} blocks read, {len(pts)} points in the area")
    return pts, ways, made


def read_xml(path, box):
    s, w, n, e = box
    pts, ways, made = [], [], None
    for _, x in ET.iterparse(path):
        if x.tag == "node":
            la, lo = round(float(x.get("lat")) * 1e6), round(float(x.get("lon")) * 1e6)
            if s <= la <= n and w <= lo <= e: pts.append((int(x.get("id")), la, lo))
        elif x.tag == "way":
            road = keep({t.get("k"): t.get("v") for t in x.findall("tag")})
            if road: ways.append((road, [int(r.get("ref")) for r in x.findall("nd")]))
        elif x.tag == "meta" and x.get("osm_base"): made = x.get("osm_base")[:10]
        if x.tag in ("node", "way", "relation"): x.clear()
    return pts, ways, made


# ---------------------------------------------------------------- streets into stretches between corners
def simpler(line, feet=8):
    """Leaves out a point that sits within a few feet of the line between its neighbors."""
    if len(line) <= 2: return line
    ky = 364_800 / 1e6; kx = ky * math.cos(math.radians(line[0][0] / 1e6))
    (y1, x1), (y2, x2) = line[0], line[-1]
    ay, ax = (y2 - y1) * ky, (x2 - x1) * kx; l2 = ay * ay + ax * ax
    worst, at = -1, 0
    for i in range(1, len(line) - 1):
        py, px = (line[i][0] - y1) * ky, (line[i][1] - x1) * kx
        t = max(0, min(1, (py * ay + px * ax) / l2)) if l2 else 0
        d = math.hypot(py - t * ay, px - t * ax)
        if d > worst: worst, at = d, i
    if worst <= feet: return [line[0], line[-1]]
    return simpler(line[:at + 1], feet)[:-1] + simpler(line[at:], feet)


def stretches(pts, ways):
    """Rows for K12 Stack: [n, from corner, to corner, miles, name, one way, open to all, mph, line]."""
    pts.sort()
    ids = array.array("q", (p[0] for p in pts)); la = array.array("i", (p[1] for p in pts)); lo = array.array("i", (p[2] for p in pts))
    def find(i):
        k = bisect.bisect_left(ids, i)
        return k if k < len(ids) and ids[k] == i else None
    runs, used = [], {}
    for road, refs in ways:
        run = []
        for r in refs + [None]:                          # a street that leaves the area is cut there
            k = find(r) if r is not None else None
            if k is not None:
                if not run or run[-1] != k: run.append(k)
            else:
                if len(run) > 1: runs.append((road, run))
                run = []
    for _, run in runs:
        for i, k in enumerate(run): used[k] = used.get(k, 0) + (2 if i in (0, len(run) - 1) else 1)
    corner, rows = {}, []
    for (name, way, free, mph), run in runs:
        if way < 0: run = run[::-1]
        start = 0
        for i in range(1, len(run)):
            if used[run[i]] < 2 and i < len(run) - 1: continue
            part = [(la[k], lo[k]) for k in run[start:i + 1]]
            m = sum(miles(*p, *q) for p, q in zip(part, part[1:]))
            a, b = (corner.setdefault(k, len(corner) + 1) for k in (run[start], run[i]))
            start = i
            if m == 0: continue
            rows.append([len(rows) + 1, a, b, round(m, 5), name, 1 if way else 0, free, mph, [v for p in simpler(part) for v in p]])
    return rows


# ---------------------------------------------------------------- address points
NAMES = {"number": ["add_number", "addnum", "house_number", "housenumber", "house_num", "hno", "st_num", "number", "address_number"],
         "street": ["fullstname", "st_fullname", "full_street", "fullstreet", "streetname", "street_name", "fullname", "street"],
         "city": ["post_comm", "postcomm", "inc_muni", "incmuni", "city", "community"], "zip": ["post_code", "postcode", "zipcode", "zip_code", "zip", "zip5"],
         "lat": ["latitude", "lat", "y"], "lng": ["longitude", "long", "lon", "lng", "x"]}
PARTS = [["st_predir", "predir", "stpredir"], ["st_pretyp", "pretype", "stpretyp"], ["st_name", "stname", "st_nam"], ["st_postyp", "posttype", "st_type", "stpostyp"], ["st_posdir", "postdir", "stposdir"]]


def columns(header, given):
    low = {h.strip().lower(): h for h in header}
    out = {}
    for k, names in NAMES.items():
        if k in given:
            if given[k].lower() not in low: raise SystemExit(f"There is no column named {given[k]}. The file has: {', '.join(header)}")
            out[k] = low[given[k].lower()]
        else: out[k] = next((low[n] for n in names if n in low), None)
    parts = [next((low[n] for n in p if n in low), None) for p in PARTS]
    if "street" not in given and parts[2]: out["street"] = None; out["parts"] = [p for p in parts if p]
    if not out["number"] or not (out["street"] or out.get("parts")):
        raise SystemExit(f"No house number or street column was found. Name them with --columns number=...,street=... The file has: {', '.join(header)}")
    return out


def dbf(path):
    with open(path, "rb") as f:
        h = f.read(32); n, hs, rs = struct.unpack("<IHH", h[4:12]); fs = []
        while True:
            d = f.read(32)
            if d[0] == 13: break
            fs.append((d[:11].split(b"\0")[0].decode("latin-1"), d[16]))
        f.seek(hs)
        for _ in range(n):
            r = f.read(rs); i = 1; row = {}
            for name, size in fs: row[name] = r[i:i + size].decode("utf-8", "replace").strip(); i += size
            yield None if r[:1] == b"*" else row


def shp_points(path):
    prj = os.path.splitext(path)[0] + ".prj"
    text = open(prj, encoding="latin-1").read().upper() if os.path.exists(prj) else ""
    mercator = "MERCATOR" in text
    if text.startswith("PROJCS") and not mercator:
        raise SystemExit("This shapefile is in a flat map projection. Save it with plain latitude and longitude (WGS 84) first.")
    with open(path, "rb") as f:
        f.seek(100)
        while True:
            h = f.read(8)
            if len(h) < 8: return
            b = f.read(struct.unpack(">i", h[4:])[0] * 2); t = struct.unpack("<i", b[:4])[0]
            if t not in (1, 11, 21): yield None; continue
            x, y = struct.unpack("<dd", b[4:20])
            if mercator: x, y = math.degrees(x / 6378137), math.degrees(2 * math.atan(math.exp(y / 6378137)) - math.pi / 2)
            yield y, x


def rows_of(path):
    """Each address as (fields, (lat, lng) or None)."""
    low = path.lower()
    if low.endswith(".shp"):
        base = os.path.splitext(path)[0]; d = next((base + x for x in (".dbf", ".DBF") if os.path.exists(base + x)), None)
        if not d: raise SystemExit("The .dbf file that goes with this .shp is not beside it.")
        for r, p in zip(dbf(d), shp_points(path)):
            if r is not None and p is not None: yield r, p
    elif low.endswith((".geojson", ".ndjson", ".jsonl")):
        with open(path, encoding="utf-8") as f:
            for l in f:
                l = l.strip().rstrip(",")
                if not l.startswith("{") or '"Point"' not in l: continue
                j = json.loads(l); c = (j.get("geometry") or {}).get("coordinates")
                if c: yield {k: "" if v is None else str(v) for k, v in (j.get("properties") or {}).items()}, (c[1], c[0])
    else:
        with open(path, encoding="utf-8-sig", newline="") as f:
            for r in csv.DictReader(f): yield r, None


def streets(path, box, given):
    """Rows for K12 Stack: [street, city, zip, [house numbers], [latitudes], [longitudes]], a street in one ZIP code to a row."""
    col, out, n, skipped = None, {}, 0, 0
    for r, p in rows_of(path):
        if col is None:
            col = columns(list(r), given)
            if p is None and not (col["lat"] and col["lng"]): raise SystemExit("No latitude and longitude columns were found. Name them with --columns lat=...,lng=...")
        num = re.match(r"^\s*(\d{1,7})", r.get(col["number"]) or "")
        name = " ".join((r.get(c) or "").strip() for c in col["parts"]) if col.get("parts") else (r.get(col["street"]) or "")
        name = re.sub(r"\s+", " ", name).strip()
        try: y, x = p or (float(r[col["lat"]]), float(r[col["lng"]]))
        except (TypeError, ValueError): skipped += 1; continue
        y, x = round(y * 1e6), round(x * 1e6)
        if not num or int(num.group(1)) == 0 or not name or (box and not (box[0] <= y <= box[2] and box[1] <= x <= box[3])): skipped += 1; continue
        z = re.match(r"^\s*(\d{5})", (r.get(col["zip"]) or "") if col["zip"] else "")
        k = (name.upper(), (r.get(col["city"]) or "").strip().upper() if col["city"] else "", z.group(1) if z else "")
        s = out.setdefault(k, (name, {}))[1]
        if int(num.group(1)) in s: skipped += 1; continue            # a second point for the same house, such as each apartment's
        s[int(num.group(1))] = (y, x); n += 1
    return [[name, k[1] or None, k[2] or None, list(s), [v[0] for v in s.values()], [v[1] for v in s.values()]] for k, (name, s) in sorted(out.items())], n, skipped


# ---------------------------------------------------------------- sending
def pieces(rows):
    """The rows in requests no larger than the door takes."""
    part, size = [], 0
    for r in rows:
        n = len(json.dumps(r))
        if part and (len(part) >= MAX_ROWS or size + n > MAX_BYTES): yield part; part, size = [], 0
        part.append(r); size += n
    if part: yield part


def send(path, about, rows, key, total):
    try:
        with open(worker.STATE) as f: cred = json.load(f)
    except OSError:
        raise SystemExit("Not enrolled yet. Run k12_routing_worker.py --enroll with the setup code first.")
    got = worker.call("POST", path, {"step": "start", **about}, cred)[key]
    sent = 0
    for part in pieces(rows):
        worker.call("POST", path, {"step": "rows", key: got, "rows": part}, cred); sent += len(part)
        worker.log(f"{sent} of {len(rows)} sent")
    worker.call("POST", path, {"step": "finish", key: got, **total}, cred)


def main(argv=None):
    ap = argparse.ArgumentParser(description="K12 Stack map loader (public roads and address points only)")
    ap.add_argument("what", choices=["roads", "addresses"]); ap.add_argument("file")
    ap.add_argument("--area", help="south,west,north,east"); ap.add_argument("--source"); ap.add_argument("--credit"); ap.add_argument("--made-on")
    ap.add_argument("--columns", default="", help="number=...,street=...,city=...,zip=...,lat=...,lng=..."); ap.add_argument("--jobs", type=int, default=os.cpu_count() or 1); ap.add_argument("--dry-run", action="store_true")
    a = ap.parse_args(argv)
    if a.made_on and not re.fullmatch(r"\d{4}-\d\d-\d\d", a.made_on): raise SystemExit("--made-on is a date, like 2026-10-01")
    box = area(a.area) if a.area else None
    if a.what == "roads":
        if not box: raise SystemExit("Say which area to keep with --area south,west,north,east")
        pts, ways, made = read_pbf(a.file, box, a.jobs) if a.file.lower().endswith(".pbf") else read_xml(a.file, box)
        rows = stretches(pts, ways)
        if not rows: raise SystemExit("No road was found in that area.")
        worker.log(f"{len(rows)} stretches of road, {round(sum(r[3] for r in rows))} miles, {sum(1 for r in rows if r[5])} one-way, {sum(1 for r in rows if not r[6])} private")
        if not a.dry_run:
            send("/road-map", {"source": a.source or "OpenStreetMap", "made_on": a.made_on or made, "credit": a.credit or (CREDIT if not a.source else None)}, rows, "map", {"segments": len(rows)})
            worker.log("Sent. In K12 Stack, open Transportation, Map, and put this road map in use.")
    else:
        if not a.source: raise SystemExit('Say where the addresses come from, like --source "County 9-1-1 address points"')
        given = dict(x.split("=", 1) for x in a.columns.split(",") if "=" in x)
        rows, n, skipped = streets(a.file, box, {k.strip(): v.strip() for k, v in given.items()})
        if not rows: raise SystemExit("No address was found.")
        worker.log(f"{n} addresses on {len(rows)} streets. {skipped} rows left out: no number, no street, no point, outside the area, or a second point for the same house.")
        if not a.dry_run:
            send("/addresses", {"source": a.source, "made_on": a.made_on, "credit": a.credit}, rows, "file", {"points": n})
            worker.log("Sent. In K12 Stack, open Transportation, Map, and put this address book in use.")
    return rows


if __name__ == "__main__":
    main()
