import SwiftUI

struct TurntableScreen<Player: PlayerSource>: View {
    @ObservedObject var player: Player
    /// Called when the tonearm is tapped while no song is loaded.
    var onEmptyTap: () -> Void = {}
    @State private var state: TurntableState
    @State private var roll: RollScrub?                            // while a finger turns the record
    @State private var pendingSeek: (progress: Double, token: UUID)?   // the arm waits here until the song catches up
    @State private var direction: CGFloat = 1       // 1 = next song enters from the right
    private let smooth = Animation.spring(response: 0.75, dampingFraction: 0.88)   // soft, no bounce

    init(player: Player, onEmptyTap: @escaping () -> Void = {}) {
        self.player = player
        self.onEmptyTap = onEmptyTap
        var initial = TurntableState()
        initial.apply(player.nowPlaying)               // start in the right state, not a moment after appearing
        _state = State(initialValue: initial)
    }

    private var duration: TimeInterval { player.nowPlaying?.duration ?? 0 }
    private var liveProgress: Double { player.nowPlaying.map { $0.duration > 0 ? $0.position / $0.duration : 0 } ?? 0 }
    /// What the arm shows: the spot being turned to, then the chosen spot until the song reaches it.
    private var displayProgress: Double {
        if let roll { return roll.progress }
        return pendingSeek?.progress ?? liveProgress
    }

    var body: some View {
        let track = player.track
        let trackKey = (track?.title ?? "") + "|" + (track?.artist ?? "")
        let seed = PosterPattern.seed(for: track.map { $0.title + "|" + $0.artist } ?? "Venus")
        let colors = PosterColors.make(from: player.palette, seed: seed)
        let patternKey = "\(seed)-\(player.palette.key)"
        GeometryReader { geo in
            let full = CGSize(width: geo.size.width + geo.safeAreaInsets.leading + geo.safeAreaInsets.trailing,
                              height: geo.size.height + geo.safeAreaInsets.top + geo.safeAreaInsets.bottom)
            let layout = PosterLayout(size: full), r = layout.radius
            ZStack {
                colors.paper.color.animation(.easeInOut(duration: 0.9), value: player.palette.key)
                ZStack {
                    PosterPatternView(kind: PosterPattern.kind(forSeed: seed), seed: seed, ink: colors.pattern.color,
                                      center: layout.center, radius: r)
                        .id(patternKey).transition(.opacity)
                }
                .animation(.easeInOut(duration: 0.9), value: patternKey)
                // On a song change the old record and cover roll out one way while the new ones roll in from the other.
                ZStack {
                    ZStack {
                    sleeve(side: layout.sleeveSide, colors: colors)
                        .position(layout.sleeveCenter)
                    RecordView(title: track?.title ?? "Choose music", artist: track?.artist ?? "", colors: colors,
                               isSpinning: state.isSpinning, titleSpan: layout.titleSpan,
                               onRollStart: startRoll,
                               onRoll: { roll?.rotate(byDegrees: $0) },
                               onRollEnd: finishRoll,
                               onRollCancel: { roll = nil },
                               onFlick: changeSong)
                        .frame(width: r * 2, height: r * 2)
                        .position(layout.center)
                    }
                        .id(trackKey)
                        .transition(.roll(direction: direction, distance: full.width))
                }
                .animation(smooth, value: trackKey)
                TonearmView(radius: r, color: colors.arm.color, needleDown: state.needleDown, progress: displayProgress, onToggle: toggleNeedle)
                    .position(x: layout.center.x + ArmGeometry.pivot.x * r, y: layout.center.y + ArmGeometry.pivot.y * r)
                Text(track?.artist ?? "")
                    .font(VenusType.display(34)).lineLimit(2).minimumScaleFactor(0.6)
                    .foregroundStyle(colors.paperText.color)
                    .frame(width: full.width > full.height ? full.width * 0.2 : full.width * 0.6, height: 76, alignment: .topLeading)
                    .position(x: 76 + (full.width > full.height ? full.width * 0.1 : full.width * 0.3), y: geo.safeAreaInsets.top + 16 + 38)
                    .allowsHitTesting(false)
            }
            .frame(width: full.width, height: full.height)
            .clipped()
            .ignoresSafeArea()
        }
        .contentShape(Rectangle())
        .gesture(DragGesture(minimumDistance: 30).onEnded { value in
            if let command = SwipeNavigation.command(for: value.translation) { changeSong(command) }
        })
        .onAppear { state.apply(player.nowPlaying) }
        .onChange(of: player.nowPlaying) { _, new in
            state.apply(new)
            if let pending = pendingSeek, abs(liveProgress - pending.progress) < 0.03 { pendingSeek = nil }
        }
        .overlay(alignment: .top) { scrubBubble }
    }

