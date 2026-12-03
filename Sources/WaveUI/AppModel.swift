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
            installed = try await store.installed()
            catalog = try await store.catalog(force: force)
            lastRefresh = Date()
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
