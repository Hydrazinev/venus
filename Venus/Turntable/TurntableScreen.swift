import SwiftUI

struct TurntableScreen<Player: PlayerSource>: View {
    @ObservedObject var player: Player
    /// Called when the tonearm is tapped while no song is loaded.
    var onEmptyTap: () -> Void = {}
    @State private var state = TurntableState()
    @State private var direction: CGFloat = 1       // 1 = next song enters from the right
    private let smooth = Animation.smooth(duration: 0.55)

    var body: some View {
        let track = player.track
        let progress = player.nowPlaying.map { $0.duration > 0 ? $0.position / $0.duration : 0 } ?? 0
        let trackKey = (track?.title ?? "") + "|" + (track?.artist ?? "")
        ZStack {
            background
            VStack(spacing: 24) {
                GeometryReader { geo in
                    let side = min(geo.size.height * 0.97, geo.size.width / 1.84)
                    HStack(spacing: -side * 0.22) {
                        // Sleeve + record slide out and in together when the song changes.
                        HStack(spacing: -side * 0.22) {
                            sleeve(side: side * 1.08)
                            RecordView(title: track?.title ?? "Choose music", artist: track?.artist ?? "",
                                       style: RecordStyle.make(from: player.palette),
                                       isSpinning: state.isSpinning)
                                .frame(width: side * 0.98, height: side * 0.98)
                        }
                        .id(trackKey)
                        .transition(.asymmetric(
                            insertion: .offset(x: direction * 260).combined(with: .opacity),
                            removal: .offset(x: -direction * 260).combined(with: .opacity)))
                        TonearmView(needleDown: state.needleDown, progress: progress, onToggle: toggleNeedle)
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
            if let command = SwipeNavigation.command(for: value.translation) {
                direction = command == .next ? 1 : -1
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                player.send(command)
            }
        })
        .onAppear { state.apply(player.nowPlaying) }
        .onChange(of: player.nowPlaying) { _, new in state.apply(new) }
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

    private func toggleNeedle() {
        guard player.track != nil else { onEmptyTap(); return }
        if let cmd = state.dropNeedle() ?? state.liftNeedle() { player.send(cmd) }
    }
}
