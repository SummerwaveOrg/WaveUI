import SwiftUI

extension Color {
    /// Slightly darker than the system `.secondary`.
    ///
    /// The stock grey (about 50% label colour) is meant for a plain window
    /// background; on the glass surfaces this app uses it reads as washed out,
    /// so secondary text is pushed to 75% and tertiary to 55%.
    static let waveSecondary = Color(nsColor: .labelColor).opacity(0.75)
    static let waveTertiary = Color(nsColor: .labelColor).opacity(0.55)

    /// Flags and values in the command preview: a dark amber, deep enough to
    /// read on the light glass panel and clearly not the command itself.
    static let waveArgument = Color(red: 0.68, green: 0.47, blue: 0.02)

    /// Sky blue for dependency rows: softer than `.blue`, so it stays clearly
    /// subordinate to the orange package boxes.
    static let waveDependencyBlue = Color(red: 0.35, green: 0.64, blue: 0.95)
}
