import Foundation

/// Finds the `wave` executable.
///
/// The installed CLI lives at `/opt/macwave/lib/wave` (there is no `bin/wave`);
/// `wave shellenv` puts both `bin` and `lib` on PATH. The app is macOS-only, so
/// it looks in that absolute location instead of searching PATH — Wave Terminal
/// ships a `wave` too, and the app must never drive that one. `WAVEUI_WAVE`
/// overrides the path for tests.
public enum WaveLocator {
    public static func locate() throws -> WaveCLI {
        let environment = ProcessInfo.processInfo.environment

        if let override = environment["WAVEUI_WAVE"], !override.isEmpty {
            let url = URL(fileURLWithPath: override)
            guard FileManager.default.isExecutableFile(atPath: url.path) else {
                throw WaveCLIError.notFound
            }
            return WaveCLI(executable: url)
        }

        let candidates = [
            "/opt/macwave/lib/wave",
            "/opt/macwave/bin/wave",
        ]
        for path in candidates where FileManager.default.isExecutableFile(atPath: path) {
            return WaveCLI(executable: URL(fileURLWithPath: path))
        }

        // No PATH search on purpose: Wave Terminal installs a `wave` of its own,
        // and updating (or asking) the wrong one would be worse than failing.
        throw WaveCLIError.notFound
    }
}
