import SwiftUI
import WaveKit

/// The whole index, from `wave catalog --json` (a local snapshot). Filtering is
/// done in memory, so typing never hits the network.
struct DiscoverListView: View {
    @Environment(AppModel.self) private var model
    @Environment(Localizer.self) private var l
    let selection: Binding<String?>
    @State private var search = ""

    private var filtered: [CatalogPackage] {
        guard !search.isEmpty else { return model.catalogPackages }
        return model.catalogPackages.filter {
            $0.name.localizedCaseInsensitiveContains(search)
                || ($0.description?.localizedCaseInsensitiveContains(search) ?? false)
        }
    }

    var body: some View {
        List(filtered, id: \.name, selection: selection) { package in
            let isSelected = selection.wrappedValue == package.name
            HStack(alignment: .top, spacing: 10) {
                PackageKindIcon(isDependency: package.kind == .dependency)
                    .padding(.top, 2)

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(package.name).font(.body.weight(.semibold))
                        Text(package.kind == .package ? l(.kindPackage) : l(.kindDependency))
                            .font(.caption2.weight(.semibold))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(.quaternary, in: Capsule())
                        if let latest = package.latest {
                            Text("v\(latest)")
                                .font(.caption)
                                .foregroundStyle(isSelected ? Color.white : Color.waveSecondary)
                        }
                    }
                    if let description = package.description {
                        Text(description)
                            .font(.caption)
                            .foregroundStyle(isSelected ? Color.white : Color.waveSecondary)
                            .lineLimit(2)
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(.vertical, 3)
            .tag(package.name)
        }
        .listStyle(.inset)
        .navigationTitle(l(.sectionDiscover))
        .searchable(text: $search, placement: .toolbar, prompt: l(.searchIndex))
        .overlay {
            if model.isLoading && model.catalogPackages.isEmpty {
                ProgressView(l(.readingIndex))
            } else if filtered.isEmpty {
                ContentUnavailableView.search(text: search)
            }
        }
    }
}
