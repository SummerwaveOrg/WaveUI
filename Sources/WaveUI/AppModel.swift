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
    var doctorFindings: [DoctorFinding] = []
    var configuration: String = ""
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
            async let inventory = store.status()
            async let list = store.installed()
            async let catalogue = store.catalog(force: force)
            status = try await inventory
            installed = try await list
            catalog = try await catalogue
            lastRefresh = Date()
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

    func refreshConfiguration() async {
        guard let store else { return }
        do {
            configuration = try await store.configuration()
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
