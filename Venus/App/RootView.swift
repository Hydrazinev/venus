import SwiftUI
import WebKit

struct RootView: View {
    @StateObject private var bridge = MusicBridge()
    @StateObject private var demo = DemoPlayer()
    @State private var useDemo = ProcessInfo.processInfo.arguments.contains("-demo")
    @State private var manualWeb = false
    @State private var signingIn = false            // on Google's sign-in pages, started from the welcome screen
    // Start on the library, unless there is a record to pick up again (then on the turntable).
    @State private var showLibrary = !ProcessInfo.processInfo.arguments.contains("-demo") && ResumeStore().load() == nil
        || UserDefaults.standard.bool(forKey: "demoLibrary")      // `-demoLibrary YES` previews the library
    @StateObject private var library = LibraryLoader()
    @StateObject private var search = SearchLoader()
    @StateObject private var trackList = TrackListLoader()
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        content
            .statusBarHidden(!showWeb && !showLibrary)          // nothing printed over the poster
            .animation(.smooth(duration: 0.4), value: showLibrary)
            .animation(.smooth(duration: 0.3), value: showWeb)
            .animation(.smooth(duration: 0.4), value: showWelcome)
            // Google sends you back to YouTube Music once you are in: then the turntable takes over.
            .onChange(of: bridge.status) { _, status in if status == .ready { signingIn = false } }
            .onChange(of: scenePhase) { _, phase in if phase != .active { bridge.persistSession(); bridge.saveResumeNow() } }
    }

    private var content: some View {
        ZStack {
            // The one web view stays full-size and in the hierarchy at all times (covered by the
            // turntable once signed in); a shrunken or detached web view makes the page pause.
            // While YouTube Music is shown, it starts below Venus's own bar, so nothing of ours covers its
            // header (its "Sign in" button sits top right and does not scroll). Hidden, it is full-size again.
            PlayerHostView(webView: bridge.webView)
                .padding(.top, showWeb ? Self.webBarHeight : 0)
                .ignoresSafeArea(.container, edges: showWeb ? [.horizontal, .bottom] : .all)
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

            // Signed out: Venus's own welcome instead of YouTube Music's homepage.
            if showWelcome {
                WelcomeScreen(onSignIn: { signingIn = true; bridge.startSignIn() },
                              onDemo: { useDemo = true })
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

    static let webBarHeight: CGFloat = 56

    /// Venus's bar above YouTube Music (sign-in or browsing): its own space, never on top of the page.
    private var webControls: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Text(signingIn ? "Sign in with Google" : "YouTube Music")
                    .font(VenusType.text(17, strong: true)).foregroundStyle(.white)
                Spacer()
                if signingIn {
                    // Back to the welcome screen (the page returns to YouTube Music, still signed out).
                    Button("Cancel") { signingIn = false; bridge.reload() }.buttonStyle(.bordered).tint(.white)
                } else {
                    Button("Use demo") { useDemo = true }.buttonStyle(.bordered).tint(.white)
                    Button("Done") { manualWeb = false }.buttonStyle(.borderedProminent)
                }
            }
            .padding(.horizontal, 16)
            .frame(height: Self.webBarHeight)
            .background(Color(red: 0.157, green: 0.071, blue: 0.075).ignoresSafeArea(edges: .top))
            Spacer(minLength: 0).allowsHitTesting(false)
        }
    }

    /// The web view is shown only for Google's sign-in pages, or when you open YouTube Music yourself.
    private var showWeb: Bool { !useDemo && (signingIn || manualWeb) }
    private var showWelcome: Bool { !useDemo && bridge.status == .signedOut && !signingIn && !manualWeb }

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
