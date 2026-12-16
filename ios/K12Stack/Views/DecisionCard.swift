import K12StackCore
import SwiftUI

/// The one card every to-do is walked through: the district's own checks tick in one at a time, then what they
/// recommend with an (i) for the evidence, then Approve, Hold or Decline. Choosing shows what the choice does and
/// asks for a reason where whoever asked will read one; nothing runs until the person confirms. The server runs the
/// stack's own checks again when it does.
struct DecisionCardView: View {
    let card: CheckCard
    /// Nil when the phone can't decide this kind of to-do: the card still shows the checks and the advice.
    let decision: Decision?
    let busy: Bool
    let onDecide: @MainActor (Decision.Option, String) -> Void

    @State private var checked = false
    @State private var evidence = false
    @State private var chosen: Decision.Choice?
    @State private var reason = ""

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
                .font(.subheadline)
                .stripe(index)
                .accessibilityElement(children: .combine)
            }
            if !card.reasons.isEmpty {
                Divider()
                ChecksWalkthrough(reasons: card.reasons) {
                    withAnimation(.spring(duration: 0.4)) { checked = true }
                }
            } else if !checked {
                Color.clear.frame(height: 0).onAppear { checked = true }
            }
            if checked {
                Divider()
                recommendation
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                if let decision {
                    choices(decision)
                        .transition(.opacity)
                }
            }
        }
        .sheet(isPresented: $evidence) {
            EvidenceSheet(card: card, decision: decision)
        }
    }

    private var recommendation: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: Tone.symbol(card.tone))
                .font(.title2)
                .foregroundStyle(Tone.color(card.tone))
                .symbolEffect(.bounce, value: checked)
                .accessibilityLabel(Tone.word(card.tone))
            VStack(alignment: .leading, spacing: 2) {
                Text(headline)
                    .fontWeight(.semibold)
                if !card.summary.isEmpty {
                    Text(card.summary)
                        .font(.footnote)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 4)
            Button {
                evidence = true
            } label: {
                Image(systemName: "info.circle")
                    .font(.title3)
            }
            .buttonStyle(.borderless)
            .accessibilityLabel("Why this is recommended")
        }
    }

    private var headline: String {
        if let decision, let pick = decision.option(decision.recommended) {
            return "Recommended: \(pick.label)"
        }
        return card.verdict.isEmpty ? "What the checks found" : card.verdict
    }

    @ViewBuilder private func choices(_ decision: Decision) -> some View {
        HStack(spacing: 8) {
            ForEach(decision.options) { option in
                choiceButton(option, recommended: option.choice == decision.recommended)
            }
        }
        .controlSize(.large)
        if let note = decision.note {
            Text(note)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        if let chosen, let option = decision.option(chosen) {
            VStack(alignment: .leading, spacing: 8) {
                Text(option.effect)
                    .font(.footnote)
                    .fixedSize(horizontal: false, vertical: true)
                if option.needsReason || option.call == .approve_absence {
                    TextField(option.needsReason ? "Your reason (needed)" : "A note (optional)", text: $reason, axis: .vertical)
                        .lineLimit(2...5)
                        .textFieldStyle(.roundedBorder)
                }
                Button(role: option.choice == .decline ? .destructive : nil) {
                    onDecide(option, reason)
                } label: {
                    Text("Confirm \(option.label.lowercased())")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.glassProminent)
                .tint(option.choice == .decline ? Color.red : Color.accentColor)
                .disabled(busy || (option.needsReason && reason.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty))
            }
            .transition(.opacity.combined(with: .move(edge: .top)))
        }
    }

    @ViewBuilder private func choiceButton(_ option: Decision.Option, recommended: Bool) -> some View {
        let button = Button(role: option.choice == .decline ? .destructive : nil) {
            withAnimation(.snappy) { chosen = option.choice }
        } label: {
            Text(option.label)
                .frame(maxWidth: .infinity)
        }
        .accessibilityHint(recommended ? "Recommended. \(option.effect)" : option.effect)
        if recommended {
            button.buttonStyle(.glassProminent)
        } else {
            button.buttonStyle(.glass)
        }
    }
}

