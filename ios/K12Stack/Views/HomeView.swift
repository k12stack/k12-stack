import K12StackCore
import SwiftUI

/// The one screen: what is waiting on you, and a place to ask. Everything on it comes from the server.
struct HomeView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openURL) private var openURL
    @State private var draft = ""
    @State private var showSettings = false
    @FocusState private var typing: Bool

    private let end = "end"

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        greeting
                        waiting
                        if model.entries.isEmpty, model.pending == nil {
                            starters
                        }
                        ForEach(model.entries) { entry in
                            row(entry)
                        }
                        open
                        if model.busy {
                            ProgressView()
                                .frame(maxWidth: .infinity)
                        }
                        Color.clear
                            .frame(height: 1)
                            .id(end)
                    }
                    .padding()
                }
                .onChange(of: model.entries.count) { _, _ in
                    withAnimation { proxy.scrollTo(end, anchor: .bottom) }
                }
                .onChange(of: model.card) { _, _ in
                    withAnimation { proxy.scrollTo(end, anchor: .bottom) }
                }
                .refreshable { await model.reload() }
            }
            .navigationTitle("K12 Stack")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showSettings = true
                    } label: {
                        Label("Settings", systemImage: "gearshape")
                    }
                }
                if !model.entries.isEmpty {
                    ToolbarItem(placement: .topBarLeading) {
                        Button("Clear") { model.clearConversation() }
                    }
                }
            }
            .safeAreaInset(edge: .bottom) { askBar }
            .sheet(isPresented: $showSettings) {
                SettingsView()
                    .environment(model)
            }
        }
    }

    // MARK: Parts

    @ViewBuilder private var greeting: some View {
        if let me = model.me {
            VStack(alignment: .leading, spacing: 2) {
                Text(me.name.isEmpty ? "Hello" : "Hello, \(me.name)")
                    .font(.title2.weight(.semibold))
                    .accessibilityAddTraits(.isHeader)
                Text([me.roleLabel, me.district].filter { !$0.isEmpty }.joined(separator: ", "))
                    .foregroundStyle(.secondary)
                if !me.signedIn {
                    Text("Demo district. Nothing here is a real record.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    @ViewBuilder private var waiting: some View {
        CardFrame(title: model.work.isEmpty ? "Nothing is waiting on you" : "Waiting on you: \(model.work.count)") {
            ForEach(model.work.prefix(6)) { item in
                Button {
                    if let link = model.webLink(item.link) { openURL(link) }
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.title)
                            .multilineTextAlignment(.leading)
                        if !item.detail.isEmpty {
                            Text(item.detail)
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.leading)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(.plain)
                .disabled(model.webLink(item.link) == nil)
            }
            if model.work.count > 6 {
                Text("\(model.work.count - 6) more in K12 Stack")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
    }

    @ViewBuilder private var starters: some View {
        if !model.offers.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Text("You can ask")
                    .font(.headline)
                    .accessibilityAddTraits(.isHeader)
                ForEach(model.offers) { offer in
                    Button(offer.title) {
                        Task { await model.open(offer) }
                    }
                    .buttonStyle(.bordered)
                }
                Text("With the app closed, say \"Hey Siri, ask K12 Stack\" and then what you need.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
    }

    @ViewBuilder private func row(_ entry: Entry) -> some View {
        switch entry.body {
        case let .said(text):
            Text(text)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(Color.accentColor.opacity(0.15), in: RoundedRectangle(cornerRadius: 14))
                .frame(maxWidth: .infinity, alignment: .trailing)
                .accessibilityLabel("You said: \(text)")
        case let .text(text):
            Text(text)
                .fixedSize(horizontal: false, vertical: true)
        case let .problem(text):
            Label(text, systemImage: "exclamationmark.triangle.fill")
        case let .answer(reply, title):
            VStack(alignment: .leading, spacing: 6) {
                AnswerCard(reply: reply, title: title)
                if let link = model.webLink(reply.link) {
                    Button("Open in K12 Stack") { openURL(link) }
                        .font(.footnote)
                }
            }
        case let .measures(found):
            MeasuresCard(measures: found)
        case let .sent(result):
            SentCard(result: result)
        }
    }

    /// The question or the check card that is open.
    @ViewBuilder private var open: some View {
        if let question = model.question, !question.choices.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                ForEach(Array(question.choices.prefix(12).enumerated()), id: \.offset) { _, choice in
                    Button(choice.label) {
                        Task { await model.choose(choice) }
                    }
                    .buttonStyle(.bordered)
                    .disabled(model.busy)
                }
                if question.choices.count > 12 {
                    Text("Or type the name.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Button("Cancel", role: .cancel) { model.cancel() }
                    .font(.footnote)
            }
        } else if model.question != nil {
            Button("Cancel", role: .cancel) { model.cancel() }
                .font(.footnote)
        }
        if let card = model.card, let pending = model.pending {
            VStack(alignment: .leading, spacing: 10) {
                if !model.cardLead.isEmpty {
                    Text(model.cardLead)
                }
                CheckCardView(card: card)
                Text(card.ready ? "Press Send it, or answer yes, when it looks right." : "It cannot be sent as it is. Change what stopped it, or cancel.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                HStack {
                    Button("Send it") {
                        Task { await model.send() }
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(!card.ready || model.busy)
                    Menu("Change something") {
                        ForEach(pending.offer.facts, id: \.key) { fact in
                            Button(fact.label) { model.change(fact.key) }
                        }
                    }
                    Spacer()
                    Button("Cancel", role: .cancel) { model.cancel() }
                }
            }
        }
    }

    private var askBar: some View {
        HStack(alignment: .bottom, spacing: 8) {
            TextField(model.question == nil ? "Ask, or say what you need" : "Your answer", text: $draft, axis: .vertical)
                .lineLimit(1...4)
                .textFieldStyle(.roundedBorder)
                .focused($typing)
                .submitLabel(.send)
                .onSubmit(sendDraft)
            Button(action: sendDraft) {
                Image(systemName: "arrow.up.circle.fill")
                    .font(.title)
            }
            .accessibilityLabel("Send")
            .disabled(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || model.busy)
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
        .background(.bar)
    }

    private func sendDraft() {
        let text = draft
        draft = ""
        Task { await model.submit(text) }
    }
}
