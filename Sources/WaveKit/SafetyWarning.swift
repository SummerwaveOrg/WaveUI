import Foundation

/// A flag that weakens one of wave's safety or compatibility checks.
///
/// The GUI does not refuse these — the CLI accepts them, and sometimes they are
/// exactly what an advanced user needs — but it must not let them pass silently.
/// Detection runs on the free-form "additional arguments" field, so a user who
/// types `--skip-ssl` gets a confirmation step even though no toggle was ticked.
public struct SafetyWarning: Equatable, Sendable, Identifiable {
    /// One of the known flags, normalised to its long spelling.
    public let flag: String
    /// Machine-readable reason; the UI maps it to a localized sentence.
    public let reason: Reason

    public var id: String { flag }

    public enum Reason: String, Sendable {
        /// TLS certificate verification is turned off.
        case insecureTransport
        /// The package's declared minimum macOS is ignored.
        case unsupportedOS
    }

    public init(flag: String, reason: Reason) {
        self.flag = flag
        self.reason = reason
    }

    /// Flags that deserve a confirmation, keyed by every spelling the CLI accepts.
    private static let table: [String: Reason] = [
        "--skip-ssl": .insecureTransport,
        "-F": .unsupportedOS,
        "--force": .unsupportedOS,
    ]

    /// Scans a token list (already split, so quoting is respected) and returns
    /// one warning per distinct reason. `--force` and `--skip-ssl` together
    /// therefore produce two entries, not one per spelling.
    public static func detect(in arguments: [String]) -> [SafetyWarning] {
        var seen = Set<Reason>()
        var warnings: [SafetyWarning] = []
        for argument in arguments {
            let name = argument.split(separator: "=", maxSplits: 1).first.map(String.init) ?? argument
            guard let reason = table[name], !seen.contains(reason) else { continue }
            seen.insert(reason)
            warnings.append(SafetyWarning(flag: canonical(name), reason: reason))
        }
        return warnings
    }

    /// `-F` and `--force` mean the same thing; the dialog should name the long form.
    private static func canonical(_ flag: String) -> String {
        flag == "-F" ? "--force" : flag
    }
}
