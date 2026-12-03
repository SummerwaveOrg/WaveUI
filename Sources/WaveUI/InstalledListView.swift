import SwiftUI
import WaveKit

/// Installed packages, laid out like BrewUI's list: a header with a count, a
/// kind filter, a "hide dependencies" switch, and rows showing the kind badge
/// and the linked state.
struct InstalledListView: View {
    @Environment(AppModel.self) private var model
    @Environment(Localizer.self) private var l
    @Binding var selection: String?
    @State private var search = ""
    @State private var filter: Filter = .all
    @State private var hideDependencies = false
    @FocusState private var searchFocused: Bool

    enum Filter: String, CaseIterable, Identifiable {
        case all, packages, dependencies
        var id: String { rawValue }

        @MainActor func title(_ l: Localizer) -> String {
            switch self {
            case .all: l(.filterAll)
            case .packages: l(.filterPackages)
            case .dependencies: l(.filterDependencies)
            }
        }
    }

    private var allPackages: [InstalledDetail] {
        model.status?.packages ?? []
    }

    private var visible: [InstalledDetail] {
        allPackages.filter { package in
            if hideDependencies && package.kind == .dependency { return false }
            switch filter {
            case .all: break
            case .packages: if package.kind != .package { return false }
            case .dependencies: if package.kind != .dependency { return false }
            }
            guard !search.isEmpty else { return true }
            return package.name.localizedCaseInsensitiveContains(search)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            searchBar
            header
            Divider()
            list
        }
        .navigationTitle(l(.sectionInstalled))
        .background {
            // ⌘F used to be provided by `.searchable`; keep the shortcut after
            // moving the field into the column.
            Button("") { searchFocused = true }
                .keyboardShortcut("f", modifiers: .command)
                .opacity(0)
        }
    }

    /// Inline above the list, not in the window toolbar: the toolbar belongs to
    /// the whole window, and this field only filters this column.
    private var searchBar: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
                .font(.callout)
            TextField(l(.filterInstalled), text: $search)
                .textFieldStyle(.plain)
                .font(.callout)
                .focused($searchFocused)
            if !search.isEmpty {
                Button {
                    search = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.tertiary)
                }
                .buttonStyle(.plain)
                .help(l(.cancel))
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 7))
        .overlay(
            RoundedRectangle(cornerRadius: 7)
                .strokeBorder(.quaternary, lineWidth: 1)
        )
        .padding(.horizontal, 16)
        .padding(.top, 12)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text(l(.yourPackages))
                    .font(.title3.weight(.semibold))
                Text(l(.packagesCount, allPackages.count))
                    .font(.callout)
                    .foregroundStyle(.secondary)
                Spacer()
            }

            HStack(spacing: 14) {
                Picker("", selection: $filter) {
                    ForEach(Filter.allCases) { item in
                        Text(item.title(l)).tag(item)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(minWidth: 220, idealWidth: 280, maxWidth: 320)
                .layoutPriority(0)

                // The label is a separate Text on purpose: `Toggle(text, isOn:)`
                // with `.switch` lets the label collapse to zero width when the
                // row gets tight, which is how this shipped without its text.
                HStack(spacing: 6) {
                    Toggle("", isOn: $hideDependencies)
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .controlSize(.small)
                    Text(l(.hideDependencies))
                        .font(.callout)
                        .fixedSize()
                        .foregroundStyle(.secondary)
                }
                .layoutPriority(1)

                Spacer(minLength: 0)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    private var list: some View {
        List(visible, selection: $selection) { package in
            InstalledRow(package: package)
                .tag(package.name)
        }
        .listStyle(.inset)
        .overlay {
            if model.isLoading && allPackages.isEmpty {
                ProgressView(l(.readingInstalled))
            } else if visible.isEmpty {
                VStack(spacing: 10) {
                    AppIconView(size: 72)
                        .opacity(0.85)
                    Text(l(.nothingInstalled))
                        .font(.headline)
                    Text(l(.nothingInstalledDetail))
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }
}

private struct InstalledRow: View {
    @Environment(Localizer.self) private var l
    let package: InstalledDetail

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "shippingbox.fill")
                .foregroundStyle(.orange)
                .padding(.top, 2)

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(package.name)
                        .font(.body.weight(.semibold))
                    Text(package.kind == .package ? l(.kindPackage) : l(.kindDependency))
                        .font(.caption2.weight(.semibold))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(.quaternary, in: Capsule())
                    if package.linked {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                            .font(.caption)
                    }
                }
                Text("v\(package.version)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 3)
    }
}
