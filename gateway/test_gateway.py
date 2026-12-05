#!/usr/bin/env python3
"""Tests for the energy gateway, against small local test servers. Run: python3 gateway/test_gateway.py
The BACnet test device here is written from the same reading of the standard as the adapter, so it proves the adapter
is consistent with itself, not that it works with a real controller."""
import inspect, os, re, socket, struct, sys, threading, unittest
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
os.environ["K12_MQTT_LISTEN"] = "1.5"
import k12_energy_gateway as g


def serve_tcp(handler):
    srv = socket.socket(); srv.bind(("127.0.0.1", 0)); srv.listen(1)
    def run():
        c, _ = srv.accept()
        try: handler(c)
        finally: c.close(); srv.close()
    threading.Thread(target=run, daemon=True).start()
    return srv.getsockname()[1]


class Gateway(unittest.TestCase):
    def test_simulator(self):
        st, points, readings = g.read_connection({"id": "c1", "protocol": "simulator"})
        self.assertEqual(st["status"], "Connected")
        self.assertEqual(len(points), 7); self.assertEqual(len(readings), 7)
        self.assertTrue(all(p["name"].startswith("Simulated") and not p["writable"] and p["connection"] == "c1" for p in points))

    def test_modbus_reads_registers(self):
        seen = []
        def device(c):
            regs = {("i", 0): struct.pack(">H", 725), ("h", 100): struct.pack(">H", 1), ("i", 30): struct.pack(">f", 41.5)}
            for _ in range(3):
                tid, _, _, unit, fc, reg, count = struct.unpack(">HHHBBHH", g._recv(c, 12))
                seen.append(fc)
                data = regs[("h" if fc == 3 else "i", reg)]
                c.sendall(struct.pack(">HHHBBB", tid, 0, 3 + len(data), unit, fc, len(data)) + data)
        port = serve_tcp(device)
        st, points, readings = g.read_connection({"id": "c2", "protocol": "modbus_tcp", "address": f"127.0.0.1:{port}/1;i:0:1:0.1,h:100,i:30:2"})
        self.assertEqual(st["status"], "Connected", st)
        self.assertEqual([r["value"] for r in readings], [72.5, 1, 41.5])
        self.assertEqual(set(seen), {3, 4}, "only the two read function codes were sent")

    def test_modbus_refusal_and_unreachable(self):
        def device(c):
            tid, *_ = struct.unpack(">HHHBBHH", g._recv(c, 12))
            c.sendall(struct.pack(">HHHBBB", tid, 0, 3, 1, 0x84, 2))
        port = serve_tcp(device)
        st, _, readings = g.read_connection({"id": "c3", "protocol": "modbus_tcp", "address": f"127.0.0.1:{port};i:5"})
        self.assertEqual(st["status"], "Error"); self.assertIn("refused register 5", st["error"]); self.assertEqual(readings, [])
        st, _, _ = g.read_connection({"id": "c4", "protocol": "modbus_tcp", "address": "127.0.0.1:1;i:0"})
        self.assertEqual(st["status"], "Error")

    def test_mqtt_subscribes_and_never_publishes(self):
        kinds = []
        def broker(c):
            def packet():
                first = g._recv(c, 1)[0]; length, mult = 0, 1
                while True:
                    b = g._recv(c, 1)[0]; length += (b & 0x7F) * mult; mult *= 128
                    if not b & 0x80: break
                return first >> 4, g._recv(c, length) if length else b""
            k, _ = packet(); kinds.append(k); c.sendall(b"\x20\x02\x00\x00")                     # CONNACK
            k, _ = packet(); kinds.append(k); c.sendall(b"\x90\x03\x00\x01\x00")                 # SUBACK
            for topic, payload in (("bldg/rtu1/kw", b"8.25"), ("bldg/rtu1/run", b"on"), ("bldg/rtu1/zone", b'{"value": 71.4}'), ("bldg/rtu1/note", b"hello")):
                t = topic.encode(); body = struct.pack(">H", len(t)) + t + payload
                c.sendall(bytes([0x30]) + g._varint(len(body)) + body)
            try:
                while True:
                    k, _ = packet(); kinds.append(k)
            except IOError:
                pass
        port = serve_tcp(broker)
        st, points, readings = g.read_connection({"id": "c5", "protocol": "mqtt", "address": f"127.0.0.1:{port};bldg/#"})
        self.assertEqual(st["status"], "Connected", st)
        self.assertEqual({r["address"]: r["value"] for r in readings}, {"bldg/rtu1/kw": 8.25, "bldg/rtu1/run": 1, "bldg/rtu1/zone": 71.4})
        import time; time.sleep(0.2)
        self.assertNotIn(3, kinds, "the gateway never sent a PUBLISH"); self.assertEqual(kinds[:2], [1, 8])

    def test_bacnet_reads_objects(self):
        objects = [(0 << 22) | 1, (5 << 22) | 1, (2 << 22) | 7, (10 << 22) | 3]             # an analog input, a binary value, an analog value, and a file (skipped)
        values = {objects[0]: bytes([0x44]) + struct.pack(">f", 71.5), objects[1]: bytes([0x91, 1]), objects[2]: bytes([0x44]) + struct.pack(">f", 72.0)}
        names = {objects[0]: "RTU-3 Zone Temp", objects[1]: "RTU-3 Fan Status", objects[2]: "RTU-3 Zone SP"}
        services = []
        srv = socket.socket(socket.AF_INET, socket.SOCK_DGRAM); srv.bind(("127.0.0.1", 0)); srv.settimeout(5)
        def device():
            try:
                while True:
                    data, addr = srv.recvfrom(1500)
                    apdu = data[6:]; services.append(apdu[3])
                    obj = struct.unpack(">I", apdu[5:9])[0]; prop = apdu[10]; idx = apdu[12] if len(apdu) > 11 else None
                    if prop == 76: val = bytes([0x21, len(objects)]) if idx == 0 else bytes([0xC4]) + struct.pack(">I", objects[idx - 1])
                    elif prop == 77: nm = names[obj].encode(); val = bytes([0x75, len(nm) + 1, 0]) + nm
                    else: val = values[obj]
                    ack = bytes([0x30, apdu[2], 0x0C, 0x0C]) + apdu[5:9] + bytes([0x19, prop]) + (bytes([0x29, idx]) if idx is not None else b"") + b"\x3e" + val + b"\x3f"
                    srv.sendto(bytes([0x81, 0x0A]) + struct.pack(">H", 6 + len(ack)) + bytes([0x01, 0x00]) + ack, addr)
            except OSError:
                pass
        threading.Thread(target=device, daemon=True).start()
        st, points, readings = g.read_connection({"id": "c6", "protocol": "bacnet_ip", "address": f"127.0.0.1:{srv.getsockname()[1]}/1201"})
        srv.close()
        self.assertEqual(st["status"], "Connected", st)
        self.assertEqual({p["address"]: p["name"] for p in points}, {"analog-input:1": "RTU-3 Zone Temp", "binary-value:1": "RTU-3 Fan Status", "analog-value:7": "RTU-3 Zone SP"})
        self.assertEqual({r["address"]: r["value"] for r in readings}, {"analog-input:1": 71.5, "binary-value:1": 1.0, "analog-value:7": 72.0})
        self.assertEqual({p["address"]: p["writable"] for p in points}["analog-input:1"], False)
        self.assertEqual(set(services), {0x0C}, "only ReadProperty was sent")

    def test_unknown_protocol_is_an_error_in_words(self):
        st, _, _ = g.read_connection({"id": "c7", "protocol": "opc_ua"})
        self.assertEqual(st, {"id": "c7", "status": "Error", "error": "This gateway does not read opc_ua."})

    def test_there_is_no_write_path(self):
        # What each adapter sends is checked on the wire above: Modbus function codes 3 and 4 only, BACnet ReadProperty
        # only, no MQTT PUBLISH. Here: there are four adapters, and none takes a value to send.
        self.assertEqual(sorted(g.ADAPTERS), ["bacnet_ip", "modbus_tcp", "mqtt", "simulator"])
        for fn in g.ADAPTERS.values():
            self.assertEqual(list(inspect.signature(fn).parameters), ["conn"])
        self.assertFalse([n for n in dir(g) if re.search(r"write|command|set_?point|publish", n, re.I)])


if __name__ == "__main__":
    unittest.main(verbosity=1)
