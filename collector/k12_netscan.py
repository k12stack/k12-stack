#!/usr/bin/env python3
"""K12 Stack network collector.

Runs inside the district. Finds devices on the ranges set in Network > Discover (ping, then SNMP and LLDP), and reports
what it found to K12 Stack. Nothing is added to the map until the network manager reviews it.

  First run:   K12_ENDPOINT=https://... k12_netscan.py --enroll ABCD-EFGH-JKLM   (the address and the one-time setup code
               from Network > Discover; both are remembered)
  Then:        k12_netscan.py                              (scans on the schedule set in K12 Stack; on Manual it only checks in)
               k12_netscan.py --once                       (one scan now, then exit)

SNMP credentials are read here, from the environment, and never leave this machine:
  SNMPv3 (recommended):  K12_SNMP_USER, K12_SNMP_AUTH_PROTO (SHA-256|SHA), K12_SNMP_AUTH_PASS, K12_SNMP_PRIV_PROTO (AES|AES-256), K12_SNMP_PRIV_PASS
  SNMPv2c:               K12_SNMP_COMMUNITY
The version set in Network > Discover decides which of the two is used.
Needs Python 3.9+ and the net-snmp tools (snmpget, snmpbulkwalk). Only outbound HTTPS to the K12 Stack endpoint.
"""
import argparse, concurrent.futures as cf, datetime as dt, ipaddress, json, os, platform, re, socket, stat, subprocess, sys, time, urllib.request, urllib.error

VERSION = "0.2.0"
ENDPOINT = os.environ.get("K12_ENDPOINT", "").rstrip("/")   # the district's own K12 Stack; the setup command carries it
FIRST_SERVER = "https://agdgpcvfdscmdfodtlsn.supabase.co/functions/v1/net-collector"  # only for a 0.1 collector already enrolled there
STATE = os.environ.get("K12_STATE", "/data/collector.json")
WORKERS = int(os.environ.get("K12_WORKERS", "64"))
TIMEOUT = float(os.environ.get("K12_SNMP_TIMEOUT", "1.5"))
EVERY = {"Hourly": 3600, "Daily": 86400, "Weekly": 604800}
CHECK_IN = 3600  # on Manual, how often it says it is here and asks whether the schedule changed

OID = {
    "sysDescr": "1.3.6.1.2.1.1.1.0", "sysObjectID": "1.3.6.1.2.1.1.2.0", "sysName": "1.3.6.1.2.1.1.5.0", "sysLocation": "1.3.6.1.2.1.1.6.0",
    "entModel": "1.3.6.1.2.1.47.1.1.1.1.13.1", "entSerial": "1.3.6.1.2.1.47.1.1.1.1.11.1", "entFirmware": "1.3.6.1.2.1.47.1.1.1.1.10.1", "entMfg": "1.3.6.1.2.1.47.1.1.1.1.12.1",
    "ifPhysAddress": "1.3.6.1.2.1.2.2.1.6",
    "lldpLocSysCapEnabled": "1.0.8802.1.1.2.1.3.6.0",
    "lldpRemChassisId": "1.0.8802.1.1.2.1.4.1.1.5", "lldpRemPortId": "1.0.8802.1.1.2.1.4.1.1.7", "lldpRemSysName": "1.0.8802.1.1.2.1.4.1.1.9",
    "lldpLocPortId": "1.0.8802.1.1.2.1.3.7.1.3",
    "upsIdentModel": "1.3.6.1.2.1.33.1.1.2.0", "upsEstimatedMinutesRemaining": "1.3.6.1.2.1.33.1.2.3.0", "upsEstimatedChargeRemaining": "1.3.6.1.2.1.33.1.2.4.0", "upsOutputPercentLoad": "1.3.6.1.2.1.33.1.4.4.1.5.1",
}


def log(*a):
    print(dt.datetime.now().strftime("%Y-%m-%d %H:%M:%S"), *a, flush=True)


def call(method, path, body=None, cred=None):
    req = urllib.request.Request(ENDPOINT + path, method=method, data=json.dumps(body).encode() if body is not None else None)
    req.add_header("Content-Type", "application/json")
    req.add_header("User-Agent", f"k12-netscan/{VERSION}")
    if cred:
        req.add_header("Authorization", f"Collector {cred['collector_id']}.{cred['secret']}")
    try:
        with urllib.request.urlopen(req, timeout=120) as r:
            return json.loads(r.read() or b"{}")
    except urllib.error.HTTPError as e:
        try:
            msg = json.loads(e.read()).get("error")
        except Exception:
            msg = str(e)
        raise SystemExit(f"K12 Stack said: {msg}")


