import SwiftUI

/// Tonearm in a tall rounded base: a black stepped pivot block, a thick chrome tube hanging from
/// its right end, and an angled headshell with a finger lift and a stylus.
/// It swings about the pivot onto the record when playing and drifts inward with the song.
/// Tap to play or pause.
struct TonearmView: View {
    let needleDown: Bool
    let progress: Double
    var onToggle: () -> Void

    private let pivotX: CGFloat = 0.66            // where the tube hangs, as a fraction of the width
    private let pivotY: CGFloat = 0.13            // and of the height

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            ZStack {
                base(w: w, h: h)
                arm(w: w, h: h)
                    .rotationEffect(.degrees(TonearmAngle.degrees(needleDown: needleDown, progress: progress)),
                                    anchor: UnitPoint(x: pivotX, y: pivotY))
                    .shadow(color: .black.opacity(0.42), radius: 5, x: 8, y: 11)
                    .animation(.spring(response: 0.75, dampingFraction: 0.78), value: needleDown)
                    .animation(.linear(duration: 0.6), value: progress)
            }
            .contentShape(Rectangle())
            .onTapGesture(perform: onToggle)
        }
    }

    /// The tall, softly translucent capsule the arm rests in.
    private func base(w: CGFloat, h: CGFloat) -> some View {
        Capsule(style: .continuous)
            .fill(LinearGradient(colors: [.white.opacity(0.10), .black.opacity(0.10)], startPoint: .top, endPoint: .bottom))
            .overlay(Capsule(style: .continuous).stroke(.white.opacity(0.14), lineWidth: 1.5))
            .shadow(color: .black.opacity(0.25), radius: 10, y: 6)
            .frame(width: w * 1.0, height: h * 0.36)
            .position(x: w * 0.56, y: h * 0.19)
    }

    private func arm(w: CGFloat, h: CGFloat) -> some View {
        ZStack {
            // Thick chrome tube: dark edges, bright core, thin glint.
            Rectangle()
                .fill(LinearGradient(stops: [
                    .init(color: Color(white: 0.30), location: 0.00), .init(color: Color(white: 0.78), location: 0.22),
                    .init(color: .white, location: 0.42), .init(color: Color(white: 0.62), location: 0.70),
                    .init(color: Color(white: 0.28), location: 1.00)],
                    startPoint: .leading, endPoint: .trailing))
                .overlay(Rectangle().fill(.white.opacity(0.7)).frame(width: w * 0.014).offset(x: -w * 0.02))
                .frame(width: w * 0.125, height: h * 0.64)
                .position(x: w * pivotX, y: h * (pivotY + 0.32))

            // Black pivot block with a lighter top face, stepped down on the left.
            ZStack {
                RoundedRectangle(cornerRadius: w * 0.05, style: .continuous)
                    .fill(Color.black)
                    .frame(width: w * 0.62, height: h * 0.072)
                RoundedRectangle(cornerRadius: w * 0.04, style: .continuous)
                    .fill(LinearGradient(colors: [Color(white: 0.34), Color(white: 0.14)], startPoint: .top, endPoint: .bottom))
                    .frame(width: w * 0.60, height: h * 0.026)
                    .offset(y: -h * 0.020)
                RoundedRectangle(cornerRadius: w * 0.03, style: .continuous)
                    .fill(Color.black)
                    .frame(width: w * 0.26, height: h * 0.05)
                    .offset(x: -w * 0.17, y: h * 0.050)
                Circle().fill(Color(white: 0.30)).frame(width: w * 0.045)       // small screw
                    .offset(x: w * 0.18)
            }
            .shadow(color: .black.opacity(0.3), radius: 2, y: 1)
            .position(x: w * 0.51, y: h * pivotY)

            headshell(w: w, h: h)
        }
    }

    /// Angled black headshell at the end of the tube, with a finger lift and a tiny stylus.
    /// Drawn in its own small frame so its path coordinates are local, then placed under the tube.
    private func headshell(w: CGFloat, h: CGFloat) -> some View {
        let fw = w * 0.34, fh = h * 0.17
        return ZStack {
            Path { p in
                p.move(to: CGPoint(x: fw * 0.14, y: fh * 0.06))
                p.addLine(to: CGPoint(x: fw * 0.82, y: fh * 0.12))
                p.addLine(to: CGPoint(x: fw * 0.76, y: fh * 0.80))
                p.addLine(to: CGPoint(x: fw * 0.06, y: fh * 0.72))
                p.closeSubpath()
            }
            .fill(LinearGradient(colors: [Color(white: 0.22), .black], startPoint: .topLeading, endPoint: .bottomTrailing))
            Path { p in                       // light edge along the top
                p.move(to: CGPoint(x: fw * 0.14, y: fh * 0.06)); p.addLine(to: CGPoint(x: fw * 0.82, y: fh * 0.12))
            }.stroke(.white.opacity(0.25), lineWidth: 1)
            // Finger lift.
            Path { p in
                p.move(to: CGPoint(x: fw * 0.82, y: fh * 0.18)); p.addLine(to: CGPoint(x: fw * 0.99, y: fh * 0.28))
                p.addLine(to: CGPoint(x: fw * 0.78, y: fh * 0.34)); p.closeSubpath()
            }.fill(Color(white: 0.12))
            // Stylus tip.
            RoundedRectangle(cornerRadius: 1).fill(Color(white: 0.82))
                .frame(width: fw * 0.10, height: fh * 0.16)
                .position(x: fw * 0.40, y: fh * 0.86)
        }
        .frame(width: fw, height: fh)
        .rotationEffect(.degrees(-14))
        // The tube ends at y = (pivotY + 0.64)h; the shell hangs from there.
        .position(x: w * pivotX - fw * 0.06, y: h * (pivotY + 0.64) + fh * 0.12)
    }
}
