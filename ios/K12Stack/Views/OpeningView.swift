import SwiftUI
import UIKit
import K12StackCore

/// The opening drawn in code, which plays when the opening film (`OpeningFilmView`) can't: three glass panes drop
/// into a stack (the K12 Stack mark), circuit traces light up out of it, the name comes in, and the whole picture
/// dissolves into the app's own backdrop.
///
/// It never holds anything up. The app loads underneath it, a tap goes straight through to the screen below,
/// VoiceOver never sees it, and it gives way at once when the person came in for something (a link, a
/// notification or a shortcut). While the app is still loading, the finished picture waits for it, for two
/// seconds at most. Reduce Motion shows the finished picture with a plain fade. Coming back from a quick switch
/// to another app skips it (`OpeningPlan`). Everything is drawn in code with the brand's own colors,
/// so there are no images, fonts or licenses to carry.
struct OpeningView: View {
    let style: OpeningStyle
    /// When it began. A time still to come holds the first frame (the plain backdrop) until then.
    let started: Date
    /// The app has finished loading, so the finished picture may fade.
    var ready: Bool = true
    var onFinish: () -> Void

    @Environment(\.colorScheme) private var scheme
    /// When the app finished loading, in seconds after the opening began.
    @State private var readyAt: TimeInterval?

