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
    /// Extra variables for the child process — the mirror settings read back from
    /// the user's shell, which a GUI launched from Finder would otherwise lack.
    public let environment: [String: String]

    public init(executable: URL, environment: [String: String] = [:]) {
        self.executable = executable
        self.environment = environment
    }

    // MARK: - Typed entry points

    // MARK: - 0.2.0 contract

    /// `wave version --json`. Never throws for a *missing* protocol: an old CLI
    /// exits non-zero here, and the caller treats that as "not supported".
    public func versionInfo() async throws -> CLIInfo {
        let result = try await run(["version", "--json"])
        return try decode(CLIInfo.self, from: result)
    }

    public func catalogDocument() async throws -> CatalogDocument {
        let result = try await run(["catalog", "--json"])
        return try decode(CatalogDocument.self, from: result)
    }

    /// Only packages with a newer version (the CLI filters `up-to-date` out).
    public func outdated() async throws -> [OutdatedItem] {
        let result = try await run(["outdated", "--json"])
        return try decode([OutdatedItem].self, from: result)
    }

    public func mirrorConfig() async throws -> MirrorConfig {
        let result = try await run(["mirror", "get", "--json"])
        return try decode(MirrorConfig.self, from: result)
    }

    public func indexStatus() async throws -> IndexStatus {
        let result = try await run(["index", "status", "--json"])
        return try decode(IndexStatus.self, from: result)
    }

    /// Downloads a fresh index snapshot. Human output; the caller only needs the
    /// exit code and the refreshed `index status`.
    public func refreshIndex() async throws -> WaveCommandResult {
        try await run(["index", "refresh"])
    }

    public func installed() async throws -> [InstalledPackage] {
        let result = try await run(["list", "--json"])
        return try decode(InstalledList.self, from: result).packages
    }

    public func catalog() async throws -> [String] {
        let result = try await run(["search", "--all", "--json"])
        return try decode(SearchResult.self, from: result).packages
    }

    public func status() async throws -> InstallStatus {
        let result = try await run(["status", "--json"])
        return try decode(InstallStatus.self, from: result)
    }

    /// `wave doctor --raw`. Note: the exit code is the *number of findings*, so
    /// `run()` succeeding or failing is not the signal — the parsed lines are.
    public func doctor() async throws -> [DoctorFinding] {
        let result = try await run(["doctor", "--raw"])
        return DoctorFinding.parse(result.stdout)
    }

    /// `wave mirror` and `wave basedir`: the configuration the CLI actually uses.
    /// Passwords in the mirror output are already masked by the CLI.
    public func configuration() async throws -> String {
        async let mirror = run(["mirror"])
        async let base = run(["basedir", "--raw"])
        let (mirrorResult, baseResult) = try await (mirror, base)
        return [
            "base_dir\n" + baseResult.stdout.trimmingCharacters(in: .whitespacesAndNewlines),
            "mirror\n" + mirrorResult.stdout.trimmingCharacters(in: .whitespacesAndNewlines),
        ].joined(separator: "\n\n")
    }

    /// `wave selfupdate`: downloads the build published by the project and
    /// replaces the installed CLI in place. The CLI prints its own progress, so
    /// the caller shows the raw output instead of decoding anything.
    public func selfUpdate() async throws -> WaveCommandResult {
        try await run(["selfupdate"])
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
    /// Both pipes are drained while the child runs. Reading them only after
    /// `waitUntilExit()` deadlocks as soon as the output outgrows the pipe
    /// buffer — `wave status --json` for a few dozen packages already does.
    public func run(_ arguments: [String]) async throws -> WaveCommandResult {
        let executable = self.executable
        let extra = environment
        return try await Task.detached(priority: .userInitiated) {
            let process = Process()
            process.executableURL = executable
            process.arguments = arguments
            process.apply(extra)

            let stdoutPipe = Pipe()
            let stderrPipe = Pipe()
            process.standardOutput = stdoutPipe
            process.standardError = stderrPipe

            do {
                try process.run()
            } catch {
                throw WaveCLIError.launchFailed(error.localizedDescription)
            }

            async let stdoutData = Self.drain(stdoutPipe.fileHandleForReading)
            async let stderrData = Self.drain(stderrPipe.fileHandleForReading)
            let (out, err) = await (stdoutData, stderrData)

            process.waitUntilExit()

            return WaveCommandResult(
                stdout: String(decoding: out, as: UTF8.self),
                stderr: String(decoding: err, as: UTF8.self),
                exitCode: process.terminationStatus,
            )
        }.value
    }

    /// `readDataToEndOfFile` blocks, so it runs off the cooperative pool.
    private static func drain(_ handle: FileHandle) async -> Data {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                continuation.resume(returning: (try? handle.readToEnd()) ?? Data())
            }
        }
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

