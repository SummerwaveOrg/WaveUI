import Foundation
import Observation
import WaveKit

/// App-wide state. Owns one `CatalogStore` and publishes what the screens show.
@MainActor
@Observable
final class AppModel {
    let store: CatalogStore?
    let setupError: String?

    var installed: [InstalledPackage] = []
    var status: InstallStatus?
    var catalogPackages: [CatalogPackage] = []
    var outdated: [OutdatedItem] = []
    var cliInfo: CLIInfo?
    var compatibilityIssue: CompatibilityIssue?

    enum CompatibilityIssue: Equatable {
        case tooNew(protocolNumber: Int, supported: Int)
        case missingCapabilities(version: String, capabilities: [String])
    }
    var doctorFindings: [DoctorFinding] = []
    var mirror: MirrorConfig?
    var indexStatus: IndexStatus?
    var configuration: String = ""
    /// Kept for the status bar count; the Discover list uses `catalogPackages`.
    var catalog: [String] = []
    var isLoading = false
    var errorMessage: String?
    var lastRefresh: Date?

    init(cli: WaveCLI? = nil) {
        if let cli {
            store = CatalogStore(cli: cli)
            setupError = nil
        } else if let located = try? WaveLocator.locate() {
            store = CatalogStore(cli: located)
            setupError = nil
        } else {
            store = nil
            setupError = WaveCLIError.notFound.errorDescription
        }
    }

    func refresh(force: Bool = true) async {
        guard let store else {
            errorMessage = setupError
            return
        }
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        do {
            async let info = store.versionInfo()
            async let inventory = store.status()
            async let list = store.installed()
            async let catalogue = store.catalogDocument(force: force)
            async let updates = store.outdated()

            let probed = try await info
            cliInfo = probed
            compatibilityIssue = Self.compatibilityIssue(for: probed)
            status = try await inventory
            installed = try await list
            let document = try await catalogue
            catalogPackages = document.packages
            catalog = document.packages.map(\.name)
            outdated = try await updates
            lastRefresh = Date()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Nil when the CLI is usable.
    static func compatibilityIssue(for info: CLIInfo) -> CompatibilityIssue? {
        if info.isTooNew {
            return .tooNew(protocolNumber: info.protocolNumber,
                           supported: CLIInfo.supportedProtocol)
        }
        let missing = info.missingRequiredCapabilities
        if !missing.isEmpty {
            return .missingCapabilities(version: info.version, capabilities: missing)
        }
        return nil
    }

    func refreshOutdated() async {
        guard let store else { return }
        do {
            outdated = try await store.outdated()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func refreshMirrorAndIndex() async {
        guard let store else { return }
        do {
            async let mirrors = store.mirrorConfig()
            async let index = store.indexStatus()
            mirror = try await mirrors
            indexStatus = try await index
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func refreshIndex() async {
        guard let store else { return }
        do {
            try await store.refreshIndex()
            indexStatus = try await store.indexStatus()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func refreshDoctor() async {
        guard let store else { return }
        do {
            doctorFindings = try await store.doctor()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func info(_ name: String, force: Bool = false) async -> Result<PackageInfo, Error> {
        guard let store else {
            return .failure(WaveCLIError.notFound)
        }
        do {
            return .success(try await store.info(name, force: force))
        } catch {
            return .failure(error)
        }
    }
}
