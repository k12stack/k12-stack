import Foundation

/// The website's screens the phone has natively and the person may open (my_app_areas, 0272), grouped by the stack each
/// belongs to and called what the website calls it (Thomas, 2026-12-22: "Let's call it Stacks instead of areas"). Each
/// screen is named by the website's own stack and menu name (stacks/manifest.js), so the two stay in step.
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

    /// The person's stacks, by name. The server groups the screens its own way (Payroll apart from the rest of Business
    /// and Finance), so they are put together by stack here. A stack this app doesn't know yet keeps the server's name.
    public static func list(_ json: JSONValue) -> [AppArea] {
        var names: [String: String] = [:]
        var found: [String: [Screen]] = [:]
        for row in json.array ?? [] {
            guard let area = row["area"]?.string else { continue }
            for s in row["screens"]?.array ?? [] {
                guard let stack = s["stack"]?.string, let screen = s["screen"]?.string else { continue }
                if names[stack] == nil { names[stack] = stackNames[stack] ?? area }
                found[stack, default: []].append(Screen(stack: stack, screen: screen, title: s["title"]?.string ?? screen,
                                                        symbol: s["symbol"]?.string ?? "square.grid.2x2"))
            }
        }
        return found.map { stack, screens in
            // The work first, then the two screens every stack ends with
            let last = screens.filter { shared.contains($0.screen) }
            return AppArea(name: names[stack] ?? stack, screens: screens.filter { !shared.contains($0.screen) } + last)
        }
        .sorted { $0.name < $1.name }
    }

    private static let shared: Set<String> = ["Settings", "Import"]

    /// What the website calls each stack. app/tests/ios.test.mjs fails when this and stacks/manifest.js differ.
    static let stackNames: [String: String] = [
        "work_orders": "Work Order",
        "facility_rentals": "Facility Rental",
        "projects": "Project Management",
        "energy": "Energy Management",
        "transportation": "Transportation",
        "safety": "Safety and Security",
        "business_office": "Business and Finance",
        "planning_funding": "Planning and Funding",
        "hr": "Human Resource",
        "campus": "Employee",
        "learning": "Teaching and Learning",
        "student_records": "Student Records",
        "elevate": "Elevate",
        "technology": "Information Technology",
        "governance": "Board and Governance",
        "public_information": "Public Information",
        "communications": "Communications",
    ]
    // end of stack names
}