// MARK: - Streaming (M2: --json-progress)

extension WaveCLI {
    /// Mutating operations the CLI can report as NDJSON.
    public enum Operation: String, Sendable {
        case install
        case upgrade
        case reinstall
    }

    /// Runs a mutating command with `--json-progress` and yields its events.
    ///
    /// The CLI enforces one mutating run at a time through its own tree lock, so
    /// callers do not need an app-side queue; they should still disable the
    /// button while a run is in flight.
    ///
    /// stdout must be pure NDJSON (human output is redirected to /dev/null by the
    /// CLI), which is why every line that does not decode is skipped rather than
    /// treated as a fatal error: a stray library warning must not abort an install.
    public func operation(_ operation: Operation, packages: [String], extraFlags: [String] = [])
        -> AsyncThrowingStream<WaveEvent, Error>
    {
        let arguments = [operation.rawValue] + packages + extraFlags + ["--json-progress"]
        return stream(arguments)
    }

    public func stream(_ arguments: [String]) -> AsyncThrowingStream<WaveEvent, Error> {
        let executable = self.executable
        let extra = environment
        return AsyncThrowingStream { continuation in
            let process = Process()
            process.executableURL = executable
            process.arguments = arguments
            process.apply(extra)

            let stdoutPipe = Pipe()
            let stderrPipe = Pipe()
            process.standardOutput = stdoutPipe
            process.standardError = stderrPipe

            do {
                try process.run()
            } catch {
                continuation.finish(throwing: WaveCLIError.launchFailed(error.localizedDescription))
                return
            }

            // stderr is drained concurrently: a chatty traceback would otherwise
            // fill the pipe buffer and deadlock the child.
            let stderrBox = StderrBox()
            let stderrReader = Task.detached {
                let data = stderrPipe.fileHandleForReading.readDataToEndOfFile()
                stderrBox.set(String(decoding: data, as: UTF8.self))
            }

            let reader = Task.detached {
                var buffer = Data()
                var sawErrorEvent = false

                func emit(line: String) {
                    let trimmed = line.trimmingCharacters(in: .whitespaces)
                    guard !trimmed.isEmpty else { return }
                    guard let event = try? JSONDecoder().decode(WaveEvent.self, from: Data(trimmed.utf8))
                    else { return }
                    if case .error = event { sawErrorEvent = true }
                    continuation.yield(event)
                }

                while true {
                    let chunk = stdoutPipe.fileHandleForReading.availableData
                    if chunk.isEmpty { break }
                    buffer.append(chunk)
                    while let newline = buffer.firstIndex(of: 0x0A) {
                        let lineData = buffer[buffer.startIndex..<newline]
                        buffer.removeSubrange(buffer.startIndex...newline)
                        emit(line: String(decoding: lineData, as: UTF8.self))
                    }
                }
                // A last line without a trailing newline is still a valid event.
                emit(line: String(decoding: buffer, as: UTF8.self))

                process.waitUntilExit()
                await stderrReader.value
                let message = stderrBox.value.trimmingCharacters(in: .whitespacesAndNewlines)

                if process.terminationStatus != 0 && !sawErrorEvent {
                    continuation.finish(throwing: WaveCLIError.commandFailed(
                        exitCode: process.terminationStatus,
                        message: message.isEmpty
                            ? "`wave \(arguments.joined(separator: " "))` exited with status \(process.terminationStatus)."
                            : message,
                    ))
                } else {
                    continuation.finish()
                }
            }

            continuation.onTermination = { _ in
                if process.isRunning { process.terminate() }
                reader.cancel()
                stderrReader.cancel()
            }
        }
    }
}

/// Small mutable box so two detached tasks can hand the stderr text over.
private final class StderrBox: @unchecked Sendable {
    private let lock = NSLock()
    private var text = ""

    func set(_ value: String) {
        lock.lock()
        text = value
        lock.unlock()
    }

    var value: String {
        lock.lock()
        defer { lock.unlock() }
        return text
    }
}

private extension Process {
    /// Merge extra variables into the inherited environment.
    func apply(_ extra: [String: String]) {
        guard !extra.isEmpty else { return }
        environment = ProcessInfo.processInfo.environment.merging(extra) { _, new in new }
    }
}
