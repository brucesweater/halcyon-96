import SwiftUI

/// Control Panel > Display > CRT Screen: scan lines, a dark edge, a little glare and a slow
/// rolling band, like looking at a 1996 monitor. Drawn on top of everything, never touched.
struct CRTOverlay: View {
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        ZStack {
            Canvas { ctx, size in
                // Scan lines: one dark line every three points.
                var lines = Path()
                var y: CGFloat = 0
                while y < size.height {
                    lines.addRect(CGRect(x: 0, y: y, width: size.width, height: 1))
                    y += 3
                }
                ctx.fill(lines, with: .color(.black.opacity(0.17)))
                // The tube is darker toward its edges and corners.
                let c = CGPoint(x: size.width / 2, y: size.height / 2)
                let r = hypot(size.width, size.height) / 2
                ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .radialGradient(
                    Gradient(colors: [.clear, .clear, .black.opacity(0.18), .black.opacity(0.5)]), center: c, startRadius: 0, endRadius: r))
                // Glare on the glass.
                ctx.fill(Path(ellipseIn: CGRect(x: -size.width * 0.3, y: -size.height * 0.2, width: size.width * 0.9, height: size.height * 0.5)),
                         with: .radialGradient(Gradient(colors: [.white.opacity(0.07), .clear]), center: CGPoint(x: size.width * 0.15, y: size.height * 0.05),
                                               startRadius: 0, endRadius: size.width * 0.6))
            }
            // The band rolls slowly, so 12 frames a second do. It rests with Reduce Motion (no
            // flicker either) and moves once a second in Low Power Mode.
            TimelineView(PacedSchedule(paused: still) { Pace.calm ? 1 : 1.0 / 12 }) { tl in
                let t = tl.date.timeIntervalSinceReferenceDate
                GeometryReader { geo in
                    let h = geo.size.height
                    let y = CGFloat((t / 7).truncatingRemainder(dividingBy: 1)) * (h + 160) - 80
                    LinearGradient(colors: [.clear, .white.opacity(0.05), .clear], startPoint: .top, endPoint: .bottom)
                        .frame(height: 120)
                        .offset(y: y)
                    // A faint flicker.
                    Color.white.opacity(Int(t * 15) % 7 == 0 ? 0.015 : 0)
                }
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}

/// The picture popping on (a bright line opening up) or off (shrinking to a dot).
struct CRTPower: View {
    let on: Bool
    let start: Date
    static let length = 0.55

    var body: some View {
        TimelineView(.animation) { tl in
            let k = min(1, tl.date.timeIntervalSince(start) / Self.length)
            Canvas { ctx, size in
                let c = CGPoint(x: size.width / 2, y: size.height / 2)
                if on {
                    // Black with a white line that opens into the picture.
                    let open = min(1, k * 1.6)
                    let h = max(2, size.height * open * open)
                    var hole = ctx
                    hole.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.black.opacity(1 - max(0, (k - 0.6) / 0.4))))
                    hole.blendMode = .destinationOut
                    hole.fill(Path(CGRect(x: 0, y: c.y - h / 2, width: size.width, height: h)), with: .color(.white))
                    if k < 0.5 {
                        ctx.fill(Path(CGRect(x: 0, y: c.y - h / 2 - 1, width: size.width, height: min(h, 4))), with: .color(.white.opacity(1 - k * 2)))
                    }
                } else {
                    // The picture squashes into a line, then a dot, then nothing.
                    ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.black))
                    let h = max(2, size.height * (1 - min(1, k * 2.2)))
                    let w = k < 0.45 ? size.width : max(3, size.width * (1 - (k - 0.45) / 0.4))
                    ctx.fill(Path(CGRect(x: c.x - w / 2, y: c.y - h / 2, width: w, height: h)), with: .color(.white.opacity(k < 0.9 ? 0.9 : (1 - k) * 9)))
                }
            }
            .compositingGroup()
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}
