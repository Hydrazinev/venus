import SwiftUI

/// Shown instead of YouTube Music's homepage when you are signed out: the turntable, and one way in.
/// Signing in still happens on Google's own pages (email, password, verification), never in Venus's screens.
struct WelcomeScreen: View {
    var onSignIn: () -> Void
    var onDemo: () -> Void

    var body: some View {
        GeometryReader { geo in
            let wide = geo.size.width > geo.size.height
            let side = wide ? min(geo.size.height * 0.62, geo.size.width * 0.30)
                            : min(geo.size.width * 0.44, geo.size.height * 0.30)
            ZStack {
                backdrop(size: geo.size)
                let layout = wide ? AnyLayout(HStackLayout(spacing: side * 0.35))
                                  : AnyLayout(VStackLayout(spacing: side * 0.30))
                layout {
                    turntable(side: side)
                    pitch(alignment: wide ? .leading : .center)
                        .frame(maxWidth: 420)
                }
                .padding(32)
                .frame(width: geo.size.width, height: geo.size.height)
            }
        }
    }

    private let colors = PosterColors.make(from: .from(UIImage(named: "DefaultCover")))

    private func turntable(side: CGFloat) -> some View {
        RecordView(title: "Venus", colors: colors, isSpinning: true)
            .frame(width: side * 1.5, height: side * 1.5)
            .allowsHitTesting(false)
    }

    private func pitch(alignment: HorizontalAlignment) -> some View {
        VStack(alignment: alignment, spacing: 16) {
            Text("Venus")
                .font(VenusType.display(76))
            Text("Sign in to your YouTube Music account to play your own songs, playlists and recommendations on the turntable.")
                .font(VenusType.text(20))
                .foregroundStyle(colors.paperText.color)
                .multilineTextAlignment(alignment == .leading ? .leading : .center)
            Button(action: onSignIn) {
                Text("Sign in with Google")
                    .font(VenusType.text(17, strong: true))
                    .foregroundStyle(colors.title.color)
                    .padding(.horizontal, 28).padding(.vertical, 14)
                    .background(colors.record.color, in: Capsule())
            }
            .padding(.top, 8)
            Text("Google's own sign-in page opens next. You type your password there, not in Venus.")
                .font(VenusType.text(13))
                .foregroundStyle(colors.paperText.color)
                .multilineTextAlignment(alignment == .leading ? .leading : .center)
            Button("Try the demo instead", action: onDemo)
                .font(VenusType.text(15, strong: true))
                .foregroundStyle(colors.paperText.color)
        }
        .foregroundStyle(colors.paperText.color)
    }

    private func backdrop(size: CGSize) -> some View { colors.paper.color.ignoresSafeArea() }
}
