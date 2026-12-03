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

    public func invalidate() {
        cachedCatalog = []
        catalogFetchedAt = nil
        cachedInfo.removeAll()
    }
}
