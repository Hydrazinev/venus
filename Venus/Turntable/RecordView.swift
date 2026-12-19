import SwiftUI

/// The record as a flat print: the cover's color, a label with the song and artist in the middle, the title along the edge.
/// The label turns with the record and the title stays readable. Put a finger on the record and turn it by hand: it stops
/// under the finger and follows it, and the turns are reported so the song can move.
struct RecordView: View {
    let title: String
    var artist = ""
    let colors: PosterColors
    let isSpinning: Bool
    var titleSpan = 122.0
    var onRollStart: () -> Void = {}
    var onRoll: (Double) -> Void = { _ in }         // degrees turned since the last touch (clockwise positive)
    var onRollEnd: () -> Void = {}
    var onRollCancel: () -> Void = {}               // it turned out to be a flick, not a roll
    var onFlick: (PlaybackCommand) -> Void = { _ in }   // a quick flick across the record: change song
    @State private var clock = SpinClock()
    @State private var lastTouch: CGPoint?
    @State private var touchBegan: Date?
    @State private var rolled = 0.0                  // degrees turned during this touch, to put back after a flick
    @Environment(\.rollTravel) private var rollTravel      // sideways travel during a song change

    var body: some View {
        GeometryReader { geo in
            let d = min(geo.size.width, geo.size.height)
            ZStack {
                Circle().fill(colors.record.color)
                grooves(size: d)
                TimelineView(.animation) { ctx in
                    label(size: d).rotationEffect(.degrees(clock.angle(at: ctx.date, spinning: isSpinning)
                                                           + RollMotion.degrees(forTravel: Double(rollTravel), radius: Double(d) / 2)))
                }
                ArcTitle(title: title, radius: d / 2, color: colors.title.color, span: titleSpan)
            }
            .frame(width: d, height: d)
            .contentShape(Circle())
            // Takes priority over the screen's swipe, so turning the record never changes the song.
            .highPriorityGesture(roll(center: CGPoint(x: d / 2, y: d / 2)))
        }
        .aspectRatio(1, contentMode: .fit)
    }

    private func roll(center: CGPoint) -> some Gesture {
        DragGesture(minimumDistance: 3)
            .onChanged { value in
                // A finger right on the centre hole would swing the record wildly from tiny movements.
                let fromCentre = hypot(value.location.x - center.x, value.location.y - center.y)
                if lastTouch != nil, fromCentre < center.x * 0.12 { return }
                if let previous = lastTouch {
                    let delta = AngleDelta.between(previous: previous, current: value.location, center: center)
                    clock.nudge(delta)
                    rolled += delta
                    onRoll(delta)
                } else {
                    clock.holding = true               // the record stops under the finger
                    touchBegan = Date()
                    rolled = 0
                    onRollStart()
                }
                lastTouch = value.location
            }
            .onEnded { value in
                let elapsed = touchBegan.map { Date().timeIntervalSince($0) } ?? .nan
                lastTouch = nil
                touchBegan = nil
                clock.holding = false                  // and spins up again from where it was left
                if let flick = SwipeNavigation.flickCommand(translation: value.translation, duration: elapsed) {
                    clock.nudge(-rolled)               // it was a flick: put the record back where it was
                    rolled = 0
                    onRollCancel()
                    onFlick(flick)
                } else {
                    rolled = 0
                    onRollEnd()
                }
            }
    }

    // MARK: Disc

    /// The part that turns: a label in the cover's pale (or, on a night poster, dark) tint with a cream rim, the song and
    /// artist printed on it, and a silver spindle in the middle, like a real record.
    private func label(size d: CGFloat) -> some View {
        typealias RGB = ArtworkPalette.RGB
        let l = d * 0.46, fill = colors.title
        let ink: Color = PosterColors.contrast(fill, RGB(r: 1, g: 1, b: 1)) > PosterColors.contrast(fill, RGB(r: 0.07, g: 0.07, b: 0.07))
            ? .white : Color(white: 0.08)
        return ZStack {
            Circle().fill(fill.color)
            Circle().strokeBorder(Color(white: 0.96), lineWidth: d * 0.011)
            Circle().stroke(ink.opacity(0.28), lineWidth: max(1, d * 0.002)).frame(width: l * 0.86)
            Text(title)
                .font(VenusType.display(l * 0.17)).lineLimit(2).minimumScaleFactor(0.5).multilineTextAlignment(.center)
                .foregroundStyle(ink)
                .frame(width: l * 0.70, height: l * 0.30, alignment: .bottom).offset(y: -l * 0.20)
            Text(artist.uppercased())
                .font(VenusType.text(l * 0.066, strong: true)).tracking(l * 0.012)
                .lineLimit(2).minimumScaleFactor(0.5).multilineTextAlignment(.center)
                .foregroundStyle(ink.opacity(0.85))
                .frame(width: l * 0.66, height: l * 0.20, alignment: .top).offset(y: l * 0.22)
            Circle().fill(RadialGradient(colors: [.white, Color(white: 0.6), Color(white: 0.28)],
                                         center: .topLeading, startRadius: 0, endRadius: d * 0.03))
                .frame(width: d * 0.032)
                .overlay(Circle().stroke(Color.black.opacity(0.45), lineWidth: 0.8))
        }
        .frame(width: l, height: l)
    }

    /// Run-in and run-out grooves, either side of the title.
    @ViewBuilder private func grooves(size d: CGFloat) -> some View {
        ForEach(0..<8, id: \.self) { i in                                // fine grooves between the label and the title
            Circle().stroke(Color.black.opacity(i % 4 == 0 ? 0.16 : 0.09), lineWidth: max(0.8, d * 0.0012))
                .frame(width: d * (0.49 + 0.0185 * CGFloat(i)))
        }
        ForEach([0.650, 0.664, 0.678, 0.953, 0.967, 0.981], id: \.self) { r in
            Circle().stroke(colors.paper.color.opacity(0.55), lineWidth: max(1, d * 0.0015)).frame(width: d * r)
        }
    }
}
