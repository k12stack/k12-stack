import Foundation

/// The short animated opening the app shows each time it opens, and when it stays out of the way.
///
/// It covers the app while it loads, but it never holds anything up: the app loads underneath it, a tap ends it,
/// and it gives way at once when the person came in for something (a link, a notification, a shortcut).
public enum OpeningStyle: String, Sendable, Equatable {
    /// The five-second 3D film: loose blocks lock into one stack, students stand on top of it, then the name.
    case film
    /// The opening drawn in code, about two and a half seconds. It stands in when the film can't play.
    case animated
    /// Reduce Motion is on: the finished picture for a moment, then a quick fade, with nothing moving.
    case still
    /// Not shown at all.
    case skipped
}

public enum OpeningPlan {
    /// How much slower than its first version the opening plays. 1.5 makes the full opening 2.4 seconds.
    /// This one number sets the length: every beat below scales with it.
    public static let pace: Double = 1.5

    /// Coming back to the app within this long of leaving it is a quick switch, so the opening does not play.
    public static let quickSwitch: TimeInterval = 10

    /// The longest the drawn opening's finished picture waits for the app to finish loading before it fades anyway.
    public static let longestWait: TimeInterval = 2

    /// The film is long enough for most loads, so its last picture waits only this much longer.
    public static let longestWaitAfterFilm: TimeInterval = 1

    /// If the film has not shown its first picture by now, the drawn opening plays instead. The first play after the
    /// phone restarts can take about a second.
    public static let filmPatience: TimeInterval = 1.5

    private static func longestWait(_ style: OpeningStyle) -> TimeInterval {
        style == .film ? longestWaitAfterFilm : longestWait
    }

    /// When the opening starts to fade, in seconds, if the app is ready by then.
    public static func fadeStarts(_ style: OpeningStyle) -> TimeInterval {
        switch style {
        case .film: 4.4
        case .animated: 1.15 * pace
        case .still: 0.45 * pace
        case .skipped: 0
        }
    }

    /// How long the fade itself takes.
    public static func fadeLength(_ style: OpeningStyle) -> TimeInterval {
        switch style {
        case .film: 0.6
        case .animated: 0.45 * pace
        case .still: 0.25 * pace
        case .skipped: 0
        }
    }

    /// How long each style lasts, in seconds, when the app is ready before the fade.
    public static func length(_ style: OpeningStyle) -> TimeInterval {
        fadeStarts(style) + fadeLength(style)
    }

    /// When the fade starts, given when the app finished loading (seconds after the opening began; nil while it
    /// is still loading). The finished picture waits for the app, but only for a moment (`longestWait`).
    public static func fadeStarts(_ style: OpeningStyle, readyAt: TimeInterval?) -> TimeInterval {
        let earliest = fadeStarts(style)
        guard style != .skipped else { return 0 }
        return min(earliest + longestWait(style), max(earliest, readyAt ?? .infinity))
    }

    /// When the opening is fully gone, given when the app finished loading.
    public static func ends(_ style: OpeningStyle, readyAt: TimeInterval?) -> TimeInterval {
        style == .skipped ? 0 : fadeStarts(style, readyAt: readyAt) + fadeLength(style)
    }

    /// Which opening to show when the app starts.
    /// - Parameters:
    ///   - reduceMotion: the person's Reduce Motion setting.
    ///   - cameForSomething: the app was opened from a link, a notification or a shortcut.
    ///   - film: the film is in the app and may play.
    public static func style(reduceMotion: Bool, cameForSomething: Bool, film: Bool = true) -> OpeningStyle {
        if cameForSomething { return .skipped }
        if reduceMotion { return .still }
        return film ? .film : .animated
    }

    /// Which opening to show when the person comes back to the app after it was in the background.
    /// - Parameter away: how long the app was in the background.
    public static func styleOnReturn(away: TimeInterval, reduceMotion: Bool, cameForSomething: Bool, film: Bool = true) -> OpeningStyle {
        if away >= 0, away < quickSwitch { return .skipped }
        return style(reduceMotion: reduceMotion, cameForSomething: cameForSomething, film: film)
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

    /// The picture `seconds` after the opening began.
    /// - Parameter readyAt: when the app finished loading, in seconds after the opening began; nil while it is
    ///   still loading. Until then the finished picture stays up (see `OpeningPlan.fadeStarts(_:readyAt:)`).
    public static func at(_ seconds: TimeInterval, style: OpeningStyle, readyAt: TimeInterval? = 0) -> OpeningBeats {
        let fade = ease(progress(seconds, from: OpeningPlan.fadeStarts(style, readyAt: readyAt),
                                 to: OpeningPlan.fadeStarts(style, readyAt: readyAt) + OpeningPlan.fadeLength(style)))
        switch style {
        case .skipped:
            return OpeningBeats(panes: [1, 1, 1], traces: 1, name: 1, dissolve: 1, turn: 0)
        case .film, .still:
            // The film carries its own motion, so only its fade is timed here. In the still version nothing
            // moves at all: the finished picture, then a plain fade.
            return OpeningBeats(panes: [1, 1, 1], traces: 1, name: 1, dissolve: fade, turn: 0)
        case .animated:
            // The beats below are written for the first, quicker version; `pace` stretches them evenly.
            let t = seconds / OpeningPlan.pace
            // The bottom pane lands first, so the stack builds upward.
            let panes = (0..<3).map { index -> Double in
                let start = Double(2 - index) * 0.12
                return settle(progress(t, from: start, to: start + 0.42))
            }
            let traces = ease(progress(t, from: 0.30, to: 0.95))
            let name = ease(progress(t, from: 0.55, to: 1.00))
            let turn = -24 * (1 - ease(progress(t, from: 0, to: 1.05)))
            return OpeningBeats(panes: panes, traces: traces, name: name, dissolve: fade, turn: turn)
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

/// Where the film sits on a screen. It is one portrait film (9 by 16) with everything that matters in the middle,
/// and it runs out into plain night at its edges, so any screen can show it whole: a phone is filled edge to edge,
/// and on an iPad or in a narrow window the edges melt into the same night.
public struct OpeningFilmFrame: Sendable, Equatable {
    public var width: Double
    public var height: Double
    /// The film stops short of the screen's sides, so its left and right edges are softened.
    public var softSides: Bool
    /// The film stops short of the screen's top and bottom, so those edges are softened.
    public var softEnds: Bool

    /// Width over height of the film.
    public static let shape: Double = 9.0 / 16.0
    /// The share of the film's width, in the middle, that must always show: the name and the stack.
    public static let mustShow: Double = 0.78
    /// How far the film may be enlarged past the top and bottom of a wide screen; that part is empty night.
    public static let enlarge: Double = 1.15

    public static func fitting(width: Double, height: Double) -> OpeningFilmFrame {
        guard width > 0, height > 0 else { return OpeningFilmFrame(width: 0, height: 0, softSides: false, softEnds: false) }
        let filmHeight = width / height <= shape
            ? min(height, width / mustShow / shape)    // a phone, or a narrower window
            : min(height * enlarge, width / shape)     // an iPad or a phone on its side
        let filmWidth = filmHeight * shape
        return OpeningFilmFrame(width: filmWidth, height: filmHeight,
                                softSides: filmWidth < width - 0.5, softEnds: filmHeight < height - 0.5)
    }
}
