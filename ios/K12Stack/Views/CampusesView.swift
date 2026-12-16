import K12StackCore
import SwiftUI

/// The district's campuses. A tap on a campus opens Apple Maps with directions. A Facilities manager (or Technology
/// for its own buildings) may change an address; the server decides who may, and records each change.
struct CampusesView: View {
    @Environment(AppModel.self) private var model
    /// A campus to show first, when the person came from a Spotlight search.
    var focus: String? = nil
    @State private var list: CampusList?
    @State private var editing: CampusList.Item?
    @State private var draft = ""
    @State private var problem: String?
    @State private var saving = false

    var body: some View {
        List {
            if let list {
                if !list.allowed {
                    Text(list.reason ?? "Campuses are not open to you.")
                        .foregroundStyle(.secondary)
                } else if list.items.isEmpty {
                    Text("Your district has no campuses on record yet.")
                        .foregroundStyle(.secondary)
                } else {
                    if let focus, let first = list.items.first(where: { $0.campus.key == focus }) {
                        Section { row(first) }
                    }
                    Section {
                        ForEach(list.items.filter { $0.campus.key != focus }) { item in row(item) }
                    } footer: {
                        Text(list.mayEditAny
                             ? "Tap a campus for directions in Apple Maps. Swipe left on a campus to change its address."
                             : "Tap a campus for directions in Apple Maps.")
                    }
                }
                if let problem {
                    Label(problem, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                }
            } else {
                ProgressView()
            }
        }
        .glassList()
        .navigationTitle("Campuses")
        .task { if list == nil { list = await model.campuses() } }
        .refreshable { list = await model.campuses() }
        .alert("Campus address", isPresented: Binding(get: { editing != nil }, set: { if !$0 { editing = nil } })) {
            TextField("Street, city, state and ZIP", text: $draft)
                .textContentType(.fullStreetAddress)
            Button("Save") { Task { await save() } }
            Button("Cancel", role: .cancel) { editing = nil }
        } message: {
            if let editing { Text(editing.campus.name) }
        }
        .disabled(saving)
    }

    @ViewBuilder private func row(_ item: CampusList.Item) -> some View {
        let campus = item.campus
        Button {
            Directions.open(to: campus)
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(campus.name)
                        .foregroundStyle(.primary)
                    Text(campus.address ?? (campus.hasMapPoint ? String(localized: "Map point only, no street address yet") : String(localized: "No address yet")))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if campus.canGiveDirections {
                    Image(systemName: "arrow.triangle.turn.up.right.diamond.fill")
                        .foregroundStyle(.tint)
                        .accessibilityHidden(true)
                }
            }
        }
        .disabled(!campus.canGiveDirections && !item.mayEdit)
        .accessibilityHint(campus.canGiveDirections ? Text("Opens Apple Maps with directions") : Text(""))
        .swipeActions(edge: .trailing) {
            if item.mayEdit {
                Button("Address", systemImage: "pencil") {
                    draft = campus.address ?? ""
                    editing = item
                }
                .tint(.accentColor)
            }
        }
    }

    private func save() async {
        guard let item = editing else { return }
        saving = true
        problem = await model.setCampusAddress(key: item.campus.key, address: draft)
        editing = nil
        list = await model.campuses()
        saving = false
    }
}
