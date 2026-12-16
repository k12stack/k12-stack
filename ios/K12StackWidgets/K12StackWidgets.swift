import SwiftUI
import WidgetKit

/// The K12 Stack widgets: what is waiting on me and my open work orders on the Home Screen and Lock Screen, and a
/// technician's job in progress on the Lock Screen and in the Dynamic Island. Neither reaches the server: the app
/// hands them what it last read.
@main
struct K12StackWidgets: WidgetBundle {
    var body: some Widget {
        GlanceWidget()
        JobLiveActivity()
    }
}

/// The brand's colors, as the app's opening uses them.
enum WidgetInk {
    static let navy = Color(red: 0x14 / 255, green: 0x1A / 255, blue: 0x2B / 255)
    static let blue = Color(red: 0x00 / 255, green: 0x66 / 255, blue: 0xCC / 255)
    static let sky = Color(red: 0x38 / 255, green: 0xB6 / 255, blue: 0xFF / 255)
}
