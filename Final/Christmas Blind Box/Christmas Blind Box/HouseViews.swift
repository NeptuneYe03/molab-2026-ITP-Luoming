import SwiftUI
import UIKit

// MARK: - The house drawing (roof, walls, chimney, sun, wreath, ground)

struct HouseDrawing: View {
    let roofHeight: CGFloat
    let roofColor: Color

    var body: some View {
        Canvas { ctx, size in
            let W = size.width, H = size.height, top: CGFloat = 4, rh = roofHeight
            let inkLine = GraphicsContext.Shading.color(.ink)
            func edgeY(_ x: CGFloat) -> CGFloat { top + abs(x - W / 2) / (W / 2 + 6) * rh }

            // sun
            let sunCenter = CGPoint(x: 30, y: 16)
            ctx.fill(Path(ellipseIn: CGRect(x: sunCenter.x - 13, y: sunCenter.y - 12, width: 26, height: 24)),
                     with: .color(.mustard))
            var rays = Path()
            for k in 0..<10 {
                let a = CGFloat(k) / 10 * 2 * .pi
                rays.move(to: CGPoint(x: sunCenter.x + cos(a) * 18, y: sunCenter.y + sin(a) * 18))
                rays.addLine(to: CGPoint(x: sunCenter.x + cos(a) * 27, y: sunCenter.y + sin(a) * 27))
            }
            ctx.stroke(rays, with: inkLine, lineWidth: 1.3)

            // chimney (drawn first so the roof covers its base)
            let cx = W * 0.73, ct = edgeY(cx) - 28
            let chimney = Path(CGRect(x: cx, y: ct, width: 22, height: edgeY(cx) - ct + 14))
            ctx.fill(chimney, with: .color(roofColor == .mustard ? .terracotta : .mustard))
            ctx.stroke(chimney, with: inkLine, lineWidth: 1.5)
            var smoke = Path()
            smoke.move(to: CGPoint(x: cx + 11, y: ct - 4))
            smoke.addCurve(to: CGPoint(x: cx + 11, y: ct - 30),
                           control1: CGPoint(x: cx - 2, y: ct - 12), control2: CGPoint(x: cx + 24, y: ct - 20))
            ctx.stroke(smoke, with: inkLine, lineWidth: 1.3)

            // walls
            let walls = Path(CGRect(x: 10, y: rh - 2, width: W - 20, height: H - 8 - (rh - 2)))
            ctx.fill(walls, with: .color(.wall))
            ctx.stroke(walls, with: inkLine, lineWidth: 1.5)

            // roof
            var roof = Path()
            roof.move(to: CGPoint(x: -6, y: rh + 6))
            roof.addLine(to: CGPoint(x: W / 2, y: top))
            roof.addLine(to: CGPoint(x: W + 6, y: rh + 6))
            roof.closeSubpath()
            ctx.fill(roof, with: .color(roofColor))
            ctx.stroke(roof, with: inkLine, lineWidth: 1.5)

            // roof tiles (little scallops)
            var tiles = Path()
            for k in 1..<4 {
                let y = top + rh * CGFloat(k) / 4 + 3
                let half = (y - top) / rh * (W / 2 + 6) - 12
                var x = W / 2 - half
                while x < W / 2 + half - 14 {
                    tiles.move(to: CGPoint(x: x, y: y))
                    tiles.addQuadCurve(to: CGPoint(x: x + 16, y: y), control: CGPoint(x: x + 8, y: y + 7))
                    x += 16
                }
            }
            ctx.stroke(tiles, with: .color(.ink.opacity(0.5)), lineWidth: 1.1)

            // wreath
            let wy = top + rh * 0.6, wr = min(rh * 0.16, 17)
            let outer = Path(ellipseIn: CGRect(x: W / 2 - wr - 4, y: wy - wr - 4, width: 2 * (wr + 4), height: 2 * (wr + 4)))
            let inner = Path(ellipseIn: CGRect(x: W / 2 - wr + 4, y: wy - wr + 4, width: 2 * (wr - 4), height: 2 * (wr - 4)))
            ctx.fill(outer, with: .color(Color(hex: 0x2F5A46)))
            ctx.stroke(outer, with: inkLine, lineWidth: 1.3)
            ctx.fill(inner, with: .color(roofColor == .terracotta ? .mustard : .terracotta))
            ctx.stroke(inner, with: inkLine, lineWidth: 1.3)

            // ground
            var ground = Path()
            ground.move(to: CGPoint(x: -24, y: H - 8))
            ground.addLine(to: CGPoint(x: W + 24, y: H - 8))
            ctx.stroke(ground, with: inkLine, lineWidth: 1.5)
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Patterns on a closed door

struct LidPattern: View {
    let pattern: Int
    let color: Color
    let accent: Color

    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height, m = min(w, h)
            let nx = m * 0.42 + 8, ny = m * 0.36 + 6       // keep the number corner clear
            switch pattern {
            case 0: // polka dots
                var y: CGFloat = 8
                var row = 0
                while y < h {
                    var x: CGFloat = row % 2 == 0 ? 8 : 12.5
                    while x < w {
                        if x > nx || y > ny {
                            ctx.fill(Path(ellipseIn: CGRect(x: x - 1.5, y: y - 2, width: 3, height: 4)), with: .color(color))
                        }
                        x += 9
                    }
                    y += 9
                    row += 1
                }
            case 1: // wavy lines
                var p = Path()
                var y = max(ny + 4, h * 0.42)
                while y < h - 5 {
                    p.move(to: CGPoint(x: 7, y: y))
                    var x: CGFloat = 7
                    var up = true
                    while x < w - 9 {
                        p.addQuadCurve(to: CGPoint(x: x + 4, y: y), control: CGPoint(x: x + 2, y: y + (up ? -3.5 : 3.5)))
                        x += 4
                        up.toggle()
                    }
                    y += 7
                }
                ctx.stroke(p, with: .color(color), lineWidth: 1.1)
            case 2: // diagonal stripes
                var p = Path()
                var x = -h
                while x < w {
                    if x + h * 0.6 > nx {
                        p.move(to: CGPoint(x: x, y: h))
                        p.addLine(to: CGPoint(x: x + h, y: 0))
                    }
                    x += 8
                }
                ctx.stroke(p, with: .color(color.opacity(0.55)), lineWidth: 1)
            case 3: // ribbon
                let bw = max(5, m * 0.1), vx = w * 0.64, hy = h * 0.62
                let v = Path(CGRect(x: vx - bw / 2, y: -2, width: bw, height: h + 4))
                let hz = Path(CGRect(x: -2, y: hy - bw / 2, width: w + 4, height: bw))
                ctx.fill(v, with: .color(accent))
                ctx.fill(hz, with: .color(accent))
                ctx.stroke(v, with: .color(.ink), lineWidth: 1.1)
                ctx.stroke(hz, with: .color(.ink), lineWidth: 1.1)
            default: // little sun
                let r = m * 0.13
                let cx = max(nx + m * 0.12, w * 0.62), cy = max(h * 0.6, ny)
                ctx.fill(Path(ellipseIn: CGRect(x: cx - r, y: cy - r, width: 2 * r, height: 2 * r)), with: .color(.mustard))
                var rays = Path()
                for k in 0..<9 {
                    let a = CGFloat(k) / 9 * 2 * .pi
                    let r1 = r + 3, r2 = r + m * 0.12
                    rays.move(to: CGPoint(x: cx + cos(a) * r1, y: cy + sin(a) * r1))
                    rays.addLine(to: CGPoint(x: cx + cos(a) * r2, y: cy + sin(a) * r2))
                }
                ctx.stroke(rays, with: .color(color), lineWidth: 1.1)
            }
        }
    }
}

// MARK: - One door

struct DoorView: View {
    let style: DoorStyle
    let state: DoorState

