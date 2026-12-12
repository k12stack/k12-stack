#!/usr/bin/env python3
"""K12 Stack energy gateway.

Runs inside the district. Reads building equipment and sends what it reads to K12 Stack, outbound over HTTPS only.

  First run:   k12_energy_gateway.py --enroll ABCD-EFGH-JKLM    (the one-time setup code from Energy > Equipment)
  Then:        k12_energy_gateway.py                             (reads on the schedule set for each connection)
               k12_energy_gateway.py --once                      (one pass, then exit)
               k12_energy_gateway.py --simulate                  (no K12 Stack: print one pass of the simulator)

READ ONLY, by construction. This program contains no code that can change anything in a building:
  Modbus TCP   only function codes 3 and 4 (read holding and input registers) are implemented.
  BACnet/IP    only Who-Is and ReadProperty are implemented. There is no WriteProperty.
  MQTT         it subscribes. It never publishes.
K12 Stack sends this program a list of connections to read and nothing else; replies to a report are counts.

Device credentials stay here, in the environment, and are never sent to K12 Stack:
  K12_MQTT_USER / K12_MQTT_PASS      for an MQTT broker that needs them
Needs Python 3.9+. No other packages.

Field status: the Modbus, MQTT and simulator adapters are tested against local test servers (test_gateway.py). The
BACnet/IP adapter is tested the same way, against a test device written from the same reading of the standard; it has
NOT yet been proven against a real controller. Prove it at the pilot before relying on it.
"""
import argparse, datetime as dt, json, math, os, platform, random, socket, struct, sys, time, urllib.error, urllib.request

VERSION = "0.1.0"
ENDPOINT = os.environ.get("K12_ENERGY_ENDPOINT", "")
STATE = os.environ.get("K12_STATE", "/data/energy-gateway.json")
TIMEOUT = float(os.environ.get("K12_TIMEOUT", "5"))


def log(*a):
    print(dt.datetime.now().strftime("%Y-%m-%d %H:%M:%S"), *a, flush=True)


def now():
    return dt.datetime.now(dt.timezone.utc).replace(microsecond=0).isoformat()


def host_port(address, default_port):
    host, _, port = (address or "").partition(":")
    return host.strip(), int(port) if port.strip().isdigit() else default_port


# ---------------------------------------------------------------- adapters: each returns (points, readings)
# point   = {"address", "name", "unit", "writable"}        reading = {"address", "at", "value"}

def read_simulator(conn):
    """A pretend rooftop unit. Its values are made up and K12 Stack labels everything from it as sample data."""
    t = dt.datetime.now()
    occupied = t.weekday() < 5 and 7 <= t.hour < 17
    rnd = random.Random(f"{conn.get('id')}{t:%Y%m%d%H%M}")
    oat = 62 + 14 * math.sin((t.hour - 9) / 24 * 2 * math.pi) + rnd.uniform(-1, 1)
    zone = (72 if occupied else 78) + rnd.uniform(-0.6, 0.6)
    vals = {"sim/rtu1/run": 1 if occupied else 0, "sim/rtu1/zone_temp": round(zone, 1), "sim/rtu1/zone_sp": 72, "sim/rtu1/oat": round(oat, 1),
            "sim/rtu1/clg": round(max(0, min(100, (oat - 60) * 5)) if occupied else 0), "sim/rtu1/htg": 0, "sim/rtu1/kw": round((9 + rnd.uniform(-1, 1)) if occupied else 0.4, 1)}
    names = {"run": ("Simulated RTU-1 fan status", "on/off"), "zone_temp": ("Simulated RTU-1 zone temperature", "degF"), "zone_sp": ("Simulated RTU-1 zone setpoint", "degF"),
             "oat": ("Simulated outside air temperature", "degF"), "clg": ("Simulated RTU-1 cooling", "%"), "htg": ("Simulated RTU-1 heating", "%"), "kw": ("Simulated RTU-1 power", "kW")}
    at = now()
    points = [{"address": a, "name": names[a.rsplit("/", 1)[1]][0], "unit": names[a.rsplit("/", 1)[1]][1], "writable": False} for a in vals]
    return points, [{"address": a, "at": at, "value": v} for a, v in vals.items()]


