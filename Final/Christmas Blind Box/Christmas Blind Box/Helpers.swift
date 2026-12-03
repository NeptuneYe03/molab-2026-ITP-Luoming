import SwiftUI
import UIKit
import ImageIO

// MARK: - Repeatable randomness (same room → same door colours every time)

struct SeededRandom: RandomNumberGenerator {
    private var state: UInt64
    init(seed: UInt64) { state = seed &+ 0x9E37_79B9_7F4A_7C15 }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    /// 0...1
    mutating func unit() -> CGFloat {
        CGFloat(Double(next() >> 11) / Double(UInt64(1) << 53))
    }
}

extension String {
    /// Stable across launches (Swift's hashValue is not).
    var stableHash: UInt64 {
        var h: UInt64 = 14_695_981_039_346_656_037
        for byte in utf8 { h = (h ^ UInt64(byte)) &* 1_099_511_628_211 }
        return h
    }
}

// MARK: - Door grid: 20 doors on a 6 × 8 grid

struct GridSpan {
    let col: Int, row: Int, w: Int, h: Int
}

struct DoorStyle {
    let number: Int
    let palette: Int
    let pattern: Int
    let seed: UInt64
}

enum DoorLayout {
    /// [column, row, width, height] — same table as the web prototype.
    private static let table: [[Int]] = [
        [1,1,2,2],[3,1,1,1],[4,1,2,1],[6,1,1,2],[3,2,3,1],[1,3,1,1],[2,3,2,2],[4,3,1,1],
        [5,3,2,1],[1,4,1,2],[4,4,3,1],[2,5,3,1],[5,5,2,2],[1,6,1,1],[2,6,2,1],[4,6,1,2],
        [1,7,2,2],[3,7,1,2],[5,7,2,1],[4,8,3,1]
    ]
    static let spans: [GridSpan] = table.map { GridSpan(col: $0[0], row: $0[1], w: $0[2], h: $0[3]) }

    static func styles(for roomId: String) -> [DoorStyle] {
        let base = roomId.stableHash
        var g = SeededRandom(seed: base)
        var numbers = Array(1...Config.doorCount)
        numbers.shuffle(using: &g)
        return (0..<Config.doorCount).map { i in
            DoorStyle(number: numbers[i],
                      palette: Int(g.next() % 5),
                      pattern: Int(g.next() % 5),
                      seed: base &+ UInt64(i) &* 97)
        }
    }
}

private struct DoorSpanKey: LayoutValueKey {
    static let defaultValue = GridSpan(col: 1, row: 1, w: 1, h: 1)
}

extension View {
    func gridSpan(_ span: GridSpan) -> some View { layoutValue(key: DoorSpanKey.self, value: span) }
}

/// Places each door by its GridSpan. Fills whatever space it is given.
struct DoorGridLayout: Layout {
    var columns = 6
    var rows = 8
    var gap: CGFloat = 5

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        proposal.replacingUnspecifiedDimensions(by: CGSize(width: 320, height: 420))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let cellW = (bounds.width - gap * CGFloat(columns - 1)) / CGFloat(columns)
        let cellH = (bounds.height - gap * CGFloat(rows - 1)) / CGFloat(rows)
        for view in subviews {
            let s = view[DoorSpanKey.self]
            let x = bounds.minX + CGFloat(s.col - 1) * (cellW + gap)
            let y = bounds.minY + CGFloat(s.row - 1) * (cellH + gap)
            let w = CGFloat(s.w) * cellW + CGFloat(s.w - 1) * gap
            let h = CGFloat(s.h) * cellH + CGFloat(s.h - 1) * gap
            view.place(at: CGPoint(x: x, y: y), anchor: .topLeading,
                       proposal: ProposedViewSize(width: w, height: h))
        }
    }
}

// MARK: - Hand-drawn rectangle (slightly wobbly edges)

struct WobblyRect: Shape {
    var seed: UInt64
    var jitter: CGFloat = 1.1

    func path(in rect: CGRect) -> Path {
        var g = SeededRandom(seed: seed)
        let r = rect.insetBy(dx: 1, dy: 1)
        let corners = [CGPoint(x: r.minX, y: r.minY), CGPoint(x: r.maxX, y: r.minY),
                       CGPoint(x: r.maxX, y: r.maxY), CGPoint(x: r.minX, y: r.maxY)]
        func jit(_ p: CGPoint) -> CGPoint {
            CGPoint(x: p.x + (g.unit() - 0.5) * 2 * jitter, y: p.y + (g.unit() - 0.5) * 2 * jitter)
        }
        var path = Path()
        let start = jit(corners[0])
        path.move(to: start)
        for i in 1...4 {
            let a = corners[i - 1]
            let b = corners[i % 4]
            let mid = CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2)
            let end = i == 4 ? start : jit(b)
            path.addQuadCurve(to: end, control: jit(mid))
        }
        path.closeSubpath()
        return path
    }
}

// MARK: - Images

@MainActor
enum ImageCache {
    private static let cache = NSCache<NSString, UIImage>()

    static func image(for photo: Photo) -> UIImage? {
        let key = photo.id as NSString
        if let hit = cache.object(forKey: key) { return hit }
        guard let image = UIImage(data: photo.imageData) else { return nil }
        cache.setObject(image, forKey: key)
        return image
    }
}

enum ImageTools {
    /// Shrinks to ~800px on the long side and returns JPEG data (well under 1 MB,
    /// so it can later be stored directly in a Firestore document).
    static func prepare(_ data: Data, maxSide: CGFloat = 800) -> Data? {
        guard let image = UIImage(data: data) else { return nil }
        let scale = min(1, maxSide / max(image.size.width, image.size.height))
        let size = CGSize(width: (image.size.width * scale).rounded(),
                          height: (image.size.height * scale).rounded())
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let resized = UIGraphicsImageRenderer(size: size, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
        guard var jpeg = resized.jpegData(compressionQuality: 0.7) else { return nil }
        if jpeg.count > 700_000, let smaller = resized.jpegData(compressionQuality: 0.5) { jpeg = smaller }
        return jpeg
    }

    /// Reads the "date taken" from the photo's EXIF data, if it has one.
    static func takenDate(_ data: Data) -> Date? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let exif = props[kCGImagePropertyExifDictionary] as? [CFString: Any],
              let text = exif[kCGImagePropertyExifDateTimeOriginal] as? String else { return nil }
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy:MM:dd HH:mm:ss"
        return f.date(from: text)
    }
}
