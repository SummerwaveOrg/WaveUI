import SwiftUI
import WaveKit

struct PackageDetailView: View {
    let packageName: String
    @Environment(AppModel.self) private var model
    @State private var info: PackageInfo?
    @State private var errorMessage: String?

    var body: some View {
        Group {
            if let info {
                detail(info)
            } else if let errorMessage {
                ContentUnavailableView(
                    "Could not load \(packageName)",
                    systemImage: "exclamationmark.triangle",
                    description: Text(errorMessage),
                )
            } else {
                ProgressView("Loading \(packageName)…")
            }
        }
        .navigationTitle(packageName)
        .task(id: packageName) {
            await load()
        }
    }

    private func load() async {
        errorMessage = nil
        switch await model.info(packageName) {
        case let .success(value):
            info = value
        case let .failure(error):
            errorMessage = error.localizedDescription
        }
    }

    @ViewBuilder
    private func detail(_ info: PackageInfo) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header(info)
                metadata(info)
                if let deps = info.deps, !deps.isEmpty {
                    dependencies(deps)
                }
                if let license = info.license, !license.isEmpty {
                    textSection("License", license)
                }
            }
            .padding(24)
            .frame(maxWidth: 760, alignment: .leading)
        }
    }

    private func header(_ info: PackageInfo) -> some View {
        HStack(alignment: .top, spacing: 16) {
            Image(systemName: "shippingbox.fill")
                .font(.system(size: 44))
                .foregroundStyle(.tint)

            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    Text(info.displayName)
                        .font(.largeTitle.bold())
                    if info.isInstalled {
                        Text("Installed")
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(.green.opacity(0.15), in: Capsule())
                            .foregroundStyle(.green)
                    }
                }
                if let description = info.description {
                    Text(description)
                        .font(.title3)
                        .foregroundStyle(.secondary)
                }
                if let author = info.author {
                    Text(author)
                        .font(.callout)
                        .foregroundStyle(.tertiary)
                }
            }
            Spacer(minLength: 0)
        }
    }

    private func metadata(_ info: PackageInfo) -> some View {
        GroupBox("Details") {
            Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 8) {
                row("Latest", info.availableVersion ?? "—")
                row("Installed", info.installed.isEmpty ? "—" : info.installed.joined(separator: ", "))
                row("Available", info.available.isEmpty ? "—" : info.available.joined(separator: ", "))
                if let minOS = info.minOS {
                    row("Requires macOS", "\(minOS) or later")
                }
                if let binName = info.binName {
                    row("Binary", binName)
                }
                if let homepage = info.homepage, let url = URL(string: homepage) {
                    GridRow {
                        Text("Homepage").foregroundStyle(.secondary)
                        Link(homepage, destination: url)
                            .lineLimit(1)
                    }
                }
            }
            .padding(8)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func row(_ label: String, _ value: String) -> some View {
        GridRow {
            Text(label).foregroundStyle(.secondary)
            Text(value).textSelection(.enabled)
        }
    }

    private func dependencies(_ deps: [String]) -> some View {
        GroupBox("Dependencies (\(deps.count))") {
            VStack(alignment: .leading, spacing: 4) {
                ForEach(deps, id: \.self) { dependency in
                    Text(dependency).font(.callout.monospaced())
                }
            }
            .padding(8)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func textSection(_ title: String, _ body: String) -> some View {
        GroupBox(title) {
            Text(body)
                .font(.callout)
                .textSelection(.enabled)
                .padding(8)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
