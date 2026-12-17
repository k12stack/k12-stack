import K12StackCore
import SwiftUI

/// Accounts Payable codes a requisition no coding rule covers, on the phone. Each account shows what Finance's
/// contract, procurement and budget checks would say if it were chosen; "Make it the rule" saves the choice for next
/// time. code_requisition runs the checks again as the signed-in person (Finance 0123, 0254).
struct RequisitionCodingView: View {
    @Environment(AppModel.self) private var model
    let id: String

    @State private var card: RequisitionCoding?
    @State private var accountKey: String?
    @State private var makeRule = false
    @State private var working = false
    @State private var problem: String?
    @State private var done: String?

    var body: some View {
        Group {
            if let done {
                List {
                    Section {
                        Label(done, systemImage: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                            .symbolEffect(.bounce, value: done)
                    }
                }
            } else if let card, card.allowed {
                form(card)
            } else if let card {
                ContentUnavailableView("Can't open \(id)", systemImage: "list.bullet.rectangle",
                                       description: Text(card.reason ?? "It may already be coded."))
            } else {
                ProgressView("Running the checks")
            }
        }
        .glassList()
        .navigationTitle(id)
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    @ViewBuilder private func form(_ card: RequisitionCoding) -> some View {
        List {
            GlassRows {
                Section {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(card.title)
                            .font(.title3.weight(.semibold))
                        Text(card.amount.formatted(.currency(code: "USD")) + (card.vendor.map { " · \($0)" } ?? ""))
                            .foregroundStyle(.secondary)
                        if let who = card.requestedBy {
                            Text("Asked for by \(who)")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                if let next = card.next {
                    Section {
                        Label(next.text, systemImage: "person.fill.questionmark")
                    } header: {
                        Text("Who's on first")
                    }
                }
                Section {
                    Picker("Account", selection: Binding(get: { accountKey ?? card.startingAccount?.key ?? "" },
                                                         set: { accountKey = $0 })) {
                        ForEach(card.accounts) { account in
                            Text(account.name + (account.suggested ? " (suggested)" : "")).tag(account.key)
                        }
                    }
                    .pickerStyle(.navigationLink)
                    if let account = card.account(accountKey ?? card.startingAccount?.key) {
                        Label(RequisitionCoding.outcome(account),
                              systemImage: account.goesOn ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                            .foregroundStyle(account.goesOn ? .green : .orange)
                            .font(.subheadline)
                        if !account.stateOK {
                            Label("This account's code doesn't pass the state account code check.", systemImage: "xmark.octagon.fill")
                                .foregroundStyle(.red)
                                .font(.subheadline)
                        }
                    }
                    if card.mayMakeRule {
                        Toggle("Make it the rule for \(card.category ?? "this kind of purchase")", isOn: $makeRule)
                    }
                } header: {
                    Text("Choose the account")
                } footer: {
                    Text("Accounts that pass every check are listed first.")
                }
                if let problem {
                    Section {
                        Label(problem, systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                    }
                }
                if let review = card.review {
                    let account = card.account(accountKey ?? card.startingAccount?.key)
                    Section {
                        DecisionCardView(card: review, decision: card.decision(account: account, makeRule: makeRule), busy: working) { option, _ in
                            Task { await decide(option, card: card, account: account) }
                        }
                        .id((account?.key ?? "") + (makeRule ? "-rule" : ""))
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                    }
                }
            }
        }
    }

    private func load() async {
        do {
            card = RequisitionCoding(json: try await Backend.shared.call(.requisition_coding_card, .object(["p_req": .string(id)])))
        } catch {
            problem = Assistant.message(error)
            card = RequisitionCoding(json: .object(["allowed": .bool(false), "reason": .string(problem ?? "")]))
        }
    }

    private func decide(_ option: Decision.Option, card: RequisitionCoding, account: RequisitionCoding.Account?) async {
        guard option.call != nil, let account else {
            withAnimation { done = Decision.done(option) }
            return
        }
        working = true
        defer { working = false }
        problem = await model.act(.code_requisition, RequisitionCoding.args(id: card.id, account: account.key, makeRule: makeRule, note: ""))
        if problem == nil {
            withAnimation {
                done = account.goesOn ? "Coded to \(account.name). It goes to its approver next."
                                      : "Coded to \(account.name). It is held: \(account.status.lowercased())."
            }
        }
    }
}

/// Accounts Payable resolves an invoice that failed the three-way match or looks like a duplicate, on the phone: the
/// numbers side by side, what each way pays, then the decision card. resolve_invoice checks again that this person
/// may and that they didn't enter it (Finance 0003, 0254).
struct InvoiceExceptionView: View {
    @Environment(AppModel.self) private var model
    let id: String

    @State private var card: InvoiceException?
    @State private var how: String?
    @State private var working = false
    @State private var problem: String?
    @State private var done: String?

    var body: some View {
        Group {
            if let done {
                List {
                    Section {
                        Label(done, systemImage: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                            .symbolEffect(.bounce, value: done)
                    }
                }
            } else if let card, card.allowed {
                form(card)
            } else if let card {
                ContentUnavailableView("Can't open \(id)", systemImage: "doc.text.magnifyingglass",
                                       description: Text(card.reason ?? "It may already be resolved."))
            } else {
                ProgressView("Running the checks")
            }
        }
        .glassList()
        .navigationTitle(id)
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    @ViewBuilder private func form(_ card: InvoiceException) -> some View {
        let way = card.ways.first { $0.how == (how ?? card.startingWay?.how) }
        List {
            GlassRows {
                if let next = card.next {
                    Section {
                        Label(next.text, systemImage: "person.fill.questionmark")
                    } header: {
                        Text("Who's on first")
                    }
                }
                if card.ways.count > 1 {
                    Section {
                        Picker("Pay", selection: Binding(get: { how ?? card.startingWay?.how ?? "" }, set: { how = $0 })) {
                            ForEach(card.ways) { way in
                                Text(way.label).tag(way.how)
                            }
                        }
                        .pickerStyle(.inline)
                        .labelsHidden()
                    } header: {
                        Text("How to resolve it")
                    }
                }
                if let problem {
                    Section {
                        Label(problem, systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                    }
                }
                if let review = card.review {
                    Section {
                        DecisionCardView(card: review, decision: card.decision(way: way), busy: working) { option, reason in
                            Task { await decide(option, reason: reason, card: card, way: way) }
                        }
                        .id(way?.how ?? "")
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                    }
                }
            }
        }
    }

    private func load() async {
        do {
            card = InvoiceException(json: try await Backend.shared.call(.invoice_exception_card, .object(["p_invoice": .string(id)])))
        } catch {
            problem = Assistant.message(error)
            card = InvoiceException(json: .object(["allowed": .bool(false), "reason": .string(problem ?? "")]))
        }
    }

    private func decide(_ option: Decision.Option, reason: String, card: InvoiceException, way: InvoiceException.Way?) async {
        working = true
        defer { working = false }
        problem = await model.act(.resolve_invoice, InvoiceException.args(id: card.id, option: option, way: way, reason: reason))
        if problem == nil { withAnimation { done = InvoiceException.done(option) } }
    }
}