def read_modbus(conn):
    """Modbus TCP. address: host[:port][/unit];kind:register[:count[:scale]],...   kind is h (holding) or i (input).
    Example: 10.20.0.9:502/1;i:0:1:0.1,h:100,i:30:2   A count of 2 is read as one 32-bit float, high word first."""
    target, _, spec = (conn.get("address") or "").partition(";")
    hp, _, unit = target.partition("/")
    host, port = host_port(hp, 502)
    unit = int(unit) if unit.strip().isdigit() else 1
    points, readings, at = [], [], now()
    with socket.create_connection((host, port), timeout=TIMEOUT) as s:
        for n, item in enumerate(x for x in spec.split(",") if x.strip()):
            parts = item.strip().split(":")
            kind, reg = parts[0].lower(), int(parts[1])
            count = int(parts[2]) if len(parts) > 2 and parts[2] else 1
            scale = float(parts[3]) if len(parts) > 3 and parts[3] else 1.0
            fc = {"h": 3, "i": 4}[kind]                    # read holding registers, read input registers. Nothing else.
            s.sendall(struct.pack(">HHHBBHH", n + 1, 0, 6, unit, fc, reg, count))
            head = _recv(s, 9)
            tid, _, length, _, rfc, nbytes = struct.unpack(">HHHBBB", head)
            if rfc & 0x80:
                _recv(s, length - 3)
                raise IOError(f"the device refused register {reg} (Modbus exception)")
            data = _recv(s, nbytes)
            value = struct.unpack(">f", data[:4])[0] if count == 2 else struct.unpack(">H", data[:2])[0]
            address = f"{kind}:{reg}"
            points.append({"address": address, "name": f"{'Holding' if kind == 'h' else 'Input'} register {reg}", "unit": None, "writable": kind == "h"})
            readings.append({"address": address, "at": at, "value": round(value * scale, 4)})
    return points, readings


def _recv(s, n):
    buf = b""
    while len(buf) < n:
        chunk = s.recv(n - len(buf))
        if not chunk:
            raise IOError("the device closed the connection")
        buf += chunk
    return buf


def read_mqtt(conn):
    """MQTT 3.1.1, subscribe only. address: host[:port];topic-filter[,topic-filter]   Listens for a few seconds and keeps
    the last numeric message on each topic. A JSON message with a "value" field is read as that value."""
    target, _, topics = (conn.get("address") or "").partition(";")
    host, port = host_port(target, 1883)
    topics = [t.strip() for t in topics.split(",") if t.strip()] or ["#"]
    listen = float(os.environ.get("K12_MQTT_LISTEN", "8"))
    def field(b): return struct.pack(">H", len(b)) + b
    def packet(kind, body): return bytes([kind]) + _varint(len(body)) + body
    user, pw = os.environ.get("K12_MQTT_USER"), os.environ.get("K12_MQTT_PASS")
    flags = 0x02 | (0x80 if user else 0) | (0x40 if pw else 0)
    body = field(b"MQTT") + bytes([4, flags]) + struct.pack(">H", 60) + field(f"k12-energy-{os.getpid()}".encode())
    if user: body += field(user.encode())
    if pw: body += field(pw.encode())
    latest = {}
    with socket.create_connection((host, port), timeout=TIMEOUT) as s:
        s.sendall(packet(0x10, body))                                           # CONNECT
        if _recv(s, 4)[3] != 0:
            raise IOError("the broker refused the connection")
        s.sendall(packet(0x82, struct.pack(">H", 1) + b"".join(field(t.encode()) + b"\x00" for t in topics)))   # SUBSCRIBE, QoS 0
        end = time.time() + listen
        s.settimeout(0.5)
        while time.time() < end:
            try:
                first = s.recv(1)
            except socket.timeout:
                continue
            if not first:
                break
            s.settimeout(TIMEOUT)
            length, mult = 0, 1
            while True:
                b = _recv(s, 1)[0]; length += (b & 0x7F) * mult; mult *= 128
                if not b & 0x80: break
            data = _recv(s, length) if length else b""
            s.settimeout(0.5)
            if first[0] >> 4 != 3:                                               # only PUBLISH from the broker matters
                continue
            tl = struct.unpack(">H", data[:2])[0]
            topic, payload = data[2:2 + tl].decode("utf-8", "replace"), data[2 + tl + (2 if first[0] & 0x06 else 0):]
            value = _number(payload)
            if value is not None:
                latest[topic] = value
        s.settimeout(TIMEOUT)
        s.sendall(b"\xe0\x00")                                                   # DISCONNECT
    at = now()
    return ([{"address": t, "name": t, "unit": None, "writable": False} for t in latest], [{"address": t, "at": at, "value": v} for t, v in latest.items()])


