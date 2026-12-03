import SwiftUI
import UIKit

extension Color {
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255)
    }
    static let cream = Color(hex: 0xF3EAD9)
    static let ink = Color(hex: 0x1E2B25)
    static let mustard = Color(hex: 0xEBB95E)
    static let terracotta = Color(hex: 0xDC7F62)
    static let lilac = Color(hex: 0xC4A6D8)
    static let sage = Color(hex: 0x9FC2A9)
    static let paper = Color(hex: 0xF8F1E3)
    static let wall = Color(hex: 0xEAD9BD)
    static let softInk = Color(hex: 0x5D6A62)
    static let polaroid = Color(hex: 0xFBF6EC)
}

enum Theme {
    // If you add the Fraunces / Poppins fonts to the project they are used;
    // otherwise the app falls back to Apple's serif (New York) and system fonts.
    private static let hasFraunces = UIFont(name: "Fraunces", size: 12) != nil
    private static let hasPoppins = UIFont(name: "Poppins", size: 12) != nil

    static func title(_ size: CGFloat) -> Font {
        hasFraunces ? .custom("Fraunces", size: size) : .system(size: size, weight: .medium, design: .serif)
    }
    static func body(_ size: CGFloat) -> Font {
        hasPoppins ? .custom("Poppins", size: size) : .system(size: size)
    }

    /// Door lid colours: (fill, number colour)
    static let doorPalette: [(fill: Color, ink: Color)] = [
        (.paper, .ink), (.mustard, .ink), (.terracotta, .ink), (.lilac, .ink), (.ink, .cream)
    ]
    static let roofs: [Color] = [.terracotta, .lilac, .mustard, Color(hex: 0x7FA58D)]
}

struct PillButtonStyle: ButtonStyle {
    var filled = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Theme.body(15).weight(.medium))
            .padding(.horizontal, 16)
            .frame(minHeight: 48)
            .foregroundStyle(filled ? Color.cream : Color.ink)
            .background(Capsule().fill(filled ? Color.ink : Color.clear))
            .overlay(Capsule().stroke(Color.ink, lineWidth: 1.5))
            .contentShape(Capsule())
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
    }
}

struct InitialAvatar: View {
    let name: String
    var size: CGFloat = 30

    var body: some View {
        let colors: [Color] = [.lilac, .mustard, .sage, .terracotta]
        let color = colors[Int(name.stableHash % UInt64(colors.count))]
        Text(String(name.prefix(1)).uppercased())
            .font(.system(size: size * 0.42, weight: .medium))
            .foregroundStyle(Color.ink)
            .frame(width: size, height: size)
            .background(Circle().fill(color))
            .overlay(Circle().stroke(Color.ink, lineWidth: size > 20 ? 1.5 : 1))
    }
}

struct ToastView: View {
    let text: String

    var body: some View {
        Text(text)
            .font(Theme.body(13))
            .foregroundStyle(Color.cream)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 16).padding(.vertical, 10)
            .background(Capsule().fill(Color.ink))
            .padding(.horizontal, 24)
            .transition(.move(edge: .bottom).combined(with: .opacity))
    }
}
