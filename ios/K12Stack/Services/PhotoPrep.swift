import CryptoKit
import K12StackCore
import UIKit

/// A photo made ready to keep on a work order: redrawn, so nothing of the original file goes along (no place it
/// was taken, no camera details), at most 2,048 points on the long side, as a JPEG.
enum PhotoPrep {
    static func jpeg(from image: UIImage, longest side: CGFloat = 2048) -> Data? {
        let longest = max(image.size.width, image.size.height)
        guard longest > 0 else { return nil }
        let scale = longest > side ? side / longest : 1
        let size = CGSize(width: (image.size.width * scale).rounded(), height: (image.size.height * scale).rounded())
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let redrawn = UIGraphicsImageRenderer(size: size, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
        return redrawn.jpegData(compressionQuality: 0.75)
    }

    /// From a file's bytes: read at a smaller size directly (SharedPhoto), so a large original never fills memory.
    static func jpeg(from data: Data) -> Data? {
        SharedPhoto.jpeg(from: data) ?? UIImage(data: data).flatMap { jpeg(from: $0) }
    }

    static func sha256(_ data: Data) -> String {
        WorkOrderPhotos.hex(SHA256.hash(data: data))
    }
}
