import CoreGraphics
let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? []
let mine = list.filter { ($0[kCGWindowOwnerName as String] as? String) == "Harness" && ($0[kCGWindowLayer as String] as? Int) == 0 }
print(mine.first?[kCGWindowNumber as String] as? Int ?? 0)
