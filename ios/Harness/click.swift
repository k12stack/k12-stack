import CoreGraphics
import Foundation
let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? []
if let w = list.first(where: { ($0[kCGWindowOwnerName as String] as? String) == "Harness" && ($0[kCGWindowLayer as String] as? Int) == 0 }), let b = CGRect(dictionaryRepresentation: w[kCGWindowBounds as String] as! CFDictionary) {
    let p = CGPoint(x: b.midX, y: b.midY)
    for t in [CGEventType.mouseMoved, .leftMouseDown, .leftMouseUp] { CGEvent(mouseEventSource: nil, mouseType: t, mouseCursorPosition: p, mouseButton: .left)?.post(tap: .cghidEventTap); usleep(60000) }
}
