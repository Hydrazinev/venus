import SwiftUI

/// The tonearm as one flat, bent stroke. It swings onto the record when playing and follows the groove inward
/// with the song. Tap to play or pause. Centred on its pivot.
struct TonearmView: View {
    let radius: CGFloat             // of the record
    let color: Color
    let needleDown: Bool
    let progress: Double
    var onToggle: () -> Void

    var body: some View {
        let reach = radius * ArmGeometry.length
        Arm().fill(color)
            .contentShape(Arm(thickness: 3.6))          // easier to hit than it looks
            .onTapGesture(perform: onToggle)
            .frame(width: reach * 2.2, height: reach * 2.2)
            .rotationEffect(.degrees(ArmGeometry.degrees(needleDown: needleDown, progress: progress)))
            .animation(.spring(response: 0.75, dampingFraction: 0.78), value: needleDown)
            .animation(.linear(duration: 0.6), value: progress)
            .accessibilityElement().accessibilityAddTraits(.isButton)
            .accessibilityLabel(needleDown ? "Pause" : "Play")
            .accessibilityAction(.default, onToggle)
    }

    /// Hanging straight down from the middle of the frame.
    private struct Arm: Shape {
        var thickness: CGFloat = 1
        func path(in rect: CGRect) -> Path {
            let l = rect.width / 2.2, c = CGPoint(x: rect.midX, y: rect.midY)
            let elbow = CGPoint(x: c.x + l * 0.13, y: c.y + l * 0.617), tip = CGPoint(x: c.x, y: c.y + l)
            var line = Path()
            line.move(to: c); line.addLine(to: elbow); line.addLine(to: tip)
            var p = line.strokedPath(StrokeStyle(lineWidth: l * 0.036 * thickness, lineJoin: .round))
            let hub = l * 0.085 * max(1, thickness / 2)
            p = p.union(Path(ellipseIn: CGRect(x: c.x - hub, y: c.y - hub, width: hub * 2, height: hub * 2)))
            let angle = atan2(tip.y - elbow.y, tip.x - elbow.x)
            let head = Path(CGRect(x: -l * 0.085, y: -l * 0.038 * thickness, width: l * 0.13, height: l * 0.076 * thickness))
                .applying(CGAffineTransform(translationX: tip.x, y: tip.y).rotated(by: angle))
            return p.union(head)
        }
    }
}
