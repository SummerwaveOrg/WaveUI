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
    /// Shared geometry for the sliding selection pill.
    @Namespace private var filterPill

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
        .onChange(of: filter) { _, newValue in
            if newValue == .dependencies {
                hideDependencies = false
            }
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
    ///
    /// Liquid Glass (macOS 26) instead of a drawn background: the system
    /// material picks up the window content behind it, and `.interactive()`
    /// gives the field the standard hover/press response.
    private var searchBar: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(Color.waveSecondary)
                .font(.callout)
            TextField("", text: $search)
                .textFieldStyle(.plain)
                .font(.callout)
                .focused($searchFocused)
                .accessibilityLabel(l(.filterInstalled))
            if !search.isEmpty {
                Button {
                    search = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(Color.waveTertiary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(l(.cancel))
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .glassEffect(.regular.interactive(), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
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
                    .foregroundStyle(Color.waveSecondary)
                Spacer()
            }

            HStack(spacing: 14) {
                // A hand-rolled segmented control rather than
                // `Picker(.segmented)`: the system control draws its own
                // background, which would sit as a second layer inside a glass
                // capsule. Same Liquid Glass material as the search field.
                HStack(spacing: 2) {
                    ForEach(Filter.allCases) { item in
                        Button {
                            withAnimation(.smooth(duration: 0.28)) { filter = item }
                        } label: {
                            Text(item.title(l))
                                .font(.callout.weight(filter == item ? .semibold : .regular))
                                .foregroundStyle(filter == item ? Color.white : Color.waveSecondary)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 5)
                                .background {
                                    if filter == item {
                                        // One pill, moved between buttons: the
                                        // matched geometry makes the selection
                                        // slide instead of blinking.
                                        // Accent fill with white text: the
                                        // system's selected-segment look.
                                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                                            .fill(Color.accentColor)
                                            .matchedGeometryEffect(id: "filter-pill", in: filterPill)
                                    }
                                }
                                .contentShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(filter == item ? [.isSelected] : [])
                    }
                }
                .padding(3)
                .glassEffect(.regular.interactive(),
                             in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .fixedSize()
                .animation(.smooth(duration: 0.28), value: filter)

                // The label is a separate Text on purpose: `Toggle(text, isOn:)`
                // with `.switch` lets the label collapse to zero width when the
                // row gets tight, which is how this shipped without its text.
                HStack(spacing: 6) {
                    Toggle("", isOn: $hideDependencies)
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .controlSize(.small)
                        // The dependency filter shows nothing but dependencies,
                        // so hiding them here would empty the list for no reason.
                        .disabled(filter == .dependencies)
                    Text(l(.hideDependencies))
                        .font(.callout)
                        .fixedSize()
                        .foregroundStyle(Color.waveSecondary)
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
            InstalledRow(package: package, isSelected: selection == package.name)
                .tag(package.name)
                // Lightens the stock selection fill, which is saturated
                // enough to swallow the row's small caption text.
                .listRowBackground(Color.white.opacity(selection == package.name ? 0.14 : 0))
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
                        .foregroundStyle(Color.waveSecondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }
}

private struct InstalledRow: View {
    @Environment(Localizer.self) private var l
    let package: InstalledDetail
    let isSelected: Bool

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            PackageKindIcon(isDependency: package.kind == .dependency)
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
                    .foregroundStyle(isSelected ? Color.white : Color.waveSecondary)
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 3)
    }
}