/// The checks, one at a time: each shows a spinner, then its result. With Reduce Motion on, all show at once.
struct ChecksWalkthrough: View {
    let reasons: [CheckReason]
    let onFinished: @MainActor () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = 0
    @State private var settled = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(settled < reasons.count ? "Checking \(min(settled + 1, reasons.count)) of \(reasons.count)" : "\(reasons.count) checks")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .contentTransition(.numericText())
                Spacer()
                ProgressView(value: Double(settled), total: Double(max(reasons.count, 1)))
                    .frame(width: 80)
            }
            ForEach(Array(reasons.prefix(shown).enumerated()), id: \.offset) { index, reason in
                CheckRow(reason: reason, settled: index < settled)
                    .transition(.move(edge: .leading).combined(with: .opacity))
            }
        }
        .task {
            if reduceMotion {
                shown = reasons.count
                settled = reasons.count
                onFinished()
                return
            }
            for index in reasons.indices {
                withAnimation(.easeOut(duration: 0.25)) { shown = index + 1 }
                try? await Task.sleep(for: .milliseconds(420))
                withAnimation(.spring(duration: 0.3)) { settled = index + 1 }
                try? await Task.sleep(for: .milliseconds(120))
            }
            onFinished()
        }
    }
}

struct CheckRow: View {
    let reason: CheckReason
    let settled: Bool

    private var tone: String {
        switch reason.ok {
        case .some(true): return "ok"
        case .some(false): return "bad"
        case .none: return "warn"
        }
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Group {
                if settled {
                    Image(systemName: Tone.symbol(tone))
                        .foregroundStyle(Tone.color(tone))
                        .transition(.scale.combined(with: .opacity))
                        .accessibilityLabel(Tone.word(tone))
                } else {
                    ProgressView()
                        .controlSize(.mini)
                        .accessibilityLabel("Checking")
                }
            }
            .frame(width: 18)
            VStack(alignment: .leading, spacing: 1) {
                Text(reason.name.isEmpty ? "Check" : reason.name)
                    .font(.subheadline.weight(.medium))
                if settled {
                    Text(reason.text)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// The (i): every check in full, what would fix the ones that didn't pass, and the facts the advice rests on.
struct EvidenceSheet: View {
    let card: CheckCard
    let decision: Decision?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                GlassRows {
                    Section {
                        Label {
                            VStack(alignment: .leading, spacing: 2) {
                                if !card.verdict.isEmpty { Text(card.verdict).fontWeight(.semibold) }
                                if !card.summary.isEmpty { Text(card.summary).font(.footnote) }
                            }
                        } icon: {
                            Image(systemName: Tone.symbol(card.tone))
                                .foregroundStyle(Tone.color(card.tone))
                        }
                    } header: {
                        Text("Why")
                    }
                    Section {
                        ForEach(Array(card.reasons.enumerated()), id: \.offset) { _, reason in
                            VStack(alignment: .leading, spacing: 4) {
                                CheckRow(reason: reason, settled: true)
                                if let fix = reason.fix, !fix.isEmpty {
                                    Text(fix)
                                        .font(.footnote)
                                        .padding(.leading, 26)
                                }
                            }
                        }
                    } header: {
                        Text("The checks")
                    } footer: {
                        Text("These are your district's own checks in K12 Stack. They run again on the server when you decide.")
                    }
                    if !card.lines.isEmpty {
                        Section("The facts") {
                            ForEach(Array(card.lines.enumerated()), id: \.offset) { _, line in
                                LabeledContent(line.label, value: line.value)
                            }
                        }
                    }
                    if let decision {
                        Section("What each choice does") {
                            ForEach(decision.options) { option in
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(option.label).fontWeight(.medium)
                                    Text(option.effect).font(.footnote).foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }
            }
            .glassList()
            .navigationTitle("Supporting information")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}