def _varint(n):
    out = b""
    while True:
        b, n = n % 128, n // 128
        out += bytes([b | (0x80 if n else 0)])
        if not n: return out


def _number(payload):
    try:
        text = payload.decode().strip()
        if text.lower() in ("on", "true", "active"): return 1
        if text.lower() in ("off", "false", "inactive"): return 0
        v = json.loads(text)
        if isinstance(v, dict): v = v.get("value")
        if isinstance(v, bool): return int(v)
        return float(v) if isinstance(v, (int, float)) and math.isfinite(v) else None
    except Exception:
        return None


# BACnet/IP: Who-Is is not needed when the address is given, so this is ReadProperty and nothing else.
BAC_TYPES = {0: "analog-input", 1: "analog-output", 2: "analog-value", 3: "binary-input", 4: "binary-output", 5: "binary-value", 13: "multi-state-input", 14: "multi-state-output", 19: "multi-state-value"}
BAC_WRITABLE = {1, 2, 4, 5, 14, 19}                       # the controller would accept a write to these kinds. This program never sends one.
PROP_OBJECT_LIST, PROP_OBJECT_NAME, PROP_PRESENT_VALUE = 76, 77, 85


def read_bacnet(conn):
    """BACnet/IP. address: host[:port]/device-instance   Example: 10.20.0.5:47808/1201
    Reads the device's object list, then each analog, binary and multi-state object's name and present value."""
    target, _, inst = (conn.get("address") or "").partition("/")
    host, port = host_port(target, 47808)
    device = (8 << 22) | int(inst)
    limit = int(os.environ.get("K12_BACNET_MAX_OBJECTS", "500"))
    points, readings, at = [], [], now()
    with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as s:
        s.settimeout(TIMEOUT)
        invoke = [0]
        def read(obj, prop, index=None):
            invoke[0] = (invoke[0] + 1) % 256
            apdu = bytes([0x00, 0x05, invoke[0], 0x0C, 0x0C]) + struct.pack(">I", obj) + bytes([0x19, prop])       # confirmed request, ReadProperty (12)
            if index is not None:
                apdu += bytes([0x29, index]) if index < 256 else bytes([0x2A]) + struct.pack(">H", index)
            npdu = bytes([0x01, 0x04])
            s.sendto(bytes([0x81, 0x0A]) + struct.pack(">H", 4 + len(npdu) + len(apdu)) + npdu + apdu, (host, port))
            for _ in range(4):
                data, _addr = s.recvfrom(1500)
                body = _bac_apdu(data)
                if len(body) > 2 and body[1] == invoke[0] and body[0] >> 4 == 3:                                    # ComplexACK for this request
                    pos = 3 + 5 + 2                                                                             # service, object id, property
                    pos += 2 if body[pos] == 0x29 else 3 if body[pos] == 0x2A else 0                            # array index, if echoed
                    if body[pos] != 0x3E:
                        raise IOError("an answer this gateway cannot read")
                    return _bac_value(body[pos + 1:])
                if len(body) > 2 and body[1] == invoke[0] and body[0] >> 4 in (5, 6, 7):
                    raise IOError("the device refused the read")
            raise IOError("no answer from the device")
        count = int(read(device, PROP_OBJECT_LIST, 0))
        for i in range(1, min(count, limit) + 1):
            obj = int(read(device, PROP_OBJECT_LIST, i))
            kind, number = obj >> 22, obj & 0x3FFFFF
            if kind not in BAC_TYPES:
                continue
            address = f"{BAC_TYPES[kind]}:{number}"
            try:
                value, name = read(obj, PROP_PRESENT_VALUE), read(obj, PROP_OBJECT_NAME)
            except IOError:
                continue
            points.append({"address": address, "name": str(name)[:200], "unit": None, "writable": kind in BAC_WRITABLE})
            if isinstance(value, (int, float)) and math.isfinite(value):
                readings.append({"address": address, "at": at, "value": round(float(value), 4)})
    return points, readings


def _bac_apdu(data):
    """The APDU inside a BACnet/IP frame: past the 4-byte BVLC header and the NPDU, with or without routing fields."""
    control, pos = data[5], 6
    if control & 0x20: pos += 3 + data[pos + 2]                 # destination network, length, address
    if control & 0x08: pos += 3 + data[pos + 2]                 # source network, length, address
    if control & 0x20: pos += 1                                 # hop count
    return data[pos:]


