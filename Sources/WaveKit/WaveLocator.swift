import Foundation

/// Finds the `wave` executable.
///
/// The installed CLI lives at `/opt/macwave/lib/wave` (there is no `bin/wave`);
/// `wave shellenv` puts both `bin` and `lib` on PATH. We check the known location
/// first so the app also works when launched from Finder, where PATH is minimal.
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

        if let found = which("wave") {
            return WaveCLI(executable: URL(fileURLWithPath: found))
        }

        throw WaveCLIError.notFound
    }

    private static func which(_ name: String) -> String? {
        let searchPath = ProcessInfo.processInfo.environment["PATH"]
            ?? "/usr/local/bin:/opt/homebrew/bin:/usr/bin:/bin:/usr/sbin:/sbin"
        for directory in searchPath.split(separator: ":") {
            let candidate = "\(directory)/\(name)"
            if FileManager.default.isExecutableFile(atPath: candidate) {
                return candidate
            }
        }
        return nil
    }
}
