import SwiftUI
import WebKit

struct RootView: View {
    @StateObject private var bridge = MusicBridge()
    @StateObject private var demo = DemoPlayer()
    @State private var useDemo = ProcessInfo.processInfo.arguments.contains("-demo")
    @State private var manualWeb = false
    // Start on the library, unless there is a record to pick up again (then on the turntable).
    @State private var showLibrary = !ProcessInfo.processInfo.arguments.contains("-demo") && ResumeStore().load() == nil
    @StateObject private var library = LibraryLoader()
    @StateObject private var search = SearchLoader()
    @StateObject private var trackList = TrackListLoader()
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        content
            .animation(.smooth(duration: 0.4), value: showLibrary)
            .animation(.smooth(duration: 0.3), value: showWeb)
            .onChange(of: scenePhase) { _, phase in if phase != .active { bridge.persistSession(); bridge.saveResumeNow() } }
    }

    private var content: some View {
        ZStack {
            // The one web view stays full-size and in the hierarchy at all times (covered by the
            // turntable once signed in); a shrunken or detached web view makes the page pause.
            PlayerHostView(webView: bridge.webView)
                .ignoresSafeArea()
                .allowsHitTesting(showWeb)

            // Solid layer over the web view: it is white while loading and must never show through
            // (during fades, or before the screens draw). It lifts only for sign-in.
            Color(red: 0.157, green: 0.071, blue: 0.075)
                .ignoresSafeArea()
                .opacity(showWeb ? 0 : 1)
                .allowsHitTesting(false)

            // Hidden library scraper; kept in the hierarchy so it loads reliably.
            LibraryHostView(webView: library.webView).frame(width: 1, height: 1).opacity(0.01).allowsHitTesting(false)
            LibraryHostView(webView: search.webView).frame(width: 1, height: 1).opacity(0.01).allowsHitTesting(false)
            LibraryHostView(webView: trackList.webView).frame(width: 1, height: 1).opacity(0.01).allowsHitTesting(false)

            Group {
                if useDemo {
                    TurntableScreen(player: demo)
                } else {
                    TurntableScreen(player: bridge, onEmptyTap: { showLibrary = true })
                    statusOverlay
                    openButton
                }
            }
            .opacity(showWeb || showLibrary ? 0 : 1)
            .allowsHitTesting(!showWeb && !showLibrary)

            if showLibrary && !showWeb {
                LibraryScreen(loader: library, searchLoader: search, trackLoader: trackList, palette: bridge.palette, nowPlaying: bridge.nowPlaying, artwork: bridge.artwork,
                              onPick: { item in bridge.play(item); showLibrary = false },
                              onPlayTrack: { track in bridge.play(track); showLibrary = false },
                              onClose: { showLibrary = false },
                              onOpenYouTube: { manualWeb = true })
                    .transition(.opacity)
            }

            if showWeb { webControls }
        }
    }

    private var openButton: some View {
        VStack {
            HStack {
                Button { showLibrary = true } label: {
                    Image(systemName: "square.stack.fill").font(.system(size: 20, weight: .semibold))
                        .padding(12).background(.black.opacity(0.35), in: Circle()).foregroundStyle(.white)
                }.padding(16)
                Spacer()
            }
            Spacer()
        }
    }

    private var webControls: some View {
        VStack {
            HStack {
                Spacer()
                Button("Done") { manualWeb = false }.buttonStyle(.borderedProminent).padding()
                Button("Use demo") { useDemo = true }.buttonStyle(.bordered).padding(.trailing)
            }
            Spacer()
        }
    }

    private var showWeb: Bool { !useDemo && (bridge.status == .signedOut || manualWeb) }

    @ViewBuilder private var statusOverlay: some View {
        if bridge.status == .unreadable && bridge.nowPlaying == nil {
            VStack {
                Spacer()
                HStack(spacing: 12) {
                    Text("Waiting for YouTube Music…").foregroundStyle(.white)
                    Button("Open YouTube Music") { manualWeb = true }.buttonStyle(.borderedProminent)
                    Button("Retry") { bridge.reload() }.buttonStyle(.bordered)
                    Button("Use demo") { useDemo = true }.buttonStyle(.bordered)
                }
                .padding().background(.black.opacity(0.35), in: Capsule()).padding(.bottom, 24)
            }
        }
    }

}

struct LibraryHostView: UIViewRepresentable {
    let webView: WKWebView
    func makeUIView(context: Context) -> WKWebView { webView }
    func updateUIView(_ uiView: WKWebView, context: Context) {}
}
