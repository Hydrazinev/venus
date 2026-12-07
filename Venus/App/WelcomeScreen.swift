import SwiftUI

/// Shown instead of YouTube Music's homepage when you are signed out: the turntable, and one way in.
/// Signing in still happens on Google's own pages (email, password, verification), never in Venus's screens.
struct WelcomeScreen: View {
    let palette: ArtworkPalette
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

    private func turntable(side: CGFloat) -> some View {
        HStack(spacing: -side * 0.45) {
            Image("DefaultCover").resizable().scaledToFill()
                .frame(width: side, height: side)
                .clipShape(RoundedRectangle(cornerRadius: 9))
                .overlay(RoundedRectangle(cornerRadius: 9).stroke(Color.black.opacity(0.6), lineWidth: 4))
                .rotationEffect(.degrees(-2.6))
                .shadow(color: .black.opacity(0.45), radius: 22, x: 4, y: 14)
            RecordView(title: "Venus", artist: "Your music, on vinyl",
                       style: RecordStyle.make(from: palette), isSpinning: true)
                .frame(width: side * 0.95, height: side * 0.95)
                .allowsHitTesting(false)
        }
    }

    private func pitch(alignment: HorizontalAlignment) -> some View {
        VStack(alignment: alignment, spacing: 16) {
            Text("Venus")
                .font(.system(size: 56, weight: .bold, design: .rounded))
            Text("Sign in to your YouTube Music account to play your own songs, playlists and recommendations on the turntable.")
                .font(.title3)
                .foregroundStyle(.white.opacity(0.85))
                .multilineTextAlignment(alignment == .leading ? .leading : .center)
            Button(action: onSignIn) {
                Text("Sign in with Google")
                    .font(.headline)
                    .foregroundStyle(.black)
                    .padding(.horizontal, 28).padding(.vertical, 14)
                    .background(.white, in: Capsule())
            }
            .padding(.top, 8)
            Text("Google's own sign-in page opens next. You type your password there, not in Venus.")
                .font(.footnote)
                .foregroundStyle(.white.opacity(0.65))
                .multilineTextAlignment(alignment == .leading ? .leading : .center)
            Button("Try the demo instead", action: onDemo)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.white.opacity(0.85))
        }
        .foregroundStyle(.white)
    }

    private func backdrop(size: CGSize) -> some View {
        let b = TurntableBackdrop.make(from: palette)
        return ZStack {
            LinearGradient(colors: [b.top.color, b.bottom.color], startPoint: .top, endPoint: .bottom)
            RadialGradient(colors: [b.glow.color.opacity(0.55), .clear], center: UnitPoint(x: 0.3, y: 0.3),
                           startRadius: 0, endRadius: max(size.width, size.height) * 0.6)
            RadialGradient(colors: [.clear, .black.opacity(0.38)], center: .center,
                           startRadius: min(size.width, size.height) * 0.35,
                           endRadius: max(size.width, size.height) * 0.75)
        }
        .ignoresSafeArea()
    }
}
