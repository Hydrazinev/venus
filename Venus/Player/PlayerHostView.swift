import SwiftUI
import WebKit

/// Shows the bridge's single web view. Kept in the hierarchy at all times (tiny and
/// invisible once signed in) because a web view outside a window does not play audio reliably.
struct PlayerHostView: UIViewRepresentable {
    let webView: WKWebView
    func makeUIView(context: Context) -> WKWebView { webView }
    func updateUIView(_ uiView: WKWebView, context: Context) {}
}
