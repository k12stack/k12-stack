import SwiftUI

/// The look every screen shares, so items read apart at a glance and the app stays simple:
/// - a soft colored backdrop behind each screen, so glass has something to show through;
/// - each item on its own pane of Apple's Liquid Glass;
/// - in lists, every other line shaded, so a long card is easy to follow across.
/// With Reduce Transparency or Increase Contrast on, the backdrop is plain and every pane is solid with an edge,
/// so nothing depends on seeing through glass.

/// The backdrop behind a screen.
struct Backdrop: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Group {
            if reduceTransparency || contrast == .increased {
                Color(.systemGroupedBackground)
            } else {
                LinearGradient(colors: scheme == .dark ? Self.dark : Self.light,
                               startPoint: .topLeading, endPoint: .bottomTrailing)
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }

    private static let light = [
        Color(red: 0.88, green: 0.93, blue: 1.00),
        Color(red: 0.94, green: 0.91, blue: 0.99),
        Color(red: 0.89, green: 0.97, blue: 0.95),
    ]
    private static let dark = [
        Color(red: 0.05, green: 0.08, blue: 0.17),
        Color(red: 0.10, green: 0.07, blue: 0.17),
        Color(red: 0.03, green: 0.12, blue: 0.13),
    ]
}

/// One item on its own pane: Liquid Glass, or a solid card with an edge when transparency is turned down.
struct Pane: ViewModifier {
    var radius: CGFloat
    var tint: Color?

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        if reduceTransparency || contrast == .increased {
            content
                .background(Color(.secondarySystemGroupedBackground), in: shape)
                .overlay(shape.strokeBorder(Color.primary.opacity(contrast == .increased ? 0.5 : 0.15), lineWidth: 1))
        } else if let tint {
            content.glassEffect(.regular.tint(tint.opacity(0.2)), in: shape)
        } else {
            content.glassEffect(.regular, in: shape)
        }
    }
}

/// The background of one row in a list: frosted glass over the backdrop, or solid when transparency is turned down.
struct RowPane: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        if reduceTransparency || contrast == .increased {
            Color(.secondarySystemGroupedBackground)
        } else {
            Rectangle().fill(.regularMaterial)
        }
    }
}

/// The rows of a list, each on its own pane.
struct GlassRows<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        Group { content }
            .listRowBackground(RowPane())
    }
}

/// Every other line of a card, lightly shaded.
struct Stripe: ViewModifier {
    let index: Int

    func body(content: Content) -> some View {
        content
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .background(index.isMultiple(of: 2) ? Color.primary.opacity(0.06) : Color.clear,
                        in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}

extension View {
    /// Puts this item on its own glass pane.
    func pane(radius: CGFloat = 20, tint: Color? = nil) -> some View {
        modifier(Pane(radius: radius, tint: tint))
    }

    /// Shades this line when it is one of every other line.
    func stripe(_ index: Int) -> some View {
        modifier(Stripe(index: index))
    }

    /// A list or form on the shared backdrop, its rows spaced apart so each stands on its own.
    func glassList() -> some View {
        self
            .scrollContentBackground(.hidden)
            .listRowSpacing(8)
            .background(Backdrop())
    }
}
