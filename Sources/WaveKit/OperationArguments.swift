import Foundation

/// The arguments an install / upgrade / reinstall run carries.
///
/// Only the flags worth offering as controls live as properties; anything else
/// goes through `extraArguments`, which is split with shell-like quoting so
/// `--proxy "http://127.0.0.1:8080"` behaves the way it would in a terminal.
///
/// `--remove-old-versions` is accepted by `wave upgrade` only, so it is emitted
/// only for that operation — otherwise the CLI would refuse the whole run with
/// "illegal option". The UI greys the toggle out for the same reason.
public struct OperationArguments: Sendable, Equatable {
    public var operation: WaveCLI.Operation
    public var packages: [String]
    public var resume: Bool
    public var removeOldVersions: Bool
    public var maxTime: String
    public var contentTime: String
    public var connectTimeout: String
    public var extraArguments: String
    /// Pass `-y`: the confirmation has already happened in the UI (including the
    /// dangerous-arguments dialog). Without it the CLI refuses in a non-tty.
    public var assumeYes: Bool
    /// `upgrade --all`: every installed package, so `packages` must stay empty.
    public var upgradeAll: Bool

    public init(
        operation: WaveCLI.Operation = .install,
        packages: [String] = [],
        resume: Bool = false,
        removeOldVersions: Bool = false,
        maxTime: String = "",
        contentTime: String = "",
        connectTimeout: String = "",
        extraArguments: String = "",
        assumeYes: Bool = true,
        upgradeAll: Bool = false,
    ) {
        self.operation = operation
        self.packages = packages
        self.resume = resume
        self.removeOldVersions = removeOldVersions
        self.maxTime = maxTime
        self.contentTime = contentTime
        self.connectTimeout = connectTimeout
        self.extraArguments = extraArguments
        self.assumeYes = assumeYes
        self.upgradeAll = upgradeAll
    }

    public var removeOldVersionsAvailable: Bool { operation == .upgrade }

    public var isEmptyPackageList: Bool {
        if upgradeAll && operation == .upgrade { return false }
        return packages.allSatisfy { $0.trimmingCharacters(in: .whitespaces).isEmpty }
    }

    /// The argv handed to `wave` (without `--json-progress`; `WaveCLI.operation`
    /// appends that).
    public func argumentList() -> [String] {
        var arguments = [operation.rawValue]
        let usesAll = upgradeAll && operation == .upgrade
        arguments += usesAll ? [] : packages.filter { !$0.isEmpty }
        if usesAll {
            arguments.append("--all")
        }
        if resume {
            arguments.append("--continue")
        }
        if removeOldVersions && removeOldVersionsAvailable {
            arguments.append("--remove-old-versions")
        }
        appendValue("--max-time", maxTime, into: &arguments)
        appendValue("--content-time", contentTime, into: &arguments)
        appendValue("--connect-timeout", connectTimeout, into: &arguments)
        if assumeYes {
            arguments.append("--yes")
        }
        // Last, so a trailing `--` keeps its meaning: everything the user typed
        // stays after it and nothing of ours lands on the far side.
        arguments += ShellWords.split(extraArguments)
        return arguments
    }

    /// `wave …` as the user would type it, for the "this is what will run" preview.
    public var preview: String {
        (["wave"] + argumentList()).joined(separator: " ")
    }

    private func appendValue(_ flag: String, _ text: String, into arguments: inout [String]) {
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else { return }
        arguments.append(flag)
        arguments.append(value)
    }
}

/// Splits a free-form argument string the way a POSIX shell would for the simple
/// cases people actually type: whitespace separates, quotes group, and a
/// backslash inside double quotes escapes the next character.
///
/// This is deliberately not a full shell parser — no expansions, no globbing, no
/// substitutions. It exists so a quoted proxy URL or a path with spaces survives
/// as one argument.
public enum ShellWords {
    public static func split(_ text: String) -> [String] {
        var words: [String] = []
        var current = ""
        var started = false
        var quote: Character?
        var escapeNext = false

        for character in text {
            if escapeNext {
                current.append(character)
                started = true
                escapeNext = false
                continue
            }

            switch character {
            case "\\" where quote == "\"":
                escapeNext = true
            case "\"":
                if quote == "\"" {
                    quote = nil
                } else if quote == nil {
                    quote = "\""
                    started = true
                } else {
                    current.append(character)
                }
            case "'":
                if quote == "'" {
                    quote = nil
                } else if quote == nil {
                    quote = "'"
                    started = true
                } else {
                    current.append(character)
                }
            case " ", "\t", "\n":
                if quote != nil {
                    current.append(character)
                } else if started {
                    words.append(current)
                    current = ""
                    started = false
                }
            default:
                current.append(character)
                started = true
            }
        }

        if started {
            words.append(current)
        }
        return words
    }
}
