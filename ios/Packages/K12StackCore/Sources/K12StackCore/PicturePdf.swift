import Foundation

// A PDF that holds pictures of pages and nothing else (0371): how a redacted record is made on the phone, exactly as the
// website makes it (app/picture-pdf.js). The phone draws each page as a picture, paints the marked boxes over it in the
// picture itself, and hands the pictures here. Nothing of the original file is copied: no words, fonts, layers, comments,
// attachments or file details, because there is no place in this file for any of them. The district's service builds the file again
// from its pictures and compares every byte before it sends one, so these bytes must match the website's.

public enum PicturePdf {
    public struct Page: Sendable, Equatable {
        /// A clean JPEG (clean), and the page's size in points.
        public var jpeg: Data
        public var width: Double
        public var height: Double

        public init(jpeg: Data, width: Double, height: Double) {
            self.jpeg = jpeg
            self.width = width
            self.height = height
        }
    }

    public enum Problem: Error, Equatable { case notAPicture, carriesMore, noPages }

    struct Segment { var marker: UInt8; var from: Int; var to: Int }

    /// Only what draws the picture. Comments, camera details, profiles and thumbnails are not kept.
    static func draws(_ m: UInt8) -> Bool {
        m == 0xDB || m == 0xC4 || m == 0xDD || m == 0xDA || (m >= 0xC0 && m <= 0xC2)
    }

    static func segments(_ b: [UInt8]) throws -> [Segment] {
        guard b.count > 4, b[0] == 0xFF, b[1] == 0xD8 else { throw Problem.notAPicture }
        var out: [Segment] = []
        var at = 2
        while true {
            guard at + 1 < b.count, b[at] == 0xFF else { throw Problem.notAPicture }
            let marker = b[at + 1]
            if marker == 0xD9 {
                out.append(Segment(marker: marker, from: at, to: at + 2))
                return out
            }
            guard at + 3 < b.count else { throw Problem.notAPicture }
            var to = at + 2 + (Int(b[at + 2]) << 8 | Int(b[at + 3]))
            if marker == 0xDA {
                // the picture's own data runs to the next marker
                while to + 1 < b.count && !(b[to] == 0xFF && b[to + 1] != 0 && !(b[to + 1] >= 0xD0 && b[to + 1] <= 0xD7)) { to += 1 }
            }
            guard to > at + 2, to < b.count else { throw Problem.notAPicture }
            out.append(Segment(marker: marker, from: at, to: to))
            at = to
        }
    }

    /// The same picture with everything but the picture taken out.
    public static func clean(_ jpeg: Data) throws -> Data {
        let b = [UInt8](jpeg)
        var out = Data([0xFF, 0xD8])
        for s in try segments(b) where draws(s.marker) || s.marker == 0xD9 { out.append(contentsOf: b[s.from..<s.to]) }
        return out
    }

    /// A clean picture's size in dots. Throws when it holds anything but the picture.
    public static func size(_ jpeg: Data) throws -> (width: Int, height: Int) {
        let b = [UInt8](jpeg)
        var size: (width: Int, height: Int)?
        var end = 0
        for s in try segments(b) {
            guard draws(s.marker) || s.marker == 0xD9 else { throw Problem.carriesMore }
            if s.marker >= 0xC0 && s.marker <= 0xC2 {
                guard size == nil, s.to - s.from >= 10, b[s.from + 4] == 8, b[s.from + 9] == 3 else { throw Problem.notAPicture }
                size = (width: Int(b[s.from + 7]) << 8 | Int(b[s.from + 8]), height: Int(b[s.from + 5]) << 8 | Int(b[s.from + 6]))
            }
            end = s.to
        }
        guard let size, size.width > 0, size.height > 0 else { throw Problem.notAPicture }
        guard end == b.count else { throw Problem.carriesMore }
        return size
    }

    /// A number as the website writes it: two decimals at most, and none when it is whole.
    static func number(_ n: Double) -> String {
        let r = (n * 100).rounded() / 100
        return r == r.rounded() ? String(Int(r)) : String(r)
    }

    /// The file's bytes. The same pages always give the same bytes.
    public static func build(_ pages: [Page]) throws -> Data {
        guard !pages.isEmpty else { throw Problem.noPages }
        var out = Data()
        var offsets: [Int] = []
        func say(_ s: String) { out.append(contentsOf: Array(s.utf8)) }
        func object(_ n: Int, _ s: String) {
            offsets.append(out.count)
            say("\(n) 0 obj\n" + s)
        }
        say("%PDF-1.4\n%")
        out.append(contentsOf: [0xE2, 0xE3, 0xCF, 0xD3, 0x0A] as [UInt8])
        object(1, "<< /Type /Catalog /Pages 2 0 R >>\nendobj\n")
        let kids = pages.indices.map { "\(3 + $0 * 3) 0 R" }.joined(separator: " ")
        object(2, "<< /Type /Pages /Count \(pages.count) /Kids [\(kids)] >>\nendobj\n")
        for (i, page) in pages.enumerated() {
            let n = 3 + i * 3
            let w = number(page.width)
            let h = number(page.height)
            let dots = try size(page.jpeg)
            let draw = "q \(w) 0 0 \(h) 0 0 cm /P Do Q"
            object(n, "<< /Type /Page /Parent 2 0 R /MediaBox [0 0 \(w) \(h)] /Resources << /XObject << /P \(n + 1) 0 R >> >> /Contents \(n + 2) 0 R >>\nendobj\n")
            object(n + 1, "<< /Type /XObject /Subtype /Image /Width \(dots.width) /Height \(dots.height) /ColorSpace /DeviceRGB /BitsPerComponent 8 /Filter /DCTDecode /Length \(page.jpeg.count) >>\nstream\n")
            out.append(page.jpeg)
            say("\nendstream\nendobj\n")
            object(n + 2, "<< /Length \(draw.utf8.count) >>\nstream\n\(draw)\nendstream\nendobj\n")
        }
        let start = out.count
        let count = offsets.count + 1
        var table = "xref\n0 \(count)\n0000000000 65535 f \n"
        for offset in offsets {
            let digits = String(offset)
            table += String(repeating: "0", count: max(0, 10 - digits.count)) + digits + " 00000 n \n"
        }
        say(table + "trailer\n<< /Size \(count) /Root 1 0 R >>\nstartxref\n\(start)\n%%EOF\n")
        return out
    }
}
