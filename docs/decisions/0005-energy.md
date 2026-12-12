# Decision 0005: the Energy Management Stack

2026-12-05. Defaults taken so the build could start; the open items are the owner's.

## Taken
- **D1. Monitor and recommend; no equipment control.** The directive allows gated control. This build has no write path
  to a building automation system at all. A recommendation becomes a work order or a schedule request a person
  carries out. Control can be revisited after a pilot district's own controls contractor and insurer have a say.
- **D2. The authority model does not change.** The Energy Agent (phase 5) is a staff record that drafts. It never
  approves, pays, or submits a requisition on its own. No one approves their own work, and that includes it.
- **D3. Open protocols first.** BACnet/IP, Modbus TCP and MQTT through an on-site gateway the district runs. Vendor
  cloud APIs are adapters added per district, not the base.
- **D4. Rules and statistics find anomalies; a language model explains them.** Never the other way round.
- **D5. Sample data is labelled at the source.** `meters.source = 'simulated'` drives every label.
- **D6. No paid dependencies.** Charts are drawn in the app.
- **D7. Phase 1 knows weekends, not holidays.** The school calendar is Student Records' data. It reaches Energy by event
  in phase 6, not by reading another stack's table.

## Open, for the owner
- **E1.** Which office holds the stack by default. The catalog proposes the COO; the district's org chart decides.
- **E2.** Smart Meter Texas and other utility feeds need the district's own agreement with the utility. Which first?
- **E3.** Which model provider a pilot district may send energy data to, if any, and whether a local model is required.
- **E4.** ENERGY STAR Portfolio Manager: the district's account, or a K12 Stack account that districts share data with?
- **E5.** Cross-district benchmarking: opt-in and anonymised only, or not at all for now?

## Not decided here
Emissions factors, tariff rules, rebate programs and any statute on school energy reporting. None is in the code.
Each is district-entered or cited when its phase is built, or says "Pause and confirm".
