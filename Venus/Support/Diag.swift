import Foundation

/// One-line diagnostics about how the app and the YouTube Music page are talking, printed to the app's log
/// (visible while the app runs from Xcode or `devicectl ... --console`). It never includes song titles or
/// names or ids, only counts and flags.
enum Diag {
    private static let start = Date()

    static func log(_ message: @autoclosure () -> String) {
        print(String(format: "[venus +%6.1fs] ", Date().timeIntervalSince(start)) + message())
    }
}
