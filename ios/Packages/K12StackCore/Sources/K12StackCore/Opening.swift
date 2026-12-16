import Foundation

/// The short animated opening the app shows when it starts, and when it stays out of the way.
///
/// It is decoration, so it never holds anything up: the app loads underneath it, a tap goes straight through it,
/// and it gives way at once when the person came in for something (a link, a notification, a shortcut).
public enum OpeningStyle: String, Sendable, Equatable {
    /// The full opening, about a second and a half.
    case animated
    /// Reduce Motion is on: the finished picture for a moment, then a quick fade, with nothing moving.
    case still
    /// Not shown at all.
    case skipped
}

public enum OpeningPlan {
    /// A relaunch within this long of the last opening is quick, so it is skipped.
    public static let quietSpell: TimeInterval = 15 * 60

    /// How long each style lasts, in seconds, before the app is fully showing.
    public static func length(_ style: OpeningStyle) -> TimeInterval {
        switch style {
        case .animated: 1.6
        case .still: 0.7
        case .skipped: 0
        }
    }

    /// Which opening to show on this launch.
    /// - Parameters:
    ///   - lastShown: when an opening last played on this phone, if ever.
    ///   - now: the time of this launch.
    ///   - reduceMotion: the person's Reduce Motion setting.
    ///   - cameForSomething: the app was opened from a link, a notification or a shortcut.
    public static func style(lastShown: Date?, now: Date, reduceMotion: Bool, cameForSomething: Bool) -> OpeningStyle {
        if cameForSomething { return .skipped }
        if let lastShown, now.timeIntervalSince(lastShown) >= 0, now.timeIntervalSince(lastShown) < quietSpell {
            return .skipped
        }
        return reduceMotion ? .still : .animated
    }
}

/// The timing of the animated opening, as plain numbers from 0 to 1, so the drawing code only reads them
/// and the beats can be checked without a screen.
public struct OpeningBeats: Sendable, Equatable {
    /// How far each of the three panes has dropped into place, top pane first.
    public var panes: [Double]
    /// How far the circuit traces have lit up from the stack.
    public var traces: Double
    /// How far the name has come in.
    public var name: Double
    /// How far the whole opening has dissolved into the app (0 is fully showing, 1 is gone).
    public var dissolve: Double
    /// The turn of the stack, in degrees, settling to face the person.
    public var turn: Double

    public static func at(_ seconds: TimeInterval, style: OpeningStyle) -> OpeningBeats {
        switch style {
        case .skipped:
            return OpeningBeats(panes: [1, 1, 1], traces: 1, name: 1, dissolve: 1, turn: 0)
        case .still:
            // Nothing moves: the finished picture, then a plain fade over the last quarter second.
            let fade = ease(progress(seconds, from: OpeningPlan.length(.still) - 0.25, to: OpeningPlan.length(.still)))
            return OpeningBeats(panes: [1, 1, 1], traces: 1, name: 1, dissolve: fade, turn: 0)
        case .animated:
            // The bottom pane lands first, so the stack builds upward: 0.00 to 0.55 seconds.
            let panes = (0..<3).map { index -> Double in
                let start = Double(2 - index) * 0.12
                return settle(progress(seconds, from: start, to: start + 0.42))
            }
            let traces = ease(progress(seconds, from: 0.30, to: 0.95))
            let name = ease(progress(seconds, from: 0.55, to: 1.00))
            let dissolve = ease(progress(seconds, from: 1.15, to: OpeningPlan.length(.animated)))
            let turn = -24 * (1 - ease(progress(seconds, from: 0, to: 1.05)))
            return OpeningBeats(panes: panes, traces: traces, name: name, dissolve: dissolve, turn: turn)
        }
    }

    static func progress(_ t: TimeInterval, from start: TimeInterval, to end: TimeInterval) -> Double {
        guard end > start else { return t >= end ? 1 : 0 }
        return min(1, max(0, (t - start) / (end - start)))
    }

    /// Smooth in and out.
    static func ease(_ x: Double) -> Double { x * x * (3 - 2 * x) }

    /// Quick out with a small overshoot, like a pane settling onto the one below it. Ends exactly at 1.
    static func settle(_ x: Double) -> Double {
        guard x > 0 else { return 0 }
        guard x < 1 else { return 1 }
        let c1 = 1.4, c3 = c1 + 1
        return 1 + c3 * pow(x - 1, 3) + c1 * pow(x - 1, 2)
    }
}
