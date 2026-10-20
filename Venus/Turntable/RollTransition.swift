import SwiftUI

private struct RollTravelKey: EnvironmentKey { static let defaultValue: CGFloat = 0 }

extension EnvironmentValues {
    /// How far the record's group is currently displaced sideways during a song change.
    /// The record uses it to turn as it travels, like a wheel.
    var rollTravel: CGFloat {
        get { self[RollTravelKey.self] }
        set { self[RollTravelKey.self] = newValue }
    }
}

/// Slides its content sideways and tells the record inside how far it has travelled.
struct RollModifier: ViewModifier, Animatable {
    var travel: CGFloat
    var opacity: Double

    var animatableData: AnimatablePair<CGFloat, Double> {
        get { AnimatablePair(travel, opacity) }
        set { travel = newValue.first; opacity = newValue.second }
    }

    func body(content: Content) -> some View {
        content
            .environment(\.rollTravel, travel)
            .offset(x: travel)
            .opacity(opacity)
    }
}

extension AnyTransition {
    /// The old record and sleeve roll out one way while the new ones roll in from the other.
    static func roll(direction: CGFloat, distance: CGFloat) -> AnyTransition {
        let t = RollMotion.travel(direction: Double(direction), distance: Double(distance))
        return .asymmetric(
            insertion: .modifier(active: RollModifier(travel: CGFloat(t.entering), opacity: 0),
                                 identity: RollModifier(travel: 0, opacity: 1)),
            removal: .modifier(active: RollModifier(travel: CGFloat(t.leaving), opacity: 0),
                               identity: RollModifier(travel: 0, opacity: 1)))
    }
}
