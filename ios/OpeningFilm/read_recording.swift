// Reads a simulator recording of the app opening and notes how bright the screen was, twice a second, so a pull
// request shows in plain numbers that the film ran and gave way to the app. Used by .github/workflows/ios.yml.
// Usage: swift read_recording.swift opening-light.mp4 "iPhone, light"
import AVFoundation
import CoreGraphics

let arguments = CommandLine.arguments
guard arguments.count == 3 else { fatalError("Give a recording and a name for it") }
let asset = AVURLAsset(url: URL(fileURLWithPath: arguments[1]))
let length = try await asset.load(.duration).seconds
let generator = AVAssetImageGenerator(asset: asset)
generator.appliesPreferredTrackTransform = true
generator.maximumSize = CGSize(width: 180, height: 180)
generator.requestedTimeToleranceBefore = CMTime(value: 1, timescale: 10)
generator.requestedTimeToleranceAfter = CMTime(value: 1, timescale: 10)

/// The average red, green and blue of part of the picture (0 to 1 across and down).
func average(_ image: CGImage, _ part: CGRect) -> (red: Int, green: Int, blue: Int) {
    let box = CGRect(x: part.minX * Double(image.width), y: part.minY * Double(image.height),
                     width: part.width * Double(image.width), height: part.height * Double(image.height))
    var pixel: [UInt8] = [0, 0, 0, 0]
    guard let piece = image.cropping(to: box),
          let context = CGContext(data: &pixel, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                                  space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return (0, 0, 0) }
    context.interpolationQuality = .high
    context.draw(piece, in: CGRect(x: 0, y: 0, width: 1, height: 1))
    return (Int(pixel[0]), Int(pixel[1]), Int(pixel[2]))
}

var notes: [String] = []
for step in stride(from: 0.0, to: length, by: 0.5) {
    guard let image = try? await generator.image(at: CMTime(seconds: step, preferredTimescale: 600)).image else { continue }
    let foot = average(image, CGRect(x: 0.1, y: 0.88, width: 0.8, height: 0.08))      // plain night while the film plays
    let name = average(image, CGRect(x: 0.38, y: 0.56, width: 0.24, height: 0.12))    // where "K12" stands
    notes.append("\(step)s \(foot.red).\(foot.green).\(foot.blue)/\(name.red).\(name.green).\(name.blue)")
}
print("::notice title=Opening on \(arguments[2])::time, color at the foot of the screen / where the name stands: \(notes.joined(separator: ", "))")
