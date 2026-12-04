import Foundation

/// Caches the two things every screen needs: the installed list and the catalog
/// of package names.
///
/// The CLI reads the index live on every `search` / `info` call and keeps no
/// local cache, so without this the Browse screen would hit the mirror on every
/// keystroke. `info` results are cached per package and only refetched on demand.
public actor CatalogStore {
    private let cli: WaveCLI
    private let ttl: TimeInterval

    private var cachedCatalog: [String] = []
    private var catalogFetchedAt: Date?
    private var cachedInfo: [String: PackageInfo] = [:]

    public init(cli: WaveCLI, ttl: TimeInterval = 600) {
        self.cli = cli
        self.ttl = ttl
    }

    public func installed() async throws -> [InstalledPackage] {
        try await cli.installed()
    }

    public func versionInfo() async throws -> CLIInfo {
        try await cli.versionInfo()
    }

    public func catalogDocument(force: Bool = false) async throws -> CatalogDocument {
        try await cli.catalogDocument()
    }

    public func outdated() async throws -> [OutdatedItem] {
        try await cli.outdated()
    }

    public func mirrorConfig() async throws -> MirrorConfig {
        try await cli.mirrorConfig()
    }

    public func indexStatus() async throws -> IndexStatus {
        try await cli.indexStatus()
    }

    public func refreshIndex() async throws {
        _ = try await cli.refreshIndex()
        invalidate()
    }

    public func status() async throws -> InstallStatus {
        try await cli.status()
    }

    public func doctor() async throws -> [DoctorFinding] {
        try await cli.doctor()
    }

    public func selfUpdate() async throws -> WaveCommandResult {
        try await cli.selfUpdate()
    }

    public func configuration() async throws -> String {
        try await cli.configuration()
    }

    public func catalog(force: Bool = false) async throws -> [String] {
        if !force, let catalogFetchedAt, Date().timeIntervalSince(catalogFetchedAt) < ttl {
            return cachedCatalog
        }
        let packages = try await cli.catalog()
        cachedCatalog = packages
        catalogFetchedAt = Date()
        return packages
    }

    public func info(_ name: String, force: Bool = false) async throws -> PackageInfo {
        if !force, let cached = cachedInfo[name] {
            return cached
        }
        let info = try await cli.info(name)
        cachedInfo[name] = info
        return info
    }

    public func linkedVersions() async throws -> [String: String] {
        try await cli.linkedVersions()
    }

    /// Starts a mutating run and streams its `--json-progress` events.
    ///
    /// The cache is dropped when the stream finishes, so the next `installed()`
    /// or `info()` sees the post-install state instead of the pre-install one.
    public func operation(_ arguments: [String]) -> AsyncThrowingStream<WaveEvent, Error> {
        let base = cli.stream(arguments + ["--json-progress"])
        return AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    for try await event in base {
                        continuation.yield(event)
                    }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
                invalidate()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    public func invalidate() {
        cachedCatalog = []
        catalogFetchedAt = nil
        cachedInfo.removeAll()
    }
}
