import K12StackCore
import SwiftUI

/// A driver's pre-trip or post-trip inspection of their bus, on the phone (Transportation 0244). The checklist is the
/// district's own; each item is passed or failed, a failed item says what is wrong, and critical items are marked.
/// The district checks it all again when it is sent. A failed critical item takes the bus out of service there, and
/// Work Order opens the repair. The screen says which bus and which inspection before anything is sent.
struct BusInspectionView: View {
    let vehicle: String?
    let kind: Inspection.Kind?
    @Environment(AppModel.self) private var model
    @State private var bus: MyBus?
    @State private var form: Inspection?
    @State private var sending = false
    @State private var result: UploadResult?
    @FocusState private var noteFor: String?

    var body: some View {
        List {
            GlassRows {
                if let result { UploadOutcome(result: result) }
                if let bus, bus.allowed { BusRunsSection(runs: bus.runs) }
                if result?.allowed != true { content }
            }
        }
        .glassList()
        .navigationTitle(form?.kind.title ?? String(localized: "Bus inspection"))
        .navigationBarTitleDisplayMode(.inline)
        .task { if bus == nil { await load() } }
    }

    private var chosen: MyBus.Bus? {
        guard let bus else { return nil }
        if let vehicle { return bus.bus(vehicle) }
        return bus.buses.first { $0.nextKind != nil } ?? bus.buses.first
    }

    @ViewBuilder private var content: some View {
        if bus == nil {
            Section { ProgressView() }
        } else if let bus, !bus.allowed {
            Section { Label(bus.reason ?? String(localized: "K12 Stack did not open your bus."), systemImage: "lock") }
        } else if let chosen, let form {
            header(chosen, form)
            ForEach(form.items) { item in itemRow(item) }
            Section {
                LabeledContent("Odometer") {
                    TextField(chosen.odometer.map { "\($0)" } ?? "Miles", text: binding(\.odometer))
                        .keyboardType(.numberPad)
                        .multilineTextAlignment(.trailing)
                }
                TextField("Anything else the office should know", text: binding(\.note), axis: .vertical)
            } footer: {
                Text("The odometer is optional. It can't be less than the last reading.")
            }
            Section {
                Button {
                    Task { await send(chosen, form) }
                } label: {
                    HStack {
                        Text(form.failedCritical ? "Record it: the bus failed a critical item" : "Record the \(form.kind.title.lowercased())")
                        Spacer()
                        if sending { ProgressView() }
                    }
                }
                .disabled(form.problem != nil || sending)
            } footer: {
                if let problem = form.problem {
                    Text(problem)
                } else if form.failedCritical {
                    Text("Bus \(chosen.number) goes out of service when you record it, and a repair opens. Don't drive it.")
                        .foregroundStyle(.red)
                } else if !form.failed.isEmpty {
                    Text("A repair opens for what failed. The Transportation office sees it.")
                }
            }
        } else if let chosen {
            Section {
                Label("Today's pre-trip and post-trip of bus \(chosen.number) are both recorded.", systemImage: "checkmark.seal.fill")
                    .foregroundStyle(.green)
            }
        } else {
            Section {
                Label(bus?.isDriver == false && bus?.runs.isEmpty == false
                    ? String(localized: "You are the aide on the runs above. The driver inspects the bus.")
                    : String(localized: "You have no bus to inspect today."), systemImage: "bus")
            } footer: {
                Text(bus?.schoolDay == false ? "Today isn't a school day." : "The Transportation office assigns buses to routes.")
            }
        }
    }

    @ViewBuilder private func header(_ bus: MyBus.Bus, _ form: Inspection) -> some View {
        Section {
            LabeledContent("Bus", value: bus.number)
            if !bus.routeName.isEmpty { LabeledContent("Route", value: bus.routeName) }
            if bus.covering { Label("You are covering this route today.", systemImage: "arrow.triangle.swap") }
            if !bus.inService {
                Label("Bus \(bus.number) is \(bus.status.lowercased()).", systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
            }
            if form.kind == .postTrip {
                Label("Walk to the back of the bus before you answer.", systemImage: "figure.walk")
            }
        } footer: {
            Text("Pass or fail each item. Items marked Critical take the bus out of service when they fail.")
        }
    }

    @ViewBuilder private func itemRow(_ item: MyBus.Item) -> some View {
        let answer = form?.answers[item.id] ?? Inspection.Answer()
        Section {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .firstTextBaseline) {
                    Text(item.label)
                    Spacer()
                    if item.critical {
                        Text("Critical")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.red)
                    }
                }
                Picker(item.label, selection: Binding(
                    get: { answer.ok },
                    set: { ok in form?.answers[item.id]?.ok = ok; if ok == false { noteFor = item.id } }
                )) {
                    Text("Pass").tag(Optional(true))
                    Text("Fail").tag(Optional(false))
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                if answer.ok == false {
                    TextField("What's wrong", text: Binding(
                        get: { form?.answers[item.id]?.note ?? "" },
                        set: { form?.answers[item.id]?.note = $0 }
                    ), axis: .vertical)
                    .focused($noteFor, equals: item.id)
                }
            }
            .accessibilityElement(children: .contain)
        }
    }

    private func binding(_ path: WritableKeyPath<Inspection, String>) -> Binding<String> {
        Binding(get: { form?[keyPath: path] ?? "" }, set: { form?[keyPath: path] = $0 })
    }

    private func load() async {
        let found = await model.myBus()
        bus = found
        guard let chosen, let next = kind ?? chosen.nextKind, chosen.done[next.rawValue] == nil else { return }
        form = Inspection(vehicle: chosen.vehicle, kind: next, items: found.checklist[next] ?? [])
    }

    private func send(_ bus: MyBus.Bus, _ form: Inspection) async {
        sending = true
        defer { sending = false }
        result = await model.submitInspection(form, bus: bus.number)
        if result?.allowed == true {
            UINotificationFeedbackGenerator().notificationOccurred(form.failed.isEmpty ? .success : .warning)
        }
    }
}
