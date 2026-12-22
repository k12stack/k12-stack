import K12StackCore
import SwiftUI

/// The cards answers and requests are shown on. The same views are used in the app and beside Siri's reply,
/// so they take plain values and reach for nothing else.

enum Tone {
    static func color(_ tone: String) -> Color {
        switch tone {
        case "bad": return .red
        case "warn": return .orange
        default: return .green
        }
    }

    /// A shape as well as a color, so the meaning never rests on color alone.
    static func symbol(_ tone: String) -> String {
        switch tone {
        case "bad": return "xmark.octagon.fill"
        case "warn": return "exclamationmark.triangle.fill"
        default: return "checkmark.circle.fill"
        }
    }

    static func word(_ tone: String) -> String {
        switch tone {
        case "bad": return "Stopped"
        case "warn": return "Needs a look"
        default: return "Good"
        }
    }
}

struct CardFrame<Content: View>: View {
    let title: String
    let content: Content

    init(title: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if !title.isEmpty {
                Text(title)
                    .font(.headline)
                    .accessibilityAddTraits(.isHeader)
            }
            content
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .pane()
    }
}

struct AnswerCard: View {
    let reply: AnswerReply
    let title: String
    /// In the app's own conversation, a row that names one work order or ticket opens it on the phone, and every row
    /// can be shown. Siri's card has no screens to open, so it shows the first twelve.
    var opens: Bool = false
    @State private var showAll = false

    private var shown: [AnswerRow] {
        opens && showAll ? reply.rows : Array(reply.rows.prefix(12))
    }

    var body: some View {
        CardFrame(title: title) {
            if !reply.say.isEmpty {
                Text(reply.say)
                    .fixedSize(horizontal: false, vertical: true)
            }
            ForEach(Array(shown.enumerated()), id: \.offset) { index, row in
                if opens, let place = AnswerPlace.row(row) {
                    NavigationLink(value: Route.answer(place)) {
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            line(row)
                            Image(systemName: "chevron.forward")
                                .font(.footnote)
                                .foregroundStyle(.tertiary)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .stripe(index)
                    .accessibilityElement(children: .combine)
                    .accessibilityHint(Text(place.label))
                } else {
                    line(row)
                        .stripe(index)
                        .accessibilityElement(children: .combine)
                }
            }
            if reply.rows.count > 12 {
                if opens {
                    Button {
                        withAnimation { showAll.toggle() }
                    } label: {
                        if showAll {
                            Text("Show fewer")
                        } else {
                            Text("Show all \(reply.rows.count)")
                        }
                    }
                    .font(.footnote)
                } else {
                    Text("\(reply.rows.count - 12) more in the K12 Stack app")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private func line(_ row: AnswerRow) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: Tone.symbol(row.tone))
                .foregroundStyle(Tone.color(row.tone))
                .accessibilityLabel(Tone.word(row.tone))
            VStack(alignment: .leading, spacing: 2) {
                Text(row.label)
                if !row.detail.isEmpty {
                    Text(row.detail)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 8)
            Text(row.value)
                .fontWeight(.semibold)
                .multilineTextAlignment(.trailing)
        }
    }
}

struct CheckCardView: View {
    let card: CheckCard

    var body: some View {
        CardFrame(title: card.title) {
            ForEach(Array(card.lines.enumerated()), id: \.offset) { index, line in
                HStack(alignment: .firstTextBaseline) {
                    Text(line.label)
                        .foregroundStyle(.secondary)
                    Spacer(minLength: 8)
                    Text(line.value)
                        .multilineTextAlignment(.trailing)
                }
                .stripe(index)
                .accessibilityElement(children: .combine)
            }
            if !card.verdict.isEmpty || !card.summary.isEmpty {
                Divider()
                Label {
                    VStack(alignment: .leading, spacing: 2) {
                        if !card.verdict.isEmpty { Text(card.verdict).fontWeight(.semibold) }
                        if !card.summary.isEmpty { Text(card.summary).font(.footnote) }
                    }
                } icon: {
                    Image(systemName: Tone.symbol(card.tone))
                        .foregroundStyle(Tone.color(card.tone))
                        .accessibilityLabel(Tone.word(card.tone))
                }
            }
            ForEach(Array(card.reasons.filter { $0.ok != true }.enumerated()), id: \.offset) { _, reason in
                VStack(alignment: .leading, spacing: 2) {
                    Text(reason.text)
                        .font(.footnote)
                    if let fix = reason.fix, !fix.isEmpty {
                        Text(fix)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
    }
}

struct MeasuresCard: View {
    let measures: [Measure]

    var body: some View {
        CardFrame(title: "") {
            ForEach(Array(measures.prefix(8).enumerated()), id: \.element.id) { index, measure in
                HStack(alignment: .firstTextBaseline) {
                    Text(measure.label)
                    Spacer(minLength: 8)
                    Text(measure.value)
                        .fontWeight(.semibold)
                }
                .stripe(index)
                .accessibilityElement(children: .combine)
            }
        }
    }
}

struct SentCard: View {
    let result: SentResult

    var body: some View {
        CardFrame(title: "") {
            Label {
                Text(result.sentence)
                    .fixedSize(horizontal: false, vertical: true)
            } icon: {
                Image(systemName: result.sent ? "paperplane.fill" : "xmark.octagon.fill")
                    .foregroundStyle(result.sent ? Color.accentColor : Color.red)
                    .accessibilityLabel(result.sent ? "Sent" : "Not sent")
            }
        }
    }
}

struct WorkCard: View {
    let items: [WorkItem]

    var body: some View {
        CardFrame(title: items.isEmpty ? "Nothing is waiting on you" : "Waiting on you") {
            ForEach(Array(items.prefix(8).enumerated()), id: \.element.id) { index, item in
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.title)
                    if !item.detail.isEmpty {
                        Text(item.detail)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    if let status = item.dueStatus() {
                        DueBadge(status: status, due: item.due)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .stripe(index)
                .dueEdge(item.dueStatus(), radius: 10)
            }
            if items.count > 8 {
                Text("\(items.count - 8) more in K12 Stack")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

struct NoteCard: View {
    let text: String

    var body: some View {
        CardFrame(title: "") {
            Text(text)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// The next few work orders, beside Siri's reply.
struct WorkOrdersCard: View {
    let list: WorkOrderList

    var body: some View {
        CardFrame(title: list.open.isEmpty ? "No open work orders" : "Open work orders: \(list.open.count)") {
            ForEach(Array(list.open.prefix(4).enumerated()), id: \.element.id) { index, order in
                VStack(alignment: .leading, spacing: 2) {
                    Text(order.title)
                    Text([order.id, order.place, order.priority].filter { !$0.isEmpty }.joined(separator: " · "))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .stripe(index)
            }
            if list.mayAssign, !list.waiting.isEmpty {
                Text(list.waiting.count == 1 ? "1 new work order needs someone." : "\(list.waiting.count) new work orders need someone.")
                    .font(.footnote)
            }
        }
    }
}
