import SwiftUI

extension Color {
    /// Slightly darker than the system `.secondary`.
    ///
    /// The stock grey (about 50% label colour) is meant for a plain window
    /// background; on the glass surfaces this app uses it reads as washed out,
    /// so secondary text is pushed to 75% and tertiary to 55%.
    static let waveSecondary = Color(nsColor: .labelColor).opacity(0.75)
    static let waveTertiary = Color(nsColor: .labelColor).opacity(0.55)
}
