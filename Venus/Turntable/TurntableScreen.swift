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
        ZStack {
            background
            VStack(spacing: 24) {
                GeometryReader { geo in
                    let side = min(geo.size.height * 0.97, geo.size.width / 1.84)
                    HStack(spacing: -side * 0.22) {
                        // On a song change the old sleeve and record roll out one way while the new ones roll in
                        // from the other. A ZStack lets the two sets overlap instead of pushing each other aside.
                        ZStack {
                        HStack(spacing: -side * 0.22) {
                            sleeve(side: side * 1.08)
                            RecordView(title: track?.title ?? "Choose music", artist: track?.artist ?? "",
                                       style: RecordStyle.make(from: player.palette),
                                       isSpinning: state.isSpinning,
                                       onRollStart: startRoll,
                                       onRoll: { roll?.rotate(byDegrees: $0) },
                                       onRollEnd: finishRoll,
                                       onRollCancel: { roll = nil },
                                       onFlick: changeSong)
                                .frame(width: side * 0.98, height: side * 0.98)
                        }
                        .id(trackKey)
                        .transition(.roll(direction: direction, distance: RollMotion.distance(forScreenWidth: geo.size.width)))
                        }
                        TonearmView(needleDown: state.needleDown, progress: displayProgress, onToggle: toggleNeedle)
                            .frame(width: side * 0.22, height: side * 0.98)
                            .padding(.leading, side * 0.04)
                    }
                    .frame(width: geo.size.width, height: geo.size.height)
                    .animation(smooth, value: trackKey)
                }
            }
            .padding(24)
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

    /// A spotlight behind the record over a gradient, with darker edges. Crossfades between songs.
    private var background: some View {
        let b = TurntableBackdrop.make(from: player.palette)
        return GeometryReader { geo in
            ZStack {
                LinearGradient(colors: [b.top.color, b.bottom.color], startPoint: .top, endPoint: .bottom)
                RadialGradient(colors: [b.glow.color.opacity(0.60), .clear], center: UnitPoint(x: 0.72, y: 0.20),
                               startRadius: 0, endRadius: max(geo.size.width, geo.size.height) * 0.62)
                RadialGradient(colors: [.clear, .black.opacity(0.38)], center: .center,
                               startRadius: min(geo.size.width, geo.size.height) * 0.35,
                               endRadius: max(geo.size.width, geo.size.height) * 0.75)
            }
        }
        .id(player.palette.key)
        .transition(.opacity)
        .ignoresSafeArea()
        .animation(.easeInOut(duration: 0.9), value: player.palette.key)
    }

    /// Cover art crossfades when the image arrives after the song changes.
    @ViewBuilder private func sleeve(side: CGFloat) -> some View {
        ZStack {
            if let art = player.artwork {
                Image(uiImage: art).resizable().scaledToFill()
                    .id(ObjectIdentifier(art))
                    .transition(.opacity)
            } else if player.track == nil {
                // Nothing loaded yet: show the app's own cover.
                Image("DefaultCover").resizable().scaledToFill().transition(.opacity)
            } else {
                LinearGradient(colors: [player.palette.bottom.color, player.palette.top.color],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
                    .transition(.opacity)
            }
        }
        .frame(width: side, height: side)
        .clipShape(RoundedRectangle(cornerRadius: 9))
        .overlay(RoundedRectangle(cornerRadius: 9).stroke(Color.black.opacity(0.6), lineWidth: 4))      // sleeve edge
        .overlay(RoundedRectangle(cornerRadius: 9).stroke(Color.white.opacity(0.10), lineWidth: 1).padding(3))
        .rotationEffect(.degrees(-2.6))                                                                // casually laid down
        .shadow(color: .black.opacity(0.45), radius: 22, x: 4, y: 14)
        .animation(.easeInOut(duration: 0.5), value: player.artwork.map(ObjectIdentifier.init))
    }

    /// The time you would jump to, shown while the record is being turned.
    @ViewBuilder private var scrubBubble: some View {
        if let roll, roll.isMoving {
            Text("\(ClockTime.format(roll.seconds)) / \(ClockTime.format(duration))")
                .font(.system(size: 22, weight: .bold, design: .rounded).monospacedDigit())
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
