import Foundation

/// The website's screens the phone has natively and the person may open (my_app_areas, 0272), grouped as the person
/// sees them: Payroll, then each area as it comes to the phone. Each screen is named by the website's own stack and
/// menu name (stacks/manifest.js), so the two stay in step.
public struct AppArea: Sendable, Equatable, Identifiable {
    public struct Screen: Sendable, Equatable, Identifiable, Hashable {
        public var stack: String
        public var screen: String
        public var title: String
        public var symbol: String
        public var id: String { "\(stack)/\(screen)" }

        public init(stack: String, screen: String, title: String, symbol: String) {
            self.stack = stack
            self.screen = screen
            self.title = title
            self.symbol = symbol
        }
    }

    public var name: String
    public var screens: [Screen]
    public var id: String { name }

    public static func list(_ json: JSONValue) -> [AppArea] {
        (json.array ?? []).compactMap { row in
            guard let name = row["area"]?.string else { return nil }
            let screens: [Screen] = (row["screens"]?.array ?? []).compactMap { s in
                guard let stack = s["stack"]?.string, let screen = s["screen"]?.string else { return nil }
                return Screen(stack: stack, screen: screen, title: s["title"]?.string ?? screen, symbol: s["symbol"]?.string ?? "square.grid.2x2")
            }
            return screens.isEmpty ? nil : AppArea(name: name, screens: screens)
        }
    }
}
