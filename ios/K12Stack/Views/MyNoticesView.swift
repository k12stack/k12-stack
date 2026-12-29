import K12StackCore
import SwiftUI

// The person's own notices and how they want each kind: the bell on the website (app/notifications.js, Core 0146). A notice
// opens the phone's own screen when there is one. Nothing here is given to Siri, Spotlight, a widget or a notification.

/// The bell in the bar at the top of Home, where the website has it. It shows when something is new and opens the list.
struct MyNoticesBell: View {
    @Environment(AppModel.self) private var model
    @State private var notices: Notices?

    var body: some View {
        Button {
            model.path.append(.notices)
        } label: {
            Label("My notices", systemImage: (notices?.unread ?? 0) > 0 ? "bell.badge" : "bell")
        }
        .accessibilityValue(notices?.newWords ?? "")
        .task(id: model.path.count) { await load() }
    }

    /// Read again when the person comes back to Home. A read that fails keeps the last count.
    private func load() async {
        guard model.path.isEmpty else { return }
        if let json = try? await Backend.shared.call(.my_notifications, .object(["p_limit": .number(1)])) { notices = Notices(json: json) }
    }
}

struct MyNoticesView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openURL) private var openURL
    @State private var notices: Notices?
    @State private var problem: String?

    var body: some View {
        List {
            GlassRows {
                if let problem {
                    Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(Color.orange) }
                }
                if let notices {
                    content(notices)
                } else if problem == nil {
                    Section { ProgressView("Loading") }
                }
            }
        }
        .glassList()
        .navigationTitle("My notices")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
    }

    @ViewBuilder private func content(_ n: Notices) -> some View {
        Section {
            if n.items.isEmpty {
                Text("Nothing yet. When something needs you, it shows here.").foregroundStyle(.secondary)
            }
            ForEach(n.items) { item in
                Button {
                    Task { await open(item) }
                } label: {
                    row(item)
                }
                .buttonStyle(.plain)
            }
        }
        Section {
            if n.unread > 0 {
                Button("Mark all read") { Task { await markRead(nil) } }
            }
            NavigationLink { NoticeChoicesView() } label: { Label("Choose what you hear about", systemImage: "slider.horizontal.3") }
        }
    }

    private func row(_ item: Notices.Item) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            VStack(alignment: .leading, spacing: 3) {
                Text(item.title).fontWeight(item.isNew ? .semibold : .regular)
                if !item.body.isEmpty { Text(item.body).font(.footnote) }
                Text(item.whenWords).font(.footnote).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            if item.isNew { Text("New").font(.footnote.weight(.semibold)).foregroundStyle(Color.orange) }
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private func open(_ item: Notices.Item) async {
        if item.isNew { await markRead(item.id) }
        guard let place = Notices.place(for: item.link, in: model.areas) else { return }
        switch place {
        case let .ticket(id): model.path.append(.ticket(id))
        case let .myTicket(id): model.path.append(.myTicket(id))
        case .tickets: model.path.append(.tickets)
        case .waiting: model.path.append(.waiting)
        case let .screen(screen): model.path.append(.screen(screen))
        case let .web(link):
            if let url = model.webLink(link) { openURL(url) }
        }
    }

    private func markRead(_ id: String?) async {
        _ = try? await Backend.shared.call(.mark_notification_read, Notices.readArgs(id))
        await load()
    }

    private func load() async {
        do {
            notices = Notices(json: try await Backend.shared.call(.my_notifications, .object(["p_limit": .number(50)])))
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }
}

/// In the app and by email, for each kind of notice. Texts and quiet hours stay on the website.
struct NoticeChoicesView: View {
    @State private var notices: Notices?
    @State private var find = ""
    @State private var problem: String?

    var body: some View {
        List {
            GlassRows {
                if let problem {
                    Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(Color.orange) }
                }
                if let notices {
                    ForEach(notices.topics(matching: find)) { topic in
                        Section {
                            Toggle("In the app", isOn: inApp(topic)).disabled(topic.always)
                            Toggle("Email", isOn: byEmail(topic))
                        } header: {
                            Text(topic.label)
                        } footer: {
                            if topic.always { Text("Always in the app.") }
                        }
                    }
                } else if problem == nil {
                    Section { ProgressView("Loading") }
                }
            }
        }
        .glassList()
        .searchable(text: $find, prompt: "Find a kind of notice")
        .navigationTitle("What you hear about")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    private func inApp(_ topic: Notices.Topic) -> Binding<Bool> {
        Binding(get: { topic.inApp }, set: { on in
            var next = topic
            next.inApp = on
            Task { [next] in await save(next) }
        })
    }

    private func byEmail(_ topic: Notices.Topic) -> Binding<Bool> {
        Binding(get: { topic.email }, set: { on in
            var next = topic
            next.email = on
            Task { [next] in await save(next) }
        })
    }

    private func save(_ topic: Notices.Topic) async {
        guard let notices else { return }
        do {
            let answer = try await Backend.shared.call(.save_notification_prefs, notices.saveArgs(topic))
            if answer["allowed"]?.bool == false {
                problem = answer["reason"]?.string
                return
            }
            await load()
        } catch {
            problem = Assistant.message(error)
        }
    }

    private func load() async {
        do {
            notices = Notices(json: try await Backend.shared.call(.my_notifications, .object(["p_limit": .number(1)])))
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }
}
