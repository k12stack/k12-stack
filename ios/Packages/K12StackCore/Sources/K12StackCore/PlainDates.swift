import Foundation

/// Dates a person names in plain words ("tomorrow", "Friday", "December 18"), soonest first, as 2026-12-18.
public enum PlainDates {
    static let months = ["jan", "feb", "mar", "apr", "may", "jun", "jul", "aug", "sep", "oct", "nov", "dec"]
    static let days = ["sunday", "monday", "tuesday", "wednesday", "thursday", "friday", "saturday"]

    public static func found(in text: String, today: Date = Date(), calendar: Calendar = .current) -> [String] {
        let pattern = "\\b(today|tomorrow|sunday|monday|tuesday|wednesday|thursday|friday|saturday|"
            + "(?:jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec)[a-z]*\\.?\\s+\\d{1,2}|\\d{4}-\\d{2}-\\d{2})\\b"
        let start = calendar.startOfDay(for: today)
        var out: [String] = []
        for match in Pattern.all(pattern, text) {
            guard match.count > 1, let raw = match[1] else { continue }
            let word = raw.lowercased()
            if Pattern.test("^\\d{4}-", word) {
                out.append(word)
                continue
            }
            var day: Date? = start
            if word == "tomorrow" {
                day = calendar.date(byAdding: .day, value: 1, to: start)
            } else if let wanted = days.firstIndex(of: word) {
                let current = calendar.component(.weekday, from: start) - 1
                var ahead = (wanted - current + 7) % 7
                if ahead == 0 { ahead = 7 }
                day = calendar.date(byAdding: .day, value: ahead, to: start)
            } else if word != "today" {
                guard let month = months.firstIndex(of: String(word.prefix(3))),
                      let digits = Pattern.first("\\d+", word)?.first ?? nil,
                      let number = Int(digits)
                else { continue }
                var parts = DateComponents()
                parts.year = calendar.component(.year, from: start)
                parts.month = month + 1
                parts.day = number
                day = calendar.date(from: parts)
                if let found = day, found < start {
                    parts.year = (parts.year ?? 0) + 1
                    day = calendar.date(from: parts)
                }
            }
            if let day { out.append(iso(day, calendar)) }
        }
        return out.sorted()
    }

    static func iso(_ date: Date, _ calendar: Calendar) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }
}