    /// The app's own cover until something is loaded; nothing while a song's cover is on its way.
    private var cover: UIImage? {
        player.artwork ?? (player.track == nil ? UIImage(named: "DefaultCover") : nil)
    }

    /// The album cover, whole and still, with a dark edge and a soft shadow, lying behind the record. Crossfades when its image arrives late.
    private func sleeve(side: CGFloat, colors: PosterColors) -> some View {
        ZStack {
            colors.record.color
            if let cover {
                Image(uiImage: cover).resizable().scaledToFill()
                    .id(ObjectIdentifier(cover)).transition(.opacity)
            }
        }
        .frame(width: side, height: side)
        .clipShape(RoundedRectangle(cornerRadius: side * 0.012))
        .overlay(RoundedRectangle(cornerRadius: side * 0.012).stroke(Color.black.opacity(0.55), lineWidth: 3))      // the sleeve's edge
        .overlay(RoundedRectangle(cornerRadius: side * 0.012).stroke(Color.white.opacity(0.10), lineWidth: 1).padding(4))
        .shadow(color: .black.opacity(0.42), radius: 22, x: 4, y: 14)
        .rotationEffect(.degrees(-2.6))                         // casually laid down
        .contentShape(Rectangle())                              // a swipe that starts here changes the song
        .animation(.easeInOut(duration: 0.5), value: cover.map(ObjectIdentifier.init))
        .accessibilityHidden(true)
    }

    /// The time you would jump to, shown while the record is being turned.
    @ViewBuilder private var scrubBubble: some View {
        if let roll, roll.isMoving {
            Text("\(ClockTime.format(roll.seconds)) / \(ClockTime.format(duration))")
                .font(VenusType.text(22, strong: true).monospacedDigit())
                .foregroundStyle(.white)
                .padding(.horizontal, 18).padding(.vertical, 10)
                .background(.black.opacity(0.45), in: Capsule())
                .padding(.top, 28)
                .transition(.opacity)
        }
    }

    /// Next or previous song: the old record and sleeve roll out the way you swiped, the new ones roll in.
    private func changeSong(_ command: PlaybackCommand) {
        direction = command == .next ? 1 : -1
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        player.send(command)
    }

    private func startRoll() {
        guard duration > 0 else { return }
        roll = RollScrub(startSeconds: player.nowPlaying?.position ?? 0, duration: duration)
    }

    /// The finger lifted: jump the song to the spot and keep the arm there until the song gets there.
    private func finishRoll() {
        guard let finished = roll else { return }
        roll = nil
        player.send(.seek(finished.seconds))
        let token = UUID()
        pendingSeek = (finished.progress, token)
        Task {                                          // never wait forever if the song does not report back
            try? await Task.sleep(nanoseconds: 1_600_000_000)
            if pendingSeek?.token == token { pendingSeek = nil }
        }
    }

    private func toggleNeedle() {
        guard player.track != nil else { onEmptyTap(); return }
        if let cmd = state.dropNeedle() ?? state.liftNeedle() { player.send(cmd) }
    }
}
