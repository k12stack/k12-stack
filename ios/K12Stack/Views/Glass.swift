import K12StackCore
import SwiftUI

/// The look every screen shares, so items read apart at a glance and the app stays simple:
/// - a soft colored backdrop behind each screen, with a faint circuit pattern, so glass has something to show through;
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
                ZStack {
                    LinearGradient(colors: scheme == .dark ? Self.dark : Self.light,
                                   startPoint: .topLeading, endPoint: .bottomTrailing)
                    CircuitPattern(ink: scheme == .dark ? Color.white.opacity(0.07) : Color(red: 0.15, green: 0.25, blue: 0.55).opacity(0.09))
                }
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

/// A faint pattern of circuit lines behind everything: thin traces that bend at 45 degrees and end in a small ring,
/// over a dot grid. Drawn in code at very low contrast, the same on every launch, and fading out toward the bottom
/// of the screen where the work is, so it adds texture without drawing the eye.
struct CircuitPattern: View {
    let ink: Color

    var body: some View {
        Canvas(rendersAsynchronously: false) { context, size in
            Self.draw(in: &context, size: size, ink: ink)
        }
        .mask(LinearGradient(colors: [.black, .black.opacity(0.55), .black.opacity(0.2)], startPoint: .top, endPoint: .bottom))
        .allowsHitTesting(false)
    }

    nonisolated static func draw(in context: inout GraphicsContext, size: CGSize, ink: Color) {
        let step: CGFloat = 28
        let columns = Int(size.width / step) + 2
        let rows = Int(size.height / step) + 2
        guard columns > 1, rows > 1 else { return }
        func point(_ column: Int, _ row: Int) -> CGPoint { CGPoint(x: CGFloat(column) * step, y: CGFloat(row) * step) }

        // The dot grid, fainter than the traces.
        var dots = Path()
        for column in 0..<columns {
            for row in 0..<rows {
                let p = point(column, row)
                dots.addEllipse(in: CGRect(x: p.x - 0.75, y: p.y - 0.75, width: 1.5, height: 1.5))
            }
        }
        context.fill(dots, with: .color(ink.opacity(0.6)))

        // The traces: a fixed seed, so the pattern never jumps between launches or reloads.
        var random = SeededRandom(seed: 0x4B31_3253)
        let moves = [(1, 0), (1, 1), (0, 1), (-1, 1), (-1, 0), (-1, -1), (0, -1), (1, -1)]
        var traces = Path()
        var ends = Path()
        for _ in 0..<max(6, columns * rows / 10) {
            var column = random.next(below: columns)
            var row = random.next(below: rows)
            var heading = random.next(below: 4) * 2 // start straight across or straight down
            traces.move(to: point(column, row))
            ends.addEllipse(in: CGRect(x: point(column, row).x - 2.5, y: point(column, row).y - 2.5, width: 5, height: 5))
            for _ in 0..<(3 + random.next(below: 5)) {
                if random.next(below: 4) == 0 { heading = (heading + (random.next(below: 2) == 0 ? 1 : 7)) % 8 }
                column += moves[heading].0
                row += moves[heading].1
                traces.addLine(to: point(column, row))
            }
            ends.addEllipse(in: CGRect(x: point(column, row).x - 2.5, y: point(column, row).y - 2.5, width: 5, height: 5))
        }
        context.stroke(traces, with: .color(ink), style: StrokeStyle(lineWidth: 1, lineCap: .round, lineJoin: .round))
        context.stroke(ends, with: .color(ink), lineWidth: 1)
    }
}

/// A small fixed-seed generator for the pattern; not for anything that needs real randomness.
struct SeededRandom {
    private var state: UInt64

    init(seed: UInt64) { state = seed }

    mutating func next(below limit: Int) -> Int {
        state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
        return Int((state >> 33) % UInt64(max(limit, 1)))
    }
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
/// A to-do's row carries its due color on its edge (0299).
struct RowPane: View {
    var due: DueStatus? = nil
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        Group {
            if reduceTransparency || contrast == .increased {
                Color(.secondarySystemGroupedBackground)
            } else {
                Rectangle().fill(.regularMaterial)
            }
        }
        .dueEdge(due, radius: 12)
    }
}

// MARK: How close a to-do is to its due date (Thomas, Dec 22)

extension DueStatus {
    /// Red when past due, yellow when due within 24 hours, green when there is time.
    var color: Color {
        switch self {
        case .pastDue: return .red
        case .dueSoon: return .yellow
        case .onTrack: return .green
        }
    }
}

/// A hue on the edge of a to-do's card: a colored rim with a soft glow inside it. With Increase Contrast the rim is
/// solid and wider, with no glow. The word beside it (DueBadge) carries the meaning, so nothing rests on color alone.
struct DueEdge: ViewModifier {
    let status: DueStatus?
    var radius: CGFloat

    @Environment(\.colorSchemeContrast) private var contrast

    func body(content: Content) -> some View {
        if let status {
            let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
            content.overlay {
                ZStack {
                    if contrast != .increased {
                        shape.strokeBorder(status.color.opacity(0.35), lineWidth: 6).blur(radius: 3)
                    }
                    shape.strokeBorder(status.color.opacity(contrast == .increased ? 1 : 0.85), lineWidth: contrast == .increased ? 3 : 1.5)
                }
                .clipShape(shape)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
        } else {
            content
        }
    }
}

/// The word that goes with the color: "Past due · Dec 20", "Due soon · Dec 22" or "On track · Dec 29".
struct DueBadge: View {
    let status: DueStatus
    let due: String?

    var body: some View {
        Label {
            Text(DueStatus.label(status, due: due) ?? status.word)
        } icon: {
            Image(systemName: status.symbol)
                .foregroundStyle(status.color)
        }
        .font(.caption.weight(.semibold))
        .foregroundStyle(.primary)
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(status.color.opacity(0.18), in: Capsule())
        .overlay(Capsule().strokeBorder(status.color.opacity(0.6), lineWidth: 1))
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

    /// A to-do's due color on the edge of its card (0299). Nil: no due date, no color.
    func dueEdge(_ status: DueStatus?, radius: CGFloat = 20) -> some View {
        modifier(DueEdge(status: status, radius: radius))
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