    private var isOpen: Bool {
        if case .opened = state { return true }
        return false
    }

    private var photo: Photo? {
        switch state {
        case .empty: return nil
        case .mine(let p, _): return p
        case .closed(let p): return p
        case .opened(let p): return p
        }
    }

    var body: some View {
        GeometryReader { geo in
            let m = min(geo.size.width, geo.size.height)
            let fontSize = min(26, max(13, m * 0.3))
            let palette = Theme.doorPalette[style.palette]

            ZStack {
                if case .empty = state {
                    WobblyRect(seed: style.seed).fill(Color.white.opacity(0.35))
                    WobblyRect(seed: style.seed)
                        .stroke(Color.ink.opacity(0.6), style: StrokeStyle(lineWidth: 1.2, dash: [3, 4]))
                    Image(systemName: "plus")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(Color.ink.opacity(0.45))
                    numberLabel(size: fontSize, color: .ink).opacity(0.4)
                } else {
                    // inside: the photo, revealed when the lid flips up
                    ZStack(alignment: .bottomTrailing) {
                        Color.ink
                        if isOpen, let p = photo, let ui = ImageCache.image(for: p) {
                            Color.clear.overlay {
                                Image(uiImage: ui).resizable().scaledToFill()
                            }
                            .clipped()
                            InitialAvatar(name: p.uploaderName, size: 16).padding(3)
                        }
                    }
                    .clipped()
                    .padding(2)

                    // lid
                    ZStack {
                        WobblyRect(seed: style.seed).fill(palette.fill)
                        LidPattern(pattern: style.pattern,
                                   color: style.palette == 4 ? .cream : .ink,
                                   accent: style.palette == 3 ? .mustard : .lilac)
                            .clipped()
                            .padding(2)
                        numberLabel(size: fontSize, color: palette.ink)
                        if case .mine(_, let openers) = state {
                            mineBadge(openers.count)
                        }
                    }
                    .rotation3DEffect(.degrees(isOpen ? -118 : 0),
                                      axis: (x: 1, y: 0, z: 0), anchor: .top, perspective: 0.6)
                    .opacity(isOpen ? 0 : 1)

                    WobblyRect(seed: style.seed).stroke(Color.ink, lineWidth: 1.5)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .animation(.spring(response: 0.55, dampingFraction: 0.72), value: isOpen)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
        .accessibilityAddTraits(.isButton)
    }

    private func numberLabel(size: CGFloat, color: Color) -> some View {
        Text("\(style.number)")
            .font(Theme.title(size).weight(.semibold))
            .foregroundStyle(color)
            .padding(.leading, 6).padding(.top, 3)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func mineBadge(_ count: Int) -> some View {
        Text(count > 0 ? "you · \(count)✓" : "you")
            .font(.system(size: 9.5, weight: .medium))
            .foregroundStyle(Color.ink)
            .padding(.horizontal, 5).padding(.vertical, 2)
            .background(Capsule().fill(Color.cream))
            .overlay(Capsule().stroke(Color.ink, lineWidth: 1))
            .padding(3)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
    }

    private var accessibilityText: String {
        switch state {
        case .empty: return "Door \(style.number), empty"
        case .mine(_, let o): return "Door \(style.number), your photo, opened by \(o.count)"
        case .closed: return "Door \(style.number), a surprise from a friend"
        case .opened(let p): return "Door \(style.number), opened, from \(p.uploaderName)"
        }
    }
}

// MARK: - Polaroid card shown after opening a door

struct CardInfo: Identifiable {
    let id = UUID()
    let image: UIImage?
    let who: String
    let title: String
    let subtitle: String
}

struct PhotoCardView: View {
    let info: CardInfo
    let onClose: () -> Void
    @State private var shown = false

    var body: some View {
        ZStack {
            Color.ink.opacity(0.5)
                .ignoresSafeArea()
                .onTapGesture(perform: onClose)

            VStack(alignment: .leading, spacing: 0) {
                Color.ink
                    .aspectRatio(1, contentMode: .fit)
                    .overlay {
                        if let ui = info.image {
                            Image(uiImage: ui).resizable().scaledToFill()
                        }
                    }
                    .clipped()
                HStack(spacing: 8) {
                    InitialAvatar(name: info.who, size: 28)
                    Text(info.title).font(Theme.title(24)).foregroundStyle(Color.ink)
                }
                .padding(.top, 14)
                Text(info.subtitle)
                    .font(Theme.body(12))
                    .foregroundStyle(Color.softInk)
                    .padding(.top, 6).padding(.bottom, 14)
                Button(action: onClose) {
                    Text("Keep this memory").frame(maxWidth: .infinity)
                }
                .buttonStyle(PillButtonStyle(filled: true))
            }
            .padding(14)
            .background(Color.polaroid)
            .overlay(Rectangle().stroke(Color.ink, lineWidth: 1.5))
            .overlay(alignment: .top) {
                Rectangle()
                    .fill(Color.lilac.opacity(0.85))
                    .frame(width: 90, height: 26)
                    .rotationEffect(.degrees(3))
                    .offset(y: -13)
            }
            .frame(width: 300)
            .rotationEffect(.degrees(shown ? -2 : -8))
            .scaleEffect(shown ? 1 : 0.6)
        }
        .onAppear {
            withAnimation(.spring(response: 0.5, dampingFraction: 0.65)) { shown = true }
        }
    }
}
