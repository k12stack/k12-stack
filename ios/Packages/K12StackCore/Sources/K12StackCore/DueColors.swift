import Foundation

/// How close a to-do is to its due date, for the colored edge of its card in the work list. Thomas, Dec 22: "If a
/// task is past due it should have a red hue to the edge of the glass cards. Yellow if they are due within 24 hours and
/// green if they have time to do." Each color comes with a word, so the meaning never rests on color alone. A to-do
/// with no due date has no color and no word.
public enum DueStatus: String, Sendable, Equatable, CaseIterable {
    case pastDue
    case dueSoon
    case onTrack

    /// The word shown beside the color, and read by VoiceOver.
    public var word: String {
        switch self {
        case .pastDue: return "Past due"
        case .dueSoon: return "Due soon"
        case .onTrack: return "On track"
        }
    }

    /// The color, by name: red, yellow or green.
    public var colorName: String {
        switch self {
        case .pastDue: return "red"
        case .dueSoon: return "yellow"
        case .onTrack: return "green"
        }
    }

    /// A shape as well as a color.
    public var symbol: String {
        switch self {
        case .pastDue: return "exclamationmark.circle.fill"
        case .dueSoon: return "clock.fill"
        case .onTrack: return "checkmark.circle.fill"
        }
    }

    /// The rule: past due once the deadline has come, due soon when it comes within the next 24 hours (24 hours
    /// exactly counts as soon), on track when it is further off. No deadline, no status.
    public static func of(deadline: Date?, now: Date = Date()) -> DueStatus? {
        guard let deadline else { return nil }
        if now >= deadline { return .pastDue }
        return deadline.timeIntervalSince(now) <= 24 * 60 * 60 ? .dueSoon : .onTrack
    }

    /// The moment a due the server gives runs out. A day alone (2026-12-22) is the whole of that day in the district's
    /// time zone, so it runs out when the next day begins there. A full time (2026-12-22T15:00:00Z) is that moment.
    public static func deadline(for due: String?, in zone: TimeZone) -> Date? {
        guard let due = due?.trimmingCharacters(in: .whitespacesAndNewlines), !due.isEmpty else { return nil }
        if due.count == 10, let day = startOfDay(due, in: zone) {
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = zone
            return calendar.date(byAdding: .day, value: 1, to: day)
        }
        return moment(due)
    }

    /// Both steps at once, for a due as the server gives it.
    public static func of(due: String?, in zone: TimeZone, now: Date = Date()) -> DueStatus? {
        of(deadline: deadline(for: due, in: zone), now: now)
    }

    /// "Dec 22" for a due of 2026-12-22, or nil when there is none.
    public static func dayWords(_ due: String?) -> String? {
        guard let due, due.count >= 10 else { return nil }
        let parts = due.prefix(10).split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3, (1...12).contains(parts[1]), (1...31).contains(parts[2]) else { return nil }
        let months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
        return "\(months[parts[1] - 1]) \(parts[2])"
    }

    /// The words on the card: "Past due · Dec 20". Nil when there is no due.
    public static func label(_ status: DueStatus?, due: String?) -> String? {
        guard let status else { return nil }
        guard let day = dayWords(due) else { return status.word }
        return "\(status.word) · \(day)"
    }

    static func startOfDay(_ day: String, in zone: TimeZone) -> Date? {
        let parts = day.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3, (1...12).contains(parts[1]), (1...31).contains(parts[2]) else { return nil }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        var pieces = DateComponents()
        pieces.year = parts[0]
        pieces.month = parts[1]
        pieces.day = parts[2]
        guard let date = calendar.date(from: pieces) else { return nil }
        // A date the calendar had to move (February 30) is not a real day.
        let back = calendar.dateComponents([.year, .month, .day], from: date)
        return back.year == parts[0] && back.month == parts[1] && back.day == parts[2] ? date : nil
    }

    static func moment(_ text: String) -> Date? {
        var iso = text.replacingOccurrences(of: " ", with: "T")
        if let dot = iso.firstIndex(of: "."), let end = iso[dot...].firstIndex(where: { !$0.isNumber && $0 != "." }) {
            iso.removeSubrange(dot..<end)
        }
        // Postgres writes an offset as +00 or +00:00.
        if Pattern.test("[+-]\\d{2}$", iso) { iso += ":00" }
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter.date(from: iso)
    }
}
