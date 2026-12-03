import Foundation

/// What a package name may contain.
///
/// The sheet hands what the user typed to `wave` as one argument, so a space
/// would split into two packages, and `;`, `|`, `&`, `$` or a backtick reach the
/// shell the CLI spawns. Those are refused instead of escaped: a name that needs
/// escaping is a typo, and guessing what was meant is worse than saying so.
public enum PackageNameRules {
    /// Letters, digits, `-`, `_`, `.` — plus `@` before a version and `,`
    /// between several names, both of which `wave install` accepts.
    public static let allowedPunctuation = "-_.@,"

    public struct Problem: Equatable, Sendable {
        public let character: Character
        /// Offset into the string that was checked, so the UI can mark exactly
        /// the character it objects to.
        public let position: Int
    }

    /// ASCII only: a package name is a file-system name the shell will see, so
    /// letters outside ASCII are a typo (or an input-method accident).
    public static func isAllowed(_ character: Character) -> Bool {
        guard character.isASCII else { return false }
        return character.isLetter || character.isNumber || allowedPunctuation.contains(character)
    }

    public static func problems(in name: String) -> [Problem] {
        name.enumerated().compactMap { position, character in
            isAllowed(character) ? nil : Problem(character: character, position: position)
        }
    }

    /// A name may not be empty, may not start with `-` (it would read as a flag)
    /// and may not leave an empty entry between commas.
    public static func isValid(_ raw: String) -> Bool {
        let trimmed = raw.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty, problems(in: trimmed).isEmpty else { return false }

        let entries = trimmed.split(separator: ",", omittingEmptySubsequences: false)
        return entries.allSatisfy { entry in
            let name = entry.split(separator: "@", maxSplits: 1, omittingEmptySubsequences: false)[0]
            return !name.isEmpty && !name.hasPrefix("-")
        }
    }

    /// Why `isValid` said no, for the hint under the field.
    public static func startsWithDash(_ raw: String) -> Bool {
        raw.trimmingCharacters(in: .whitespaces)
            .split(separator: ",", omittingEmptySubsequences: false)
            .contains { $0.hasPrefix("-") }
    }
}