    var body: some View {
        TimelineView(.animation) { timeline in
            scene(OpeningBeats.at(timeline.date.timeIntervalSince(started), style: style, readyAt: readyAt))
        }
        .onChange(of: ready, initial: true) { _, isReady in
            if isReady, readyAt == nil { readyAt = max(0, Date.now.timeIntervalSince(started)) }
        }
        .task(id: readyAt) {
            // Wait for the end, which moves earlier once the app is ready.
            let end = started.addingTimeInterval(OpeningPlan.ends(style, readyAt: readyAt))
            let wait = end.timeIntervalSinceNow
            guard wait < 3600 else { return }
            if wait > 0 { try? await Task.sleep(for: .seconds(wait)) }
            if !Task.isCancelled { onFinish() }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func scene(_ beats: OpeningBeats) -> some View {
        GeometryReader { geo in
            // Where the middle of the stack sits: a little above center, with the name under it.
            let center = CGPoint(x: geo.size.width / 2, y: geo.size.height / 2 - 52)
            ZStack {
                // The same backdrop as every screen, so when it fades the app is already there behind it.
                Backdrop()
                    .opacity(1 - beats.dissolve)
                OpeningTraces(progress: beats.traces, center: center,
                              reach: min(geo.size.width, geo.size.height) * 0.62,
                              ink: scheme == .dark ? BrandInk.sky : BrandInk.blue)
                    .opacity(1 - beats.dissolve)
                VStack(spacing: 22) {
                    OpeningStack(panes: beats.panes, turn: beats.turn, dark: scheme == .dark)
                    OpeningName(progress: beats.name, dark: scheme == .dark)
                }
                .scaleEffect(1 + 0.14 * beats.dissolve)
                .blur(radius: 10 * beats.dissolve)
                .opacity(1 - beats.dissolve)
                .position(x: geo.size.width / 2, y: geo.size.height / 2)
            }
        }
        .ignoresSafeArea()
    }
}

/// Decides whether the opening plays when the app starts or comes back.
@MainActor
enum OpeningGate {
    /// Set when the app was opened for something (a notification or a link), before the first screen is up.
    /// Cleared each time the app goes to the background.
    static var cameForSomething = false

    /// Reduce Motion is on, or the person turned off videos that play by themselves.
    private static var reduceMotion: Bool { UIAccessibility.isReduceMotionEnabled || !UIAccessibility.isVideoAutoplayEnabled }
    private static var film: Bool { OpeningFilm.file != nil }

    static func styleForThisLaunch() -> OpeningStyle {
        OpeningPlan.style(reduceMotion: reduceMotion, cameForSomething: cameForSomething, film: film)
    }

    static func styleOnReturn(away: TimeInterval) -> OpeningStyle {
        OpeningPlan.styleOnReturn(away: away, reduceMotion: reduceMotion, cameForSomething: cameForSomething, film: film)
    }
}

/// The brand's colors, from the app icon: navy for "K12", blue for "STACK", and the lighter sky blue the app
/// uses as its accent in dark mode.
enum BrandInk {
    static let navy = Color(red: 0x14 / 255, green: 0x1A / 255, blue: 0x2B / 255)
    static let blue = Color(red: 0x00 / 255, green: 0x66 / 255, blue: 0xCC / 255)
    static let sky = Color(red: 0x38 / 255, green: 0xB6 / 255, blue: 0xFF / 255)
}

/// Three glass panes, seen from above at an angle, that drop in from the bottom up and settle into a stack.
/// The stack turns slightly as it lands, so it reads as a solid thing in space rather than a flat drawing.
private struct OpeningStack: View {
    /// Top pane first, from 0 (not yet in) to 1 (in place); a little over 1 while a pane settles.
    let panes: [Double]
    let turn: Double
    let dark: Bool

    private static let spacing: CGFloat = 30

    var body: some View {
        ZStack {
            // A soft glow under the stack that grows as the bottom pane lands.
            Ellipse()
                .fill(RadialGradient(colors: [BrandInk.blue.opacity(dark ? 0.55 : 0.35), .clear],
                                     center: .center, startRadius: 0, endRadius: 120))
                .frame(width: 260, height: 110)
                .offset(y: Self.spacing + 34)
                .opacity(min(1, panes[2]))
            // Bottom pane drawn first, so each higher pane sits on top of the one below.
            ForEach([2, 1, 0], id: \.self) { index in
                OpeningPane(level: index, dark: dark)
                    .offset(y: CGFloat(index - 1) * Self.spacing)
                    .offset(y: -240 * (1 - panes[index]))
                    .opacity(min(1, max(0, panes[index] * 3)))
            }
        }
        .frame(width: 200, height: 176)
        .rotation3DEffect(.degrees(turn), axis: (x: 0, y: 1, z: 0), perspective: 0.45)
    }
}

/// One pane: a rounded square laid flat (turned 45 degrees and squashed), with an edge underneath so it has
/// thickness, a glassy gradient face, a bright rim, and on the top pane a few faint circuit lines.
private struct OpeningPane: View {
    /// 0 is the top pane, 2 the bottom.
    let level: Int
    let dark: Bool

    private var faceColors: [Color] {
        switch level {
        case 0: [BrandInk.sky.opacity(0.95), Color(red: 0.62, green: 0.86, blue: 1.0).opacity(0.85)]
        case 1: [BrandInk.blue.opacity(0.95), Color(red: 0.18, green: 0.55, blue: 0.92).opacity(0.9)]
        default: [BrandInk.navy.opacity(0.95), Color(red: 0.17, green: 0.24, blue: 0.38).opacity(0.95)]
        }
    }

    private var edgeColor: Color {
        switch level {
        case 0: Color(red: 0.10, green: 0.52, blue: 0.82)
        case 1: Color(red: 0.00, green: 0.30, blue: 0.62)
        default: Color(red: 0.04, green: 0.06, blue: 0.11)
        }
    }

    var body: some View {
        ZStack {
            laidFlat(face.fill(edgeColor))
                .offset(y: 11)
            laidFlat(
                face.fill(LinearGradient(colors: faceColors, startPoint: .topLeading, endPoint: .bottomTrailing))
                    .overlay(face.strokeBorder(LinearGradient(colors: [.white.opacity(0.85), .white.opacity(dark ? 0.15 : 0.05)],
                                                              startPoint: .topLeading, endPoint: .bottomTrailing),
                                               lineWidth: 1.5))
                    .overlay(alignment: .topLeading) {
                        // A glassy sheen across one corner.
                        face.fill(LinearGradient(colors: [.white.opacity(0.45), .clear], startPoint: .topLeading, endPoint: .center))
                            .blendMode(.screen)
                    }
                    .overlay {
                        if level == 0 { PaneCircuit().stroke(.white.opacity(0.55), style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round)) }
                    }
            )
        }
        .shadow(color: BrandInk.navy.opacity(dark ? 0.5 : 0.18), radius: 10, y: 8)
    }

    private var face: RoundedRectangle { RoundedRectangle(cornerRadius: 24, style: .continuous) }

    private func laidFlat(_ view: some View) -> some View {
        view
            .frame(width: 112, height: 112)
            .rotationEffect(.degrees(45))
            .scaleEffect(x: 1, y: 0.56)
    }
}

/// A few circuit lines with rings at their ends, for the top pane's face.
private struct PaneCircuit: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width, h = rect.height
        var path = Path()
        func ring(_ p: CGPoint) { path.addEllipse(in: CGRect(x: p.x - 4, y: p.y - 4, width: 8, height: 8)) }
        let a = CGPoint(x: w * 0.22, y: h * 0.30), b = CGPoint(x: w * 0.45, y: h * 0.30), c = CGPoint(x: w * 0.62, y: h * 0.47)
        path.move(to: CGPoint(x: a.x + 4, y: a.y)); path.addLine(to: b); path.addLine(to: c)
        ring(a)
        let d = CGPoint(x: w * 0.30, y: h * 0.72), e = CGPoint(x: w * 0.52, y: h * 0.72), f = CGPoint(x: w * 0.68, y: h * 0.56)
        path.move(to: CGPoint(x: d.x + 4, y: d.y)); path.addLine(to: e); path.addLine(to: f)
        ring(d)
        ring(CGPoint(x: w * 0.72, y: h * 0.52))
        return path
    }
}

