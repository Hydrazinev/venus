import SwiftUI

/// The vinyl: body, marble or splatter texture, grooves, label. Only the disc rotates; the light
/// sheen stays put, as it does on a real record under a lamp. Put a finger on it and turn it by hand:
/// the record stops under the finger and follows it, and the turns are reported so the song can move.
struct RecordView: View {
    let title: String
    let artist: String
    let style: RecordStyle
    let isSpinning: Bool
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
                TimelineView(.animation) { ctx in
                    disc(size: d).rotationEffect(.degrees(clock.angle(at: ctx.date, spinning: isSpinning)
                                                          + RollMotion.degrees(forTravel: Double(rollTravel), radius: Double(d) / 2)))
                }
                sheen(size: d).frame(width: d, height: d).allowsHitTesting(false)
            }
            .frame(width: d, height: d)
            .shadow(color: .black.opacity(0.4), radius: 26, y: 16)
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

    private func disc(size d: CGFloat) -> some View {
        ZStack {
            Circle().fill(style.body.color)
            texture
            // Translucent outer rim, like pressed colored vinyl.
            Circle().strokeBorder(Color.white.opacity(0.14), lineWidth: d * 0.018)
            // Grooves: fine rings with a lighter smooth band between tracks.
            ForEach(0..<26, id: \.self) { i in
                Circle().stroke(Color.black.opacity(i % 7 == 0 ? 0.22 : 0.09), lineWidth: 0.6)
                    .frame(width: d * (0.47 + CGFloat(i) * 0.0185))
            }
            Circle().stroke(Color.white.opacity(0.10), lineWidth: 1).frame(width: d * 0.93)
            trackBands(size: d)
            // Dark run-in groove around the label, then the label itself.
            Circle().stroke(Color.black.opacity(0.55), lineWidth: d * 0.03).frame(width: d * 0.50)
            label(size: d * 0.47)
        }
        .frame(width: d, height: d)
    }

    /// Wider rings where one track ends and the next begins, with a thin highlight beside each.
    private func trackBands(size d: CGFloat) -> some View {
        let strength = style.texture == .solid ? 1.0 : (style.body.r < 0.4 ? 0.45 : 0.3)
        return ZStack {
            ForEach([0.60, 0.72, 0.84, 0.935], id: \.self) { r in
                Circle().stroke(Color.black.opacity(0.45 * strength), lineWidth: d * 0.011).frame(width: d * r)
                Circle().stroke(Color.white.opacity(0.09 * strength), lineWidth: d * 0.004).frame(width: d * (r + 0.016))
            }
        }
    }

    @ViewBuilder private var texture: some View {
        switch style.texture {
        case .solid:
            EmptyView()
        case .marble:
            Canvas { gc, size in
                var rng = SeededRandom(seed: 11)
                let v = style.veins
                let isDark = style.body.r < 0.4
                for _ in 0..<30 {
                    var p = Path()
                    let start = CGPoint(x: rng.next() * size.width, y: rng.next() * size.height)
                    p.move(to: start)
                    var cur = start
                    for _ in 0..<3 {     // a wandering wisp of several curved segments
                        let end = CGPoint(x: cur.x + (rng.next() - 0.5) * size.width * 0.5,
                                          y: cur.y + (rng.next() - 0.5) * size.height * 0.5)
                        p.addCurve(to: end,
                                   control1: CGPoint(x: cur.x + (rng.next() - 0.5) * size.width * 0.4, y: cur.y + (rng.next() - 0.5) * size.height * 0.4),
                                   control2: CGPoint(x: end.x + (rng.next() - 0.5) * size.width * 0.4, y: end.y + (rng.next() - 0.5) * size.height * 0.4))
                        cur = end
                    }
                    let color = Color(red: v.r, green: v.g, blue: v.b)
                    // Wide, heavily blurred strokes make the smoky cloud...
                    var cloud = gc
                    cloud.addFilter(.blur(radius: size.width * 0.022))
                    cloud.stroke(p, with: .color(color.opacity(isDark ? 0.42 : 0.26)),
                                 style: StrokeStyle(lineWidth: size.width * (0.025 + rng.next() * 0.035), lineCap: .round))
                    // ...and a few faint, slightly blurred threads give it fine veins.
                    if rng.next() < 0.45 {
                        var thread = gc
                        thread.addFilter(.blur(radius: size.width * 0.003))
                        thread.stroke(p, with: .color(color.opacity(isDark ? 0.16 : 0.18)),
                                      style: StrokeStyle(lineWidth: max(0.6, size.width * 0.0015), lineCap: .round))
                    }
                }
            }.clipShape(Circle())
        case .splatter:
            Canvas { gc, size in
                var rng = SeededRandom(seed: 7)
                let c = CGPoint(x: size.width / 2, y: size.height / 2)
                let v = style.veins
                for _ in 0..<140 {
                    let a = rng.next() * .pi * 2
                    let r = (0.23 + rng.next() * 0.26) * size.width
                    let len = (0.012 + rng.next() * 0.075) * size.width
                    let w = (0.003 + rng.next() * 0.011) * size.width
                    var p = Path()
                    p.move(to: CGPoint(x: c.x + cos(a) * r, y: c.y + sin(a) * r))
                    p.addLine(to: CGPoint(x: c.x + cos(a) * (r + len), y: c.y + sin(a) * (r + len)))
                    var soft = gc; soft.addFilter(.blur(radius: size.width * 0.003))
                    soft.stroke(p, with: .color(Color(red: v.r, green: v.g, blue: v.b).opacity(0.8)), style: StrokeStyle(lineWidth: w, lineCap: .round))
                }
            }.clipShape(Circle())
        }
    }

    private func label(size: CGFloat) -> some View {
        let text: Color = style.labelTextDark ? .black : .white
        return ZStack {
            Circle().fill(style.label.color)
            Circle().strokeBorder(style.labelRing.color, lineWidth: size * 0.022)
            Circle().stroke(style.labelRing.color.opacity(0.4), lineWidth: 0.8).frame(width: size * 0.9)
            // Title above the spindle hole, artist below. Each has a fixed box and shrinks to fit it,
            // so a long title keeps most of its words instead of being cut off.
            Text(title)
                .font(.system(size: size * LabelTypography.titleScale(for: title), weight: .black, design: .rounded))
                .tracking(-size * 0.002)
                .lineLimit(4).minimumScaleFactor(0.45).multilineTextAlignment(.center)
                .foregroundStyle(text)
                .frame(width: size * 0.64, height: size * 0.27, alignment: .bottom)
                .offset(y: -size * 0.185)
            Text(artist)
                .font(.system(size: size * 0.085, weight: .bold, design: .rounded))
                .lineLimit(3).minimumScaleFactor(0.5).multilineTextAlignment(.center)
                .foregroundStyle(text.opacity(0.92))
                .frame(width: size * 0.62, height: size * 0.25, alignment: .top)
                .offset(y: size * 0.195)
            // Spindle hole with a little metal.
            Circle().fill(RadialGradient(colors: [.white, Color(white: 0.55), Color(white: 0.25)],
                                         center: .topLeading, startRadius: 0, endRadius: size * 0.05))
                .frame(width: size * 0.07)
                .overlay(Circle().stroke(Color.black.opacity(0.5), lineWidth: 0.8))
        }
        .frame(width: size, height: size)
    }

    // MARK: Static light

    /// Light reflecting off the grooves. It covers the playing surface only, never the label, and is
    /// toned down on pale records (where it would otherwise look like chrome).
    private func sheen(size d: CGFloat) -> some View {
        let strength: Double = style.texture == .solid ? 1.0 : (style.body.r < 0.4 ? 0.7 : 0.25)
        return Circle().fill(AngularGradient(
            gradient: Gradient(stops: [
                .init(color: .clear, location: 0.00), .init(color: .white.opacity(0.40), location: 0.07),
                .init(color: .clear, location: 0.17), .init(color: .clear, location: 0.50),
                .init(color: .white.opacity(0.30), location: 0.57), .init(color: .clear, location: 0.67),
                .init(color: .clear, location: 1.00)]),
            center: .center, angle: .degrees(-35)))
            .mask(
                Path { p in                                                     // a ring: outer disc minus the label
                    p.addEllipse(in: CGRect(x: 0, y: 0, width: d, height: d))
                    let inner = d * 0.51
                    p.addEllipse(in: CGRect(x: (d - inner) / 2, y: (d - inner) / 2, width: inner, height: inner))
                }.fill(style: FillStyle(eoFill: true)))
            .blendMode(.plusLighter)
            .opacity(strength)
    }
}

/// Deterministic generator so textures look the same every launch.
struct SeededRandom {
    private var state: UInt64
    init(seed: UInt64) { state = seed &* 6364136223846793005 &+ 1442695040888963407 }
    mutating func next() -> Double {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return Double(state >> 11) / Double(1 << 53)
    }
}
