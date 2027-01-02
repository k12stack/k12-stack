import K12StackCore
import SwiftUI

// What everyday staff see first, and what the ask bar finds as anyone types. The website has the same (app/me). The lists
// come from the server; these views draw them and hand a tap back to Home.

// MARK: - Over the ask bar

/// What fits the letters so far, over the ask bar: up to six, or the closest when nothing has that name.
struct FinderPanel: View {
    let found: EverydayFinder.Found
    let choose: (EverydayFinder.Entry) -> Void

    /// Six rows at the usual text size. With larger text the list scrolls, so the field is never pushed off the screen.
    private static let tallest: CGFloat = 320

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if found.isClosest {
                    Text("Nothing by that name. The closest:")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .padding(.vertical, 6)
                }
                ForEach(found.entries) { entry in
                    row(entry)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 16)
            .padding(.vertical, 6)
        }
        .scrollBounceBehavior(.basedOnSize)
        .frame(maxHeight: Self.tallest)
        .fixedSize(horizontal: false, vertical: true)
        .pane(radius: 18)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Matches")
    }

    private func row(_ entry: EverydayFinder.Entry) -> some View {
        Button {
            choose(entry)
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                name(entry)
                    .font(.body.weight(.medium))
                    .foregroundStyle(.primary)
                hint(entry)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.vertical, 4)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint(isAsk(entry) ? Text("Starts it. Nothing is sent until you say so.") : Text("Opens it."))
    }

    private func name(_ entry: EverydayFinder.Entry) -> Text {
        entry.isOwnWords ? Text(LocalizedStringKey(entry.name)) : Text(verbatim: entry.name)
    }

    private func hint(_ entry: EverydayFinder.Entry) -> Text {
        entry.isOwnWords ? Text(LocalizedStringKey(entry.hint)) : Text(verbatim: entry.hint)
    }

    private func isAsk(_ entry: EverydayFinder.Entry) -> Bool {
        if case .ask = entry.target { return true }
        return false
    }
}

/// The few things staff ask for most, while the ask bar is in use and empty. Only what the server offers this person.
struct QuickRequestChips: View {
    @Environment(AppModel.self) private var model
    let start: (Offer, Bool) -> Void

    var body: some View {
        let ready = QuickAction.ready(offers: model.offers, areas: []).filter { $0.action.chip != nil }
        if !ready.isEmpty {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(ready) { item in
                        chip(item)
                    }
                }
            }
            .scrollClipDisabled()
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Quick requests")
        }
    }

    @ViewBuilder private func chip(_ item: QuickAction.Ready) -> some View {
        if case let .ask(offer) = item.target, let words = item.action.chip {
            Button {
                start(offer, item.action == .fixRoom)
            } label: {
                Text(LocalizedStringKey(words))
                    .font(.subheadline)
                    .frame(minHeight: 30)
            }
            .buttonStyle(.glass)
            .frame(minHeight: 44)
        }
    }
}

// MARK: - Help and people

/// Help, the directory and forms, one tap each: the person's own screens for them, as the website's Home lists them.
struct HelpAndPeopleSection: View {
    let screens: [AppArea.Screen]

    var body: some View {
        if !screens.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                SectionHeading("Help and people")
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(screens) { screen in
                        NavigationLink(value: Route.screen(screen)) {
                            Label(screen.title, systemImage: screen.symbol)
                                .multilineTextAlignment(.leading)
                                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                                .contentShape(Rectangle())
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 6)
                .frame(maxWidth: .infinity, alignment: .leading)
                .pane(radius: 18)
            }
        }
    }
}
