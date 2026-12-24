import K12StackCore
import SwiftUI

// Start your district, in the demo (0500): a visitor names a practice district, says what they want to do first, and
// sets it up with made-up rows. It is theirs alone and is deleted at 3 AM Central.

/// The quiet way in on the demo's list of people.
struct StartDistrictLink: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        NavigationLink {
            StartDistrictView()
                .environment(model)
        } label: {
            Label("Start your district", systemImage: "building.2")
        }
    }
}

struct StartDistrictView: View {
    @Environment(AppModel.self) private var model
    @State private var chosen: Set<String> = []
    @State private var name = ""
    @State private var working = false
    @State private var problem: String?

    private var args: JSONValue? { SetupWant.startArgs(name: name, apps: chosen) }

    var body: some View {
        Form {
            GlassRows {
                if let until = LocalSettings.practiceUntil {
                    Section {
                        Button("Go back to your practice district") { Task { await go { await model.resumePractice() } } }
                            .disabled(working)
                    } footer: {
                        Text("It is deleted on \(until.formatted(date: .abbreviated, time: .omitted)). Starting another one deletes it now.")
                    }
                }
                Section {
                    ForEach(SetupWant.all) { want in
                        Button {
                            if chosen.remove(want.app) == nil { chosen.insert(want.app) }
                        } label: {
                            HStack(alignment: .firstTextBaseline, spacing: 12) {
                                Image(systemName: chosen.contains(want.app) ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(chosen.contains(want.app) ? Color.accentColor : Color.secondary)
                                    .accessibilityHidden(true)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(LocalizedStringKey(want.want)).foregroundStyle(Color.primary)
                                    Text(verbatim: want.stack).font(.footnote).foregroundStyle(.secondary)
                                }
                                .multilineTextAlignment(.leading)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityElement(children: .combine)
                        .accessibilityAddTraits(chosen.contains(want.app) ? [.isButton, .isSelected] : .isButton)
                    }
                } header: {
                    Text("What do you want to do first?")
                } footer: {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Pick one or a few. You can add the rest later.")
                        if chosen.contains("business_office") {
                            Text("Business and Finance needs your CFO, who alone changes the finance settings. You name them on the next screen, and it turns on then.")
                        }
                    }
                }
                Section {
                    TextField("A name for it, such as Sample ISD", text: $name)
                        .textInputAutocapitalization(.words)
                        .autocorrectionDisabled()
                    Button {
                        guard let args else { return }
                        Task { await go { await model.startPractice(args) } }
                    } label: {
                        if working { ProgressView("Setting it up. This can take a minute.") } else { Text("Start") }
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(working || args == nil)
                } header: {
                    Text("Your practice district")
                } footer: {
                    Text("Practice district, made-up data only, deleted at 3 AM Central")
                }
                SetupNote(problem: problem)
            }
        }
        .glassList()
        .navigationTitle("Start your district")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func go(_ step: @MainActor () async -> String?) async {
        working = true
        defer { working = false }
        problem = await step()
    }
}

/// On the board: what a practice district is, and the way back.
struct PracticeSection: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        if let me = model.me, me.practice {
            Section {
                PracticeWords(until: me.practiceUntil)
                Button("Back to the demo") { Task { await model.leavePractice() } }
            }
        }
    }
}

/// On the home screen, for as long as a practice district is open.
struct PracticePane: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        if let me = model.me, me.practice {
            VStack(alignment: .leading, spacing: 10) {
                PracticeWords(until: me.practiceUntil)
                NavigationLink(value: Route.setup) { Label("Set up your district", systemImage: "checklist") }
                    .buttonStyle(.glassProminent)
                Button("Back to the demo") { Task { await model.leavePractice() } }
                    .buttonStyle(.glass)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .pane()
        }
    }
}

private struct PracticeWords: View {
    let until: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("Practice district, made-up data only, deleted at 3 AM Central").font(.subheadline.weight(.semibold))
            if let until {
                Text("It is deleted on \(SetupWords.day(until)).").font(.footnote).foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
