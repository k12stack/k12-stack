import Foundation
import ImageIO
import UIKit

/// A photo shared to K12 Stack from Photos (or any app's Share sheet), handed from the Share extension to the app.
/// The extension makes it smaller and redraws it, so nothing of the original file goes along (not where it was
/// taken, not the camera), and leaves it in the shared group's inbox. The app takes it once, opens a new work order
/// with it and deletes it. Nothing leaves the phone until the person sends the work order.
enum SharedPhoto {
    /// The longest side, in pixels, of a photo kept on a work order.
    static let longestSide = 2048

    static var inbox: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: SharedGroup.identifier)?
            .appendingPathComponent("inbox", isDirectory: true)
            .appendingPathComponent("photo.jpg", isDirectory: false)
    }

    /// A JPEG at most `longestSide` on the long side, read without loading the whole original into memory.
    static func jpeg(from data: Data) -> Data? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: longestSide,
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        return UIImage(cgImage: image).jpegData(compressionQuality: 0.75)
    }

    /// Leaves a photo for the app. Returns false when this build has no shared group or it could not be saved.
    @discardableResult
    static func leave(_ jpeg: Data) -> Bool {
        guard let inbox else { return false }
        do {
            try FileManager.default.createDirectory(at: inbox.deletingLastPathComponent(), withIntermediateDirectories: true)
            try jpeg.write(to: inbox, options: [.atomic, .completeFileProtection])
            return true
        } catch {
            return false
        }
    }

    /// Takes the waiting photo, once: it is deleted as it is read.
    static func take() -> Data? {
        guard let inbox, let data = try? Data(contentsOf: inbox) else { return nil }
        try? FileManager.default.removeItem(at: inbox)
        return data
    }

    /// Drops a waiting photo, for example on signing out.
    static func forget() {
        guard let inbox else { return }
        try? FileManager.default.removeItem(at: inbox)
    }
}
