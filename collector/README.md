# K12 Stack network collector

A small program that runs inside your district network. It finds devices on the ranges you set in
**Information Technology › Network › Discover**, and reports what it found. Nothing is added to the map until the
network manager reviews it.

## What it does

1. **Ping sweep** of each range (up to a /16 per range).
2. **SNMP** for the devices that answer: name, description, model, serial, firmware, manufacturer (ENTITY-MIB),
   and runtime, charge and load for UPS units (UPS-MIB).
3. **LLDP** (IEEE 802.1AB) neighbor tables, read over SNMP, so each device comes with the switch and port it hangs off.
4. **One report** to K12 Stack over HTTPS. K12 Stack matches devices to the map by MAC, name or IP and shows what is
   new, what changed and what didn't answer. The report holds names, addresses, MAC addresses, models, serial numbers,
   firmware and neighbors.

It finds and lists devices. It does not watch them: nothing here tells K12 Stack that a device went down between scans.

## Security

- **One-time setup code.** You create it in Network › Discover. It works once and expires in an hour. K12 Stack stores
  only its hash.
- **The collector's credential** is created when it enrolls, shown to the collector once, and stored here in
  `/data/collector.json`, readable only by the collector's user. K12 Stack stores only its hash. Revoke it any time in
  Network › Discover.
- **Your SNMP credentials never leave this machine.** They are read from the environment and used only to talk to your
  devices. Use SNMPv3 with authentication and privacy where your devices support it.
- **Outbound HTTPS only**, to the K12 Stack endpoint. Nothing connects in.

## Run it with Docker

On a small VM or server that can reach your device management networks:

```sh
# 1. Enroll (once), with the address and setup code from Network › Discover (the command there has both filled in)
docker run --rm -v k12-collector:/data -e K12_ENDPOINT=https://YOUR-K12-STACK/functions/v1/net-collector \
  ghcr.io/k12stack/netscan --enroll ABCD-EFGH-JKLM

# 2. Run it, with your SNMPv3 credentials
docker run -d --name k12-collector --restart unless-stopped -v k12-collector:/data \
  -e K12_SNMP_USER=k12stack -e K12_SNMP_AUTH_PROTO=SHA-256 -e K12_SNMP_AUTH_PASS='…' \
  -e K12_SNMP_PRIV_PROTO=AES -e K12_SNMP_PRIV_PASS='…' \
  ghcr.io/k12stack/netscan
```

The image is public and is rebuilt automatically whenever this folder changes, for Intel/AMD and ARM (Raspberry Pi) servers. It holds no credentials: a collector does nothing until it is enrolled with a one-time code from your district's Network page. To build it yourself instead: `docker build -t ghcr.io/k12stack/netscan .`

With **How often** set to Manual, the collector stays running, checks in every hour and scans only when someone starts it:
`docker exec k12-collector python3 /app/k12_netscan.py --once`.

## Run it without Docker

Python 3.9 or later and the net-snmp tools (`apt install snmp`, `dnf install net-snmp-utils`, or `brew install net-snmp`):

```sh
K12_ENDPOINT=https://YOUR-K12-STACK/functions/v1/net-collector K12_STATE=./collector.json python3 k12_netscan.py --enroll ABCD-EFGH-JKLM
K12_STATE=./collector.json K12_SNMP_USER=… K12_SNMP_AUTH_PASS=… K12_SNMP_PRIV_PASS=… python3 k12_netscan.py
```

## Settings

| Variable | What it is | Default |
| --- | --- | --- |
| `K12_ENDPOINT` | your K12 Stack address, ending in `/functions/v1/net-collector`; remembered after enrolling | none |
| `K12_SNMP_USER`, `K12_SNMP_AUTH_PROTO`, `K12_SNMP_AUTH_PASS`, `K12_SNMP_PRIV_PROTO`, `K12_SNMP_PRIV_PASS` | SNMPv3 | SHA-256 / AES |
| `K12_SNMP_COMMUNITY` | SNMPv2c community, used only when Network › Discover is set to SNMPv2c | none |
| `K12_WORKERS` | addresses probed at once | 64 |
| `K12_SNMP_TIMEOUT` | seconds per SNMP request | 1.5 |
| `K12_STATE` | where the collector's credential is kept | `/data/collector.json` |

The ranges, exclusions and schedule come from K12 Stack, so you change them there, not here.

## On your devices

- Allow SNMP from the collector's address only (an ACL), and enable LLDP on switches so uplinks are found.
- A read-only SNMPv3 user is enough. The collector never writes to a device.