def _bac_value(b):
    """One application-tagged value: real, double, unsigned, signed, enumerated, boolean, character string, object id."""
    tag, lvt = b[0] >> 4, b[0] & 0x07
    if tag == 1: return lvt                                 # boolean: the value is in the tag
    pos = 1
    if lvt == 5: lvt, pos = b[1], 2
    raw = b[pos:pos + lvt]
    if tag == 4: return struct.unpack(">f", raw)[0]
    if tag == 5: return struct.unpack(">d", raw)[0]
    if tag in (2, 9, 12): return int.from_bytes(raw, "big")
    if tag == 3: return int.from_bytes(raw, "big", signed=True)
    if tag == 7: return raw[1:].decode("utf-8", "replace")
    raise IOError("a value this gateway does not read")


ADAPTERS = {"simulator": read_simulator, "modbus_tcp": read_modbus, "mqtt": read_mqtt, "bacnet_ip": read_bacnet}


def read_connection(conn):
    """Read one connection. Never raises: a failure becomes the connection's status, in words a person can act on."""
    try:
        points, readings = ADAPTERS[conn["protocol"]](conn)
        for x in points + readings:
            x["connection"] = conn["id"]
        return {"id": conn["id"], "status": "Connected"}, points, readings
    except KeyError:
        return {"id": conn["id"], "status": "Error", "error": f"This gateway does not read {conn.get('protocol')}."}, [], []
    except (OSError, ValueError, struct.error, IndexError) as e:
        return {"id": conn["id"], "status": "Error", "error": f"{type(e).__name__}: {e}"[:300]}, [], []


# ---------------------------------------------------------------- K12 Stack
def call(method, path, body=None, cred=None):
    if not ENDPOINT:
        raise SystemExit("Set K12_ENERGY_ENDPOINT to the address shown beside the setup code.")
    req = urllib.request.Request(ENDPOINT + path, method=method, data=json.dumps(body).encode() if body is not None else None)
    req.add_header("Content-Type", "application/json")
    req.add_header("User-Agent", f"k12-energy-gateway/{VERSION}")
    if cred:
        req.add_header("Authorization", f"Gateway {cred['gateway_id']}.{cred['secret']}")
    try:
        with urllib.request.urlopen(req, timeout=120) as r:
            return json.loads(r.read() or b"{}")
    except urllib.error.HTTPError as e:
        try: msg = json.loads(e.read()).get("error")
        except Exception: msg = str(e)
        raise RuntimeError(f"K12 Stack said: {msg}")


def one_pass(cred, due):
    cfg = call("GET", "/config", cred=cred)
    statuses, points, readings, t = [], [], [], time.time()
    for conn in cfg.get("connections", []):
        if due.get(conn["id"], 0) > t:
            continue
        due[conn["id"]] = t + int(conn.get("poll_seconds") or 300)
        st, p, r = read_connection(conn)
        statuses.append(st); points += p; readings += r
        log(conn["name"], st["status"], st.get("error", f"{len(r)} readings"))
    if statuses:
        log("sent:", call("POST", "/report", {"connections": statuses, "points": points, "readings": readings}, cred))


def main():
    ap = argparse.ArgumentParser(description="K12 Stack energy gateway (read only)")
    ap.add_argument("--enroll"); ap.add_argument("--once", action="store_true"); ap.add_argument("--simulate", action="store_true")
    a = ap.parse_args()
    if a.simulate:
        print(json.dumps(read_connection({"id": "simulator", "protocol": "simulator"}), indent=1)); return
    if a.enroll:
        cred = call("POST", "/enroll", {"code": a.enroll, "version": VERSION, "host": platform.node()})
        os.makedirs(os.path.dirname(STATE) or ".", exist_ok=True)
        with open(os.open(STATE, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600), "w") as f:
            json.dump({"gateway_id": cred["gateway_id"], "secret": cred["secret"]}, f)
        log("Enrolled. The secret is saved in", STATE, "and is not shown again."); return
    try:
        with open(STATE) as f: cred = json.load(f)
    except OSError:
        raise SystemExit("Not enrolled yet. Run with --enroll and the setup code from Energy > Equipment.")
    due = {}
    while True:
        try: one_pass(cred, due)
        except (RuntimeError, OSError) as e: log("could not reach K12 Stack:", e)
        if a.once: return
        time.sleep(30)


if __name__ == "__main__":
    main()
