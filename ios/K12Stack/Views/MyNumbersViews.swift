import K12StackCore
import SwiftUI

// Where my pay goes (0606, 0610), on both My HR screens: an employee's own bank account, Social Security number, and
// legal name and address. What is on file shows as its last four digits only. A new one is typed on a pushed screen, not
// a sheet, so the "Enter a code again" sheet can show over it. The fields are cleared as soon as it is saved or left.

/// The way in from My HR.
struct MyNumbersSection: View {
    var body: some View {
        Section {
            NavigationLink {
                MyNumbersView()
            } label: {
                Label("Where my pay goes", systemImage: "building.columns")
            }
            NavigationLink {
                MyW2View()
            } label: {
                Label("My W-2", systemImage: "doc.text")
            }
        }
    }
}

/// My W-2 (0865): the years Payroll has given me a copy for, each one to view, print or save.
struct MyW2View: View {
    @State private var mine: MyW2s?
    @State private var problem: String?

    var body: some View {
        List {
            GlassRows {
                if let mine {
                    Section {
                        if mine.years.isEmpty { Text(mine.none).foregroundStyle(.secondary) }
                        ForEach(mine.years) { year in
                            PaperButton(action: year.action)
                        }
                    } footer: {
                        if !mine.years.isEmpty {
                            Text("These are the figures on your W-2, with the last four digits of your number only. The district still gives you the form on paper, unless you agreed to get it only on screen.")
                        }
                    }
                } else if let problem {
                    Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange) }
                } else {
                    Section { ProgressView() }
                }
            }
        }
        .glassList()
        .privacySensitive()
        .navigationTitle("My W-2")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
    }

    private func load() async {
        do {
            mine = MyW2s(json: try await Backend.shared.call(.my_w2s, .object([:])))
            problem = nil
        } catch {
            if mine == nil { problem = Assistant.message(error) }
        }
    }
}

struct MyNumbersView: View {
    @State private var mine: MyNumbers?
    @State private var problem: String?

    var body: some View {
        List {
            GlassRows {
                if let mine, mine.shows {
                    Section {
                        ForEach(MyNumbers.Kind.allCases) { kind in
                            NavigationLink {
                                MyNumberForm(kind: kind, madeUp: mine.mode == "made-up")
                            } label: {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(kind.title)
                                    Text(mine.words(kind)).font(.footnote).foregroundStyle(.secondary)
                                }
                                .accessibilityElement(children: .combine)
                            }
                        }
                    } footer: {
                        Text(mine.mode == "made-up" ? MyNumbers.madeUp : "A number is sealed when you save it. No one can look it up, only check it by typing it again.")
                    }
                } else if mine != nil {
                    Section { Text("Your district doesn't take this in K12 Stack yet. Ask Payroll to change where your pay goes.").foregroundStyle(.secondary) }
                } else if let problem {
                    Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange) }
                } else {
                    Section { ProgressView() }
                }
            }
        }
        .glassList()
        .privacySensitive()
        .navigationTitle("Where my pay goes")
        .navigationBarTitleDisplayMode(.inline)
        // Read again on the way back from a form, so a saved number shows.
        .onAppear { Task { await load() } }
        .refreshable { await load() }
    }

    private func load() async {
        do {
            mine = MyNumbers(json: try await Backend.shared.call(.my_numbers, .object([:])))
            problem = nil
        } catch {
            if mine == nil { problem = Assistant.message(error) }
        }
    }
}

/// Adds or changes one of them.
struct MyNumberForm: View {
    let kind: MyNumbers.Kind
    let madeUp: Bool

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var values: [String: String] = [:]
    @State private var days: [String: Date] = [:]
    @State private var working = false
    @State private var problem: String?
    @State private var saved: String?

    var body: some View {
        Form {
            GlassRows {
                if let saved {
                    Section {
                        Label(saved, systemImage: "checkmark.seal.fill").foregroundStyle(.green)
                        Button("Done") { dismiss() }
                    }
                } else {
                    Section {
                        ForEach(MyNumbers.fields(kind)) { entry($0) }
                    } footer: {
                        Text(madeUp ? MyNumbers.madeUp : kind == .facts ? "As it is on your Social Security card." : "It is sealed when you save. No one can look it up here, only check it by typing it again.")
                    }
                    if let problem {
                        Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange) }
                    }
                    Section {
                        Button {
                            Task { await save() }
                        } label: {
                            if working { ProgressView() } else { Text("Save") }
                        }
                        .disabled(working || !MyNumbers.ready(kind, filled))
                    }
                }
            }
        }
        .glassList()
        .privacySensitive()
        .navigationTitle(kind.title)
        .navigationBarTitleDisplayMode(.inline)
        .onDisappear { values = [:] }
    }

    /// The fields with their days written the way the server reads them.
    private var filled: [String: String] {
        var all = values
        for field in MyNumbers.fields(kind) {
            switch field.entry {
            case .day where field.required || days[field.name] != nil: all[field.name] = Self.written(days[field.name] ?? Date())
            case .choice(let options) where all[field.name] == nil: all[field.name] = options.first?.value ?? ""
            default: break
            }
        }
        return all
    }

    private static func written(_ day: Date) -> String {
        let parts = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: day)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    private func words(_ name: String) -> Binding<String> {
        Binding(get: { values[name] ?? "" }, set: { values[name] = $0 })
    }

    @ViewBuilder private func entry(_ field: MyNumbers.Field) -> some View {
        switch field.entry {
        case .text:
            TextField(field.label, text: words(field.name)).autocorrectionDisabled()
        case .digits:
            TextField(field.label, text: words(field.name)).keyboardType(.numberPad).autocorrectionDisabled().textContentType(nil)
        case .day:
            if field.required || days[field.name] != nil {
                DatePicker(field.label, selection: Binding(get: { days[field.name] ?? Date() }, set: { days[field.name] = $0 }), displayedComponents: .date)
            } else {
                Button("Add your \(field.label.lowercased())") { days[field.name] = Calendar.current.date(byAdding: .year, value: -40, to: Date()) ?? Date() }
            }
        case .choice(let options):
            Picker(field.label, selection: Binding(get: { values[field.name] ?? options.first?.value ?? "" }, set: { values[field.name] = $0 })) {
                ForEach(options) { Text($0.label).tag($0.value) }
            }
        }
    }

    private func save() async {
        working = true
        defer { working = false }
        let args = MyNumbers.args(kind, filled)
        do {
            let reply = try await model.withFreshCode(String(localized: "Enter a code to change where your pay goes.")) {
                try await Backend.shared.call(.save_my_number, args)
            }
            if reply["allowed"]?.bool == true {
                values = [:]
                problem = nil
                saved = reply["next"]?.string ?? String(localized: "Saved.")
            } else {
                problem = reply["reason"]?.string ?? String(localized: "It was not saved. Try again.")
            }
        } catch {
            problem = Assistant.message(error)
        }
    }
}
