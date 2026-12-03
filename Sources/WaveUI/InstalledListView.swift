import SwiftUI
import WaveKit

struct InstalledListView: View {
    @Environment(AppModel.self) private var model
    @Binding var selection: String?
    @State private var search = ""

    private var filtered: [InstalledPackage] {
        guard !search.isEmpty else { return model.installed }
        return model.installed.filter { $0.name.localizedCaseInsensitiveContains(search) }
    }

    var body: some View {
        List(filtered, selection: $selection) { package in
            PackageRow(
                name: package.name,
                detail: versionSummary(package),
            )
            .tag(package.name)
        }
        .navigationTitle("Installed")
        .searchable(text: $search, placement: .toolbar, prompt: "Filter installed packages")
        .overlay {
            if model.isLoading && model.installed.isEmpty {
                ProgressView("Reading installed packages…")
            } else if model.installed.isEmpty && !model.isLoading {
                ContentUnavailableView(
                    "Nothing installed",
                    systemImage: "cube.box",
                    description: Text("Install a package with `wave install <name>`."),
                )
            }
        }
    }

    private func versionSummary(_ package: InstalledPackage) -> String {
        if package.installed.count == 1 {
            return "Version \(package.installed[0])"
        }
        return "\(package.installed.count) versions: \(package.installed.joined(separator: ", "))"
    }
}
