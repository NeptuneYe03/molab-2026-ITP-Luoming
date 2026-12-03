import SwiftUI
import UIKit

// Developer-only test pictures, drawn in code so you don't need real photos.

@MainActor
enum SampleArt {
    static func jpeg(_ index: Int) -> Data? {
        let renderer = ImageRenderer(content: SampleArtView(index: index).frame(width: 400, height: 400))
        renderer.scale = 1
        return renderer.uiImage?.jpegData(compressionQuality: 0.8)
    }
}

struct SampleArtView: View {
    let index: Int

    private static let symbols = ["sun.max.fill", "gift.fill", "cup.and.saucer.fill", "tree.fill",
                                  "snowflake", "moon.stars.fill", "star.fill", "house.fill"]
    private static let backgrounds: [Color] = [Color(hex: 0xE4DDF0), .cream, Color(hex: 0xF6DCCF),
                                               Color(hex: 0xF6E6C4), .ink, Color(hex: 0xDCE8DF)]

    var body: some View {
        let bg = Self.backgrounds[index % Self.backgrounds.count]
        let dark = bg == .ink
        ZStack {
            bg
            Image(systemName: Self.symbols[index % Self.symbols.count])
                .font(.system(size: 150, weight: .light))
                .symbolRenderingMode(.palette)
                .foregroundStyle(dark ? Color.cream : Color.ink, Color.mustard)
            VStack {
                Spacer()
                Text("Sample \(index + 1)")
                    .font(.system(size: 22, weight: .medium, design: .serif))
                    .foregroundStyle(dark ? Color.cream : Color.ink)
                    .padding(.bottom, 24)
            }
        }
    }
}

extension RoomStore {
    /// Developer: adds two test friends to the room and 8 photos from them.
    func fillWithSamples(roomId: String) {
        let testers = [Member(id: "test-ana", name: "Test Ana"), Member(id: "test-ben", name: "Test Ben")]
        for t in testers { _ = try? joinRoom(code: roomId, me: t) }
        for i in 0..<8 {
            guard let data = SampleArt.jpeg(i) else { continue }
            let date = Calendar.current.date(from: DateComponents(year: 2016 + i, month: 12, day: 24))
            addPhoto(roomId: roomId, imageData: data, takenAt: date, by: testers[i % 2])
        }
    }
}