def save_state(cred):
    os.makedirs(os.path.dirname(STATE) or ".", exist_ok=True)
    with open(STATE, "w") as f:
        json.dump(cred, f)
    os.chmod(STATE, stat.S_IRUSR | stat.S_IWUSR)  # the secret is readable by this user only


def load_state():
    try:
        with open(STATE) as f:
            return json.load(f)
    except FileNotFoundError:
        raise SystemExit("Not enrolled. Run once with --enroll and the setup code from Network > Discover.")


def snmp_args(version="v3"):
    """The credentials for the version chosen in K12 Stack. SNMPv2c sends its community in the clear, so it is never used
    because the v3 ones are missing."""
    if version != "v2c" and os.environ.get("K12_SNMP_USER"):
        a = ["-v3", "-u", os.environ["K12_SNMP_USER"], "-l", "authPriv" if os.environ.get("K12_SNMP_PRIV_PASS") else "authNoPriv",
             "-a", os.environ.get("K12_SNMP_AUTH_PROTO", "SHA-256"), "-A", os.environ.get("K12_SNMP_AUTH_PASS", "")]
        if os.environ.get("K12_SNMP_PRIV_PASS"):
            a += ["-x", os.environ.get("K12_SNMP_PRIV_PROTO", "AES"), "-X", os.environ["K12_SNMP_PRIV_PASS"]]
        return a
    if version == "v2c" and os.environ.get("K12_SNMP_COMMUNITY"):
        return ["-v2c", "-c", os.environ["K12_SNMP_COMMUNITY"]]
    return None


def snmp(cmd, ip, oids, args):
    try:
        out = subprocess.run([cmd, *args, "-t", str(TIMEOUT), "-r", "1", "-On", "-Oe", "-Oq", ip, *oids], capture_output=True, text=True, timeout=TIMEOUT * 4 + 20)
    except (subprocess.TimeoutExpired, FileNotFoundError):
        return {}
    res = {}
    for line in out.stdout.splitlines():
        if " " not in line:
            continue
        k, v = line.split(" ", 1)
        v = v.strip().strip('"')
        if v.startswith("No Such") or v.startswith("No more"):
            continue
        res[k.lstrip(".")] = v
    return res


def alive(ip):
    flag = "-n" if platform.system() == "Windows" else "-c"
    wait = ["-w", "1000"] if platform.system() == "Windows" else ["-W", "1"]
    try:
        return subprocess.run(["ping", flag, "1", *wait, ip], capture_output=True, timeout=4).returncode == 0
    except Exception:
        return False


def mac_of(hexstr):
    h = re.sub(r"[^0-9A-Fa-f]", "", hexstr or "")
    return h[:12].upper() if len(h) >= 12 and h[:12] != "000000000000" else None


def probe(ip, args):
    snmp_ok = bool(args)
    base = snmp("snmpget", ip, [OID[k] for k in ("sysDescr", "sysObjectID", "sysName", "sysLocation", "entModel", "entSerial", "entFirmware", "entMfg", "lldpLocSysCapEnabled", "upsIdentModel", "upsEstimatedMinutesRemaining", "upsEstimatedChargeRemaining", "upsOutputPercentLoad")], args) if snmp_ok else {}
    if not base and not alive(ip):
        return None
    d = {"ip": ip}
    if base:
        g = lambda k: base.get(OID[k])
        d.update({"descr": g("sysDescr"), "sysobjectid": g("sysObjectID"), "hostname": g("sysName"), "location": g("sysLocation"),
                  "model": g("entModel") or g("upsIdentModel"), "serial": g("entSerial"), "firmware": g("entFirmware"), "vendor": g("entMfg"),
                  "capabilities": g("lldpLocSysCapEnabled")})
        if g("upsEstimatedMinutesRemaining"):
            d["ups"] = {k: v for k, v in {"runtime_min": g("upsEstimatedMinutesRemaining"), "charge_pct": g("upsEstimatedChargeRemaining"),
                                          "load_pct": g("upsOutputPercentLoad")}.items() if v}
        macs = snmp("snmpbulkwalk", ip, [OID["ifPhysAddress"]], args)
        d["mac"] = next((m for m in (mac_of(v) for v in macs.values()) if m), None)
        # LLDP neighbors: who is on the other end of each port
        names = snmp("snmpbulkwalk", ip, [OID["lldpRemSysName"]], args)
        ports = snmp("snmpbulkwalk", ip, [OID["lldpRemPortId"]], args)
        chassis = snmp("snmpbulkwalk", ip, [OID["lldpRemChassisId"]], args)
        loc_ports = snmp("snmpbulkwalk", ip, [OID["lldpLocPortId"]], args)
        nbs = []
        for k, name in names.items():
            idx = k[len(OID["lldpRemSysName"]) + 1:]            # timeMark.localPortNum.remIndex
            parts = idx.split(".")
            local = loc_ports.get(f"{OID['lldpLocPortId']}.{parts[1]}") if len(parts) > 1 else None
            nbs.append({"remote_sysname": name, "remote_port": ports.get(f"{OID['lldpRemPortId']}.{idx}"),
                        "remote_mac": mac_of(chassis.get(f"{OID['lldpRemChassisId']}.{idx}")), "local_port": local})
        d["neighbors"] = nbs
    else:
        try:
            d["hostname"] = socket.gethostbyaddr(ip)[0].split(".")[0]
        except Exception:
            pass
    return {k: v for k, v in d.items() if v not in (None, "", [])}


