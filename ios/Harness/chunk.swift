import CoreGraphics
import Foundation
import ImageIO
// chunk IN OUTDIR: one readable JPEG (under 28,000 bytes) as base64 pieces of 3,900 characters.
let a = CommandLine.arguments
let src = CGImageSourceCreateWithURL(URL(fileURLWithPath: a[1]) as CFURL, nil)!, im = CGImageSourceCreateImageAtIndex(src, 0, nil)!
for (edge, q) in [(900.0, 0.4), (800, 0.3), (700, 0.25), (600, 0.2), (500, 0.15)] {
    let z = edge / Double(max(im.width, im.height)), w = Int(Double(im.width) * z), h = Int(Double(im.height) * z)
    let c = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    c.interpolationQuality = .high; c.draw(im, in: CGRect(x: 0, y: 0, width: w, height: h))
    let d = NSMutableData(), o = CGImageDestinationCreateWithData(d, "public.jpeg" as CFString, 1, nil)!
    CGImageDestinationAddImage(o, c.makeImage()!, [kCGImageDestinationLossyCompressionQuality: q] as CFDictionary); CGImageDestinationFinalize(o)
    guard d.length < 28000 else { continue }
    var s = Substring((d as Data).base64EncodedString()), n = 0
    while !s.isEmpty { print("::notice title=piece \(n)::\(s.prefix(3900))"); s = s.dropFirst(3900); n += 1 }
    break
}
