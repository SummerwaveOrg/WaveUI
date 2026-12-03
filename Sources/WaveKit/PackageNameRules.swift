import Foundation

/// What may go in the sheet's package field.
///
/// `wave install foo, bar` and `wave install foo bar` are both legal: the CLI
/// splits the command line on whitespace and commas before it checks each name,
/// so this mirrors that instead of refusing spaces outright. What it does refuse
/// is anything that would reach the shell as syntax — `;`, `|`, `&`, `$`, a
/// backtick — because the GUI hands the field over as a single argument and a
/// name needing escapes is a typo.
public enum PackageNameRules {
    /// The CLI's own punctuation set (`config/configpaths.py`), plus `@` for a
    /// version and the two separators.
    public static let allowedPunctuation = "._+-@"

    public struct Problem: Equatable, Sendable {
        public let character: Character
        /// Offset into the string that was checked, so the UI can mark exactly
        /// the character it objects to.
        public let position: Int
    }

    public static func isAllowed(_ character: Character) -> Bool {
        if character == "," || character.isWhitespace { return true }
        guard character.isASCII else { return false }
        return character.isLetter || character.isNumber
            || allowedPunctuation.contains(character)
    }

    /// The names the field asks for, in the order they were typed.
    public static func entries(in raw: String) -> [String] {
        raw.split { $0 == "," || $0.isWhitespace }.map(String.init)
    }

    public static func problems(in raw: String) -> [Problem] {
        raw.enumerated().compactMap { position, character in
            isAllowed(character) ? nil : Problem(character: character, position: position)
        }
    }

    /// Names must start with a letter or digit: a leading `-` reads as a flag and
    /// a leading `.` is a hidden file.
    public static func startsBadly(_ entry: String) -> Bool {
        guard let first = entry.first else { return false }
        return !(first.isASCII && (first.isLetter || first.isNumber))
    }

    public static func isValid(_ raw: String) -> Bool {
        let entries = entries(in: raw)
        guard !entries.isEmpty, problems(in: raw).isEmpty else { return false }
        return !entries.contains(where: startsBadly)
    }

    /// True when the field holds something the rules refuse, for the hint.
    public static func hasProblem(_ raw: String) -> Bool {
        !entries(in: raw).isEmpty && !isValid(raw)
    }
}