/// Circuit traces that light up outward from under the stack, each bending once at 45 degrees like the
/// backdrop's pattern, with a bright spark at the leading end and a ring where it stops.
private struct OpeningTraces: View {
    let progress: Double
    let center: CGPoint
    let reach: CGFloat
    let ink: Color

    var body: some View {
        let progress = progress, center = center, reach = reach, ink = ink
        Canvas { context, _ in
            guard progress > 0 else { return }
            for (index, trace) in Self.traces.enumerated() {
                let points = trace.map { CGPoint(x: center.x + $0.x * reach, y: center.y + $0.y * reach) }
                // Each trace starts a little after the one before, so they spread out rather than all at once.
                let own = min(1, max(0, progress * 1.25 - Double(index) * 0.03))
                guard own > 0 else { continue }
                var line = Path()
                line.addLines(points)
                let lit = line.trimmedPath(from: 0, to: own)
                context.stroke(lit, with: .color(ink.opacity(0.18)), style: StrokeStyle(lineWidth: 6, lineCap: .round, lineJoin: .round))
                context.stroke(lit, with: .color(ink.opacity(0.75)), style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round))
                if own < 1, let head = Self.point(on: points, at: own) {
                    context.fill(Path(ellipseIn: CGRect(x: head.x - 7, y: head.y - 7, width: 14, height: 14)), with: .color(ink.opacity(0.25)))
                    context.fill(Path(ellipseIn: CGRect(x: head.x - 2.5, y: head.y - 2.5, width: 5, height: 5)), with: .color(.white))
                } else if let end = points.last {
                    context.stroke(Path(ellipseIn: CGRect(x: end.x - 4, y: end.y - 4, width: 8, height: 8)), with: .color(ink.opacity(0.8)), lineWidth: 1.5)
                }
            }
        }
        .allowsHitTesting(false)
    }

    /// The traces, in units of `reach` from the stack's middle. Each starts under the stack, runs out, and
    /// bends once.
    nonisolated private static let traces: [[CGPoint]] = {
        let d = 0.7071
        // (start direction, bend direction, first run, second run)
        let plan: [((Double, Double), (Double, Double), Double, Double)] = [
            ((1, 0), (d, -d), 0.40, 0.30),
            ((-1, 0), (-d, d), 0.42, 0.26),
            ((0, -1), (d, -d), 0.30, 0.28),
            ((0, 1), (-d, d), 0.34, 0.30),
            ((d, d), (1, 0), 0.30, 0.34),
            ((-d, -d), (-1, 0), 0.30, 0.30),
            ((d, -d), (0, -1), 0.28, 0.30),
            ((-d, d), (0, 1), 0.32, 0.26),
        ]
        return plan.map { start, bend, first, second in
            let p0 = CGPoint(x: start.0 * 0.18, y: start.1 * 0.18)
            let p1 = CGPoint(x: p0.x + start.0 * first, y: p0.y + start.1 * first)
            let p2 = CGPoint(x: p1.x + bend.0 * second, y: p1.y + bend.1 * second)
            return [p0, p1, p2]
        }
    }()

    /// The point a given share of the way along a line through these points.
    nonisolated static func point(on points: [CGPoint], at share: Double) -> CGPoint? {
        guard points.count > 1 else { return points.first }
        let lengths = zip(points, points.dropFirst()).map { hypot($1.x - $0.x, $1.y - $0.y) }
        var left = CGFloat(share) * lengths.reduce(0, +)
        for (index, length) in lengths.enumerated() {
            if left <= length, length > 0 {
                let t = left / length
                let a = points[index], b = points[index + 1]
                return CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t)
            }
            left -= length
        }
        return points.last
    }
}

/// The name, set like the app icon: "K12" heavy over a spaced-out "STACK" in brand blue. The letters of
/// "STACK" close up as the name comes in.
private struct OpeningName: View {
    let progress: Double
    let dark: Bool

    var body: some View {
        VStack(spacing: 0) {
            Text(verbatim: "K12")
                .font(.system(size: 48, weight: .black))
                .foregroundStyle(dark ? Color.white : BrandInk.navy)
            Text(verbatim: "STACK")
                .font(.system(size: 22, weight: .heavy))
                .tracking(5 + 12 * (1 - progress))
                .foregroundStyle(dark ? BrandInk.sky : BrandInk.blue)
        }
        .opacity(progress)
        .offset(y: 14 * (1 - progress))
        .blur(radius: 6 * (1 - progress))
    }
}

#Preview("Opening, light") {
    OpeningView(style: .animated, started: .now) {}
}

#Preview("Opening, dark") {
    OpeningView(style: .animated, started: .now) {}
        .preferredColorScheme(.dark)
}
