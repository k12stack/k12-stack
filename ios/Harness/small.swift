import CoreGraphics
import Foundation
import ImageIO
// small IN OUT: a small JPEG without a color profile, under 3,000 bytes.
let a = CommandLine.arguments
let src = CGImageSourceCreateWithURL(URL(fileURLWithPath: a[1]) as CFURL, nil)!, im = CGImageSourceCreateImageAtIndex(src, 0, nil)!
for (edge, q) in [(230.0, 0.6), (230, 0.45), (230, 0.3), (200, 0.3), (200, 0.2), (170, 0.2), (150, 0.1)] {
    let z = edge / Double(max(im.width, im.height)), w = Int(Double(im.width) * z), h = Int(Double(im.height) * z)
    let c = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    c.interpolationQuality = .high; c.draw(im, in: CGRect(x: 0, y: 0, width: w, height: h))
    let d = NSMutableData(), o = CGImageDestinationCreateWithData(d, "public.jpeg" as CFString, 1, nil)!
    CGImageDestinationAddImage(o, c.makeImage()!, [kCGImageDestinationLossyCompressionQuality: q] as CFDictionary); CGImageDestinationFinalize(o)
    try! (d as Data).write(to: URL(fileURLWithPath: a[2])); if d.length < 3000 { break }
}
