import Foundation

/// Everything a `wave` invocation produced. Kept as raw text so callers can log
/// it unchanged; decoding happens in the typed helpers below.
public struct WaveCommandResult: Sendable {
    public let stdout: String
    public let stderr: String
    public let exitCode: Int32

    public var succeeded: Bool { exitCode == 0 }

    /// The CLI's own error text, without the emoji prefix, for display.
    public var message: String {
        let text = stderr.isEmpty ? stdout : stderr
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

public enum WaveCLIError: Error, LocalizedError, Sendable {
    case notFound
    case launchFailed(String)
    case commandFailed(exitCode: Int32, message: String)
    case decodeFailed(String)

    public var errorDescription: String? {
        switch self {
        case .notFound:
            "Could not find the `wave` executable. Set WAVEUI_WAVE or install Summerwave at /opt/macwave."
        case let .launchFailed(message):
            "Could not start `wave`: \(message)"
        case let .commandFailed(exitCode, message):
            message.isEmpty ? "`wave` exited with status \(exitCode)." : message
        case let .decodeFailed(message):
            "Could not read `wave` output: \(message)"
        }
    }
}

/// Thin wrapper around the `wave` process.
///
/// The GUI never reimplements version comparison, platform tags or mirror auth:
/// it only calls the CLI and reads the JSON added in the `uiadapt` branch.
public struct WaveCLI: Sendable {
    public let executable: URL

    public init(executable: URL) {
        self.executable = executable
    }

    // MARK: - Typed entry points

    public func installed() async throws -> [InstalledPackage] {
        let result = try await run(["list", "--json"])
        return try decode(InstalledList.self, from: result).packages
    }

    public func catalog() async throws -> [String] {
        let result = try await run(["search", "--all", "--json"])
        return try decode(SearchResult.self, from: result).packages
    }

    public func info(_ name: String) async throws -> PackageInfo {
        let result = try await run(["info", name, "--json"])
        return try decode(PackageInfo.self, from: result)
    }

    /// `wave linkquery --all --raw`: one `name@version` per linked package.
    public func linkedVersions() async throws -> [String: String] {
        let result = try await run(["linkquery", "--all", "--raw"])
        var links: [String: String] = [:]
        for line in result.stdout.split(separator: "\n") {
            let parts = line.split(separator: "@", maxSplits: 1)
            guard parts.count == 2 else { continue }
            links[String(parts[0])] = String(parts[1])
        }
        return links
    }

    // MARK: - Process

    /// Runs `wave` and returns its captured output.
    ///
    /// M0 only calls short, read-only commands (`list`, `search`, `info`,
    /// `linkquery`), whose output is far below the pipe buffer. Streaming
    /// (needed for install/upgrade progress) is deliberately deferred to M2.
    public func run(_ arguments: [String]) async throws -> WaveCommandResult {
        let executable = self.executable
        return try await Task.detached(priority: .userInitiated) {
            let process = Process()
            process.executableURL = executable
            process.arguments = arguments

            let stdoutPipe = Pipe()
            let stderrPipe = Pipe()
            process.standardOutput = stdoutPipe
            process.standardError = stderrPipe

            do {
                try process.run()
            } catch {
                throw WaveCLIError.launchFailed(error.localizedDescription)
            }

            process.waitUntilExit()

            let stdoutData = stdoutPipe.fileHandleForReading.readDataToEndOfFile()
            let stderrData = stderrPipe.fileHandleForReading.readDataToEndOfFile()

            return WaveCommandResult(
                stdout: String(decoding: stdoutData, as: UTF8.self),
                stderr: String(decoding: stderrData, as: UTF8.self),
                exitCode: process.terminationStatus,
            )
        }.value
    }

    private func decode<T: Decodable>(_ type: T.Type, from result: WaveCommandResult) throws -> T {
        guard result.succeeded else {
            throw WaveCLIError.commandFailed(exitCode: result.exitCode, message: result.message)
        }
        do {
            return try JSONDecoder().decode(type, from: Data(result.stdout.utf8))
        } catch {
            throw WaveCLIError.decodeFailed(error.localizedDescription)
        }
    }
}
