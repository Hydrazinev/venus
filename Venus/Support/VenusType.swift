import SwiftUI

/// Venus's two voices, both cut from Bricolage Grotesque: a tight, heavy poster cut for names and titles, and a
/// calm one for everything else. Scripts the font lacks (Hindi, Japanese, ...) fall back to the system font.
enum VenusType {
    static let posterName = "VenusPoster-ExtraBold"
    static func display(_ size: CGFloat) -> Font { .custom(posterName, size: size) }
    static func text(_ size: CGFloat, strong: Bool = false) -> Font {
        .custom(strong ? "VenusText-Bold" : "VenusText-Medium", size: size)
    }
}
