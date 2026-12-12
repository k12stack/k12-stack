# K12 Stack energy gateway

A small program that runs **inside the district**, reads building equipment, and sends what it reads to K12 Stack. It
makes outbound HTTPS calls only. Nothing in the cloud reaches into a building.

## It cannot change anything in a building
This is by construction, not by a setting:
- **Modbus TCP**: only function codes 3 and 4 (read registers) exist in the code.
- **BACnet/IP**: only ReadProperty exists. There is no WriteProperty.
- **MQTT**: it subscribes. It never publishes.
- K12 Stack sends it a list of connections to read. Replies to a report are counts. The database has no column that
  could hold a value to send (`stacks/energy/tests/gateway.test.sql` checks this).

Put it on a network segment that can reach the controllers, and give the controllers' own firewall or BACnet router a
read-only posture as well. Defence in depth is the district's and its controls contractor's call.

## Set up
1. In K12 Stack, Energy › Equipment › **Add a gateway**. You get a one-time code, good for one hour.
2. `docker build -t k12-energy-gateway gateway/`
3. `docker run -v k12energy:/data -e K12_ENERGY_ENDPOINT=<address shown with the code> k12-energy-gateway --enroll ABCD-EFGH-JKLM`
4. `docker run -d --restart unless-stopped -v k12energy:/data -e K12_ENERGY_ENDPOINT=<address> k12-energy-gateway`
5. Back in K12 Stack, add a connection for each controller or broker. The points it finds appear, unmapped, for a
   person to say what each one is.

## Connection addresses
| Protocol | Address | Example |
|---|---|---|
| BACnet/IP | `host[:port]/device-instance` | `10.20.0.5:47808/1201` |
| Modbus TCP | `host[:port][/unit];kind:register[:count[:scale]],...` (`h` holding, `i` input; a count of 2 is a 32-bit float) | `10.20.0.9:502/1;i:0:1:0.1,h:100,i:30:2` |
| MQTT | `host[:port];topic-filter[,topic-filter]` | `10.20.0.12:1883;bldg/#` |
| Simulator | none | |

Passwords never go in an address (K12 Stack refuses one that looks like it carries a password). An MQTT broker's user
and password are read from `K12_MQTT_USER` and `K12_MQTT_PASS` on the gateway and are never sent to K12 Stack.

## What has and has not been proven
- **Tested** (`python3 gateway/test_gateway.py`): the simulator; Modbus TCP and MQTT against local test servers,
  including what is sent on the wire; refusals and unreachable devices.
- **Not yet proven on real equipment**: the BACnet/IP adapter is tested against a test device written from the same
  reading of the standard, which shows the adapter is consistent with itself. It has not been run against a real
  controller. It does not yet handle segmented answers, BBMD foreign-device registration, or MS/TP (use the building's
  BACnet router). Prove it at the pilot before relying on it.
- **Not built**: Modbus RTU and BACnet MS/TP over serial, OPC UA, vendor cloud APIs, TLS to an MQTT broker.

## The simulator
`--simulate` prints one pass of a pretend rooftop unit. A connection whose protocol is `simulator` is labelled
"Sample data" on every K12 Stack screen, in every district. It is for training and demos, never a stand-in for a
building.
