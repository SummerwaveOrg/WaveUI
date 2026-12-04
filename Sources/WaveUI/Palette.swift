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

    /// The package name being installed, in the command preview: a grass green,
    /// distinct from both the amber flags and the blue subcommand.
    static let wavePackageName = Color(red: 0.28, green: 0.60, blue: 0.14)

    /// A warm grey for the box around a detail section: the hue is nudged
    /// towards yellow so it reads as paper next to the cool system greys.
    static let waveWarmGrey = Color(red: 0.72, green: 0.68, blue: 0.58)

    /// Sky blue for dependency rows: softer than `.blue`, so it stays clearly
    /// subordinate to the orange package boxes.
    static let waveDependencyBlue = Color(red: 0.35, green: 0.64, blue: 0.95)
}
