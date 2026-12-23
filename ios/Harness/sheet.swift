import CoreGraphics
import Foundation
import ImageIO
// sheet OUT COLUMNS IN...: the pictures side by side in rows.
let a = CommandLine.arguments, cols = Int(a[2])!, ims = a.dropFirst(3).map { p -> CGImage? in CGImageSourceCreateWithURL(URL(fileURLWithPath: p) as CFURL, nil).flatMap { CGImageSourceCreateImageAtIndex($0, 0, nil) } }
let first = ims.compactMap { $0 }.first!, w = 300, h = 300 * first.height / first.width, rows = (ims.count + cols - 1) / cols
let c = CGContext(data: nil, width: (w + 8) * cols, height: (h + 8) * rows, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
c.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1)); c.fill(CGRect(x: 0, y: 0, width: c.width, height: c.height)); c.interpolationQuality = .high
for (i, im) in ims.enumerated() { if let im { c.draw(im, in: CGRect(x: (i % cols) * (w + 8) + 4, y: (rows - 1 - i / cols) * (h + 8) + 4, width: w, height: h)) } }
let o = CGImageDestinationCreateWithURL(URL(fileURLWithPath: a[1]) as CFURL, "public.png" as CFString, 1, nil)!; CGImageDestinationAddImage(o, c.makeImage()!, nil); CGImageDestinationFinalize(o)
