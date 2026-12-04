import Foundation

/// Reads the mirror settings back out of the user's shell.
///
/// The CLI takes the mirror domains and credentials from its environment, and a
/// GUI opened from Finder inherits none of it: those variables live in
/// `~/.zshrc`, `~/.bashrc`, `~/.config/fish/config.fish` and friends. There is no
/// way to know which shell the user actually uses, so each installed shell is
/// asked for its environment in turn, and only the mirror keys are kept.
public enum ShellEnvironment {
    /// The variables the CLI reads for mirrors and credentials.
    public static let mirrorPrefixes = ["SUMMERWAVE_", "MACWAVE_"]

    /// Order matters: when two shells define the same key, the earlier one wins.
    /// zsh comes first because it is the default shell on macOS.
    public static let defaultShells = [
        "/bin/zsh",
        "/bin/bash",
        "/opt/homebrew/bin/fish",
        "/usr/local/bin/fish",
        "/usr/bin/fish",
    ]

    public static func mirrorVariables(shells: [String] = defaultShells,
                                       timeout: TimeInterval = 2) -> [String: String] {
        var found: [String: String] = [:]
        for shell in shells where FileManager.default.isExecutableFile(atPath: shell) {
            for (key, value) in environment(shell: shell, timeout: timeout)
            where isMirrorKey(key) && found[key] == nil {
                found[key] = value
            }
        }
        return found
    }

    public static func isMirrorKey(_ key: String) -> Bool {
        mirrorPrefixes.contains { key.hasPrefix($0) }
    }

    /// Interactive on purpose: `~/.zshrc` and `~/.bashrc` are only read by
    /// interactive shells. Login on top of that brings in the profile files.
    static func environment(shell: String, timeout: TimeInterval) -> [String: String] {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: shell)
        process.arguments = ["-i", "-l", "-c", "env"]
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice
        process.standardInput = FileHandle.nullDevice

        guard (try? process.run()) != nil else { return [:] }

        // A prompt or a slow plugin in one of those files must not freeze launch.
        let watchdog = DispatchWorkItem {
            if process.isRunning { process.terminate() }
        }
        DispatchQueue.global(qos: .userInitiated).asyncAfter(
            deadline: .now() + timeout, execute: watchdog)

        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        watchdog.cancel()
        process.waitUntilExit()
        return parse(String(decoding: data, as: UTF8.self))
    }

    static func parse(_ text: String) -> [String: String] {
        var values: [String: String] = [:]
        for line in text.split(separator: "\n") {
            guard let equals = line.firstIndex(of: "=") else { continue }
            let key = String(line[line.startIndex..<equals])
            let isValidName = !key.isEmpty
                && key.allSatisfy { $0.isLetter || $0.isNumber || $0 == "_" }
            guard isValidName else { continue }
            values[key] = String(line[line.index(after: equals)...])
        }
        return values
    }
}
