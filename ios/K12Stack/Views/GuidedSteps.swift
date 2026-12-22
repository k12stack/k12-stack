import K12StackCore
import SwiftUI

/// Who is on first, under an answer that walks a process (Capital 0249): for each thing, the step it is on, who may
/// take it, what comes next and how long it has waited. When the step is the person's own, Decide opens the decision
/// card. When it is someone else's, Nudge asks them, after the person confirms; the ask goes on that person's K12
/// Stack list and phone, never by email. The server works out every owner; the phone only shows them.
struct GuidedStepsView: View {
    @Environment(AppModel.self) private var model
    let steps: [GuidedStep]

    @State private var asking: GuidedStep?
    @State private var working: String?
    @State private var said: [String: String] = [:]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(Array(steps.prefix(8).enumerated()), id: \.element.id) { index, step in
                row(step)
                    .stripe(index)
            }
            if steps.count > 8 {
                Text("\(steps.count - 8) more are paid up or waiting.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .pane()
        .confirmationDialog(asking.map { "Ask about \($0.title)?" } ?? "", isPresented: isAsking, titleVisibility: .visible,
                            presenting: asking) { step in
            Button("Nudge") { Task { await nudge(step) } }
            Button("Not now", role: .cancel) {}
        } message: { step in
            Text(step.nudgeQuestion)
        }
    }

    private var isAsking: Binding<Bool> {
        Binding(get: { asking != nil }, set: { if !$0 { asking = nil } })
    }

    @ViewBuilder private func row(_ step: GuidedStep) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Image(systemName: step.isDone ? "checkmark.circle.fill" : (step.mine ? "person.fill" : Tone.symbol(step.tone)))
                    .foregroundStyle(step.isDone ? .green : (step.mine ? Color.accentColor : Tone.color(step.tone)))
                    .accessibilityHidden(true)
                Text(step.title)
                    .font(.subheadline.weight(.semibold))
            }
            Text(step.step)
                .fixedSize(horizontal: false, vertical: true)
            if !step.who.isEmpty {
                Text(step.mine ? "This step is yours." : "Waiting on \(step.who).")
                    .font(.footnote)
            }
            if !step.since.isEmpty {
                Text(step.since)
                    .font(.footnote)
                    .foregroundStyle(step.tone == "bad" ? Color.red : Color.secondary)
            }
            if !step.next.isEmpty {
                Text(step.next)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            if let words = said[step.id] {
                Label(words, systemImage: "paperplane.fill")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            HStack(spacing: 12) {
                if let item = step.decide {
                    switch ToDoReview.action(for: item) {
                    case let .payApp(cc):
                        NavigationLink(value: Route.payApp(cc)) {
                            Text("Upload it")
                        }
                        .buttonStyle(.borderedProminent)
                    case let .release(run):
                        NavigationLink(value: Route.release(run)) {
                            Text("Release")
                        }
                        .buttonStyle(.borderedProminent)
                    case let .inspection(vehicle, kind):
                        NavigationLink(value: Route.inspection(vehicle, kind)) {
                            Text("Start it")
                        }
                        .buttonStyle(.borderedProminent)
                    case let .ticket(id):
                        NavigationLink(value: Route.ticket(id)) {
                            Text("Open it")
                        }
                        .buttonStyle(.borderedProminent)
                    case let .coding(id):
                        NavigationLink(value: Route.coding(id)) {
                            Text("Open it")
                        }
                        .buttonStyle(.borderedProminent)
                    case let .invoiceException(id):
                        NavigationLink(value: Route.invoiceException(id)) {
                            Text("Open it")
                        }
                        .buttonStyle(.borderedProminent)
                    case let .planningReview(objective, window):
                        NavigationLink(value: Route.planningReview(objective, window)) {
                            Text("Write it")
                        }
                        .buttonStyle(.borderedProminent)
                    case let .federalEvidence(id):
                        NavigationLink(value: Route.federalEvidence(id)) {
                            Text("File it")
                        }
                        .buttonStyle(.borderedProminent)
                    case let .tripSchedule(id):
                        NavigationLink(value: Route.tripSchedule(id)) {
                            Text("Seat it")
                        }
                        .buttonStyle(.borderedProminent)
                    case let .busIncident(id):
                        NavigationLink(value: Route.busIncident(id)) {
                            Text("Open it")
                        }
                        .buttonStyle(.borderedProminent)
                    case let .elevate(place):
                        NavigationLink(value: Route.elevate(place, item: item)) {
                            Text("Open it")
                        }
                        .buttonStyle(.borderedProminent)
                    case let .doorWalk(campus):
                        NavigationLink(value: Route.safetyDoors(campus)) {
                            Text("Walk it")
                        }
                        .buttonStyle(.borderedProminent)
                    case let .recheck(id):
                        NavigationLink(value: Route.safetyReport(id)) {
                            Text("Re-check it")
                        }
                        .buttonStyle(.borderedProminent)
                    case let .cleanliness(location):
                        NavigationLink(value: Route.cleanlinessInspect(location)) {
                            Text("Inspect it")
                        }
                        .buttonStyle(.borderedProminent)
                    case let .contract(id, fix):
                        NavigationLink(value: fix ? Route.contractFix(id) : Route.contractReview(id)) {
                            Text(fix ? "Fix it" : "Read it")
                        }
                        .buttonStyle(.borderedProminent)
                    default:
                        NavigationLink(value: Route.decide(item)) {
                            Text("Decide")
                        }
                        .buttonStyle(.borderedProminent)
                    }
                }
                if step.nudge != nil, said[step.id] == nil {
                    Button {
                        asking = step
                    } label: {
                        if working == step.id { ProgressView() } else { Text("Nudge") }
                    }
                    .buttonStyle(.bordered)
                    .disabled(working != nil)
                    .accessibilityHint("Asks \(step.who) to take this step. It goes on their K12 Stack list and phone.")
                }
            }
            .font(.footnote)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
    }

    private func nudge(_ step: GuidedStep) async {
        working = step.id
        defer { working = nil }
        said[step.id] = await model.nudge(step)
    }
}