def targets(cfg):
    skip = [ipaddress.ip_network(x, strict=False) for x in cfg.get("exclude") or []]
    for r in cfg.get("ranges") or []:
        net = ipaddress.ip_network(r, strict=False)
        if net.num_addresses > 65536:
            log(f"Skipping {r}: larger than a /16.")
            continue
        for ip in net.hosts():
            if not any(ip in s for s in skip):
                yield str(ip)


def scan(cred, cfg):
    if not cfg.get("ranges"):
        log("No ranges to scan yet. Add them in Network > Discover.")
        return
    version = cfg.get("snmp_version") or "v3"
    args = snmp_args(version)
    if not args:
        log(f"No SNMP{version} credentials set here; finding devices by ping only (no models, serials or uplinks).")
    ips = list(targets(cfg))
    started = dt.datetime.now(dt.timezone.utc).isoformat()
    log(f"Scanning {len(ips)} addresses in {len(cfg['ranges'])} ranges with {WORKERS} workers.")
    found = []
    with cf.ThreadPoolExecutor(max_workers=WORKERS) as ex:
        for d in ex.map(lambda ip: probe(ip, args), ips):
            if d:
                found.append(d)
    log(f"Found {len(found)} devices. Reporting.")
    r = call("POST", "/report", {"version": VERSION, "run": {"started_at": started, "finished_at": dt.datetime.now(dt.timezone.utc).isoformat(), "hosts_scanned": len(ips)}, "devices": found}, cred)
    log(f"K12 Stack: {r.get('new', 0)} new, {r.get('changed', 0)} changed, {r.get('missing', 0)} missing. Review them in Network > Discover.")


def main():
    p = argparse.ArgumentParser(description="K12 Stack network collector")
    p.add_argument("--enroll", metavar="CODE", help="the one-time setup code from Network > Discover")
    p.add_argument("--once", action="store_true", help="scan once and exit")
    a = p.parse_args()
    global ENDPOINT
    if a.enroll or os.environ.get("K12_ENROLL") and not os.path.exists(STATE):
        if not ENDPOINT:
            raise SystemExit("Set K12_ENDPOINT to your K12 Stack address. The command in Network > Discover has it.")
        r = call("POST", "/enroll", {"code": a.enroll or os.environ["K12_ENROLL"], "version": VERSION, "host": f"{socket.gethostname()} ({platform.system()})"})
        save_state({"collector_id": r["collector_id"], "secret": r["secret"], "endpoint": ENDPOINT})
        log(f"Enrolled. Saved the collector's credential to {STATE}.")
        if a.enroll and not a.once:
            return
    cred = load_state()
    ENDPOINT = ENDPOINT or cred.get("endpoint") or FIRST_SERVER
    while True:
        cfg = call("GET", "/config", cred=cred)
        # Manual means a person starts each scan. It stays running, so a container that restarts itself doesn't scan over and over.
        if cfg.get("schedule") == "Manual" and not a.once:
            log("On Manual. Run it with --once to scan now.")
            time.sleep(CHECK_IN)
            continue
        scan(cred, cfg)
        if a.once:
            return
        wait = EVERY.get(cfg.get("schedule"), 86400)
        log(f"Next scan in {wait // 3600} hours.")
        time.sleep(wait)


if __name__ == "__main__":
    main()
