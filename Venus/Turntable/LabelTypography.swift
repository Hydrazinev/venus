import Foundation

/// Sizes the title on the record label: short titles are big and bold (like "STAY"), long ones
/// get smaller so more of the title fits instead of being cut off.
enum LabelTypography {
    /// Font size as a fraction of the label's diameter.
    static func titleScale(for title: String) -> Double {
        let length = title.trimmingCharacters(in: .whitespacesAndNewlines).count
        switch length {
        case ...6: return 0.24
        case ...10: return 0.19
        case ...16: return 0.15
        case ...26: return 0.12
        default: return 0.10
        }
    }
}
