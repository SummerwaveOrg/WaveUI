import SwiftUI
import WaveKit

/// One package: the local receipt (from `wave status`) plus the index record
/// (from `wave info`). Mirrors BrewUI's detail pane: a details grid, the
/// dependency list, who depends on it, and the uninstall command ready to copy.
struct PackageDetailView: View {
    let packageName: String
    @Environment(AppModel.self) private var model
    @Environment(Localizer.self) private var l
    @State private var info: PackageInfo?
    @State private var infoError: String?
    @State private var copied = false
    @State private var valueColumnFrame = CGRect.null

    static let valueColumnSpace = "detailValueColumn"
    /// Every side of the value card is inset by this much, so the text sits the
    /// same distance from the top, bottom and side edges.
    static let valueInset: CGFloat = 10

    private var installed: InstalledDetail? {
        model.status?.package(named: packageName)
    }

    private var dependents: [String] {
        model.status?.dependents(of: packageName) ?? []
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                header
                detailsSection
                dependenciesSection
                dependentsSection
                uninstallSection
            }
            .padding(24)
            .frame(maxWidth: 820, alignment: .leading)
        }
        .navigationTitle(packageName)
        .task(id: packageName) { await loadInfo() }
    }

    // MARK: - Header

    private var header: some View {
        HStack(alignment: .top, spacing: 16) {
            AppIconView(size: 58)

            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    Text(packageName)
                        .font(.largeTitle.bold())
                    if let installed {
                        Text(installed.kind == .package ? l(.kindPackage) : l(.kindDependency))
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(.quaternary, in: Capsule())
                        if installed.linked {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(.green)
                        }
                    }
                }
                if let description = info?.description {
                    Text(description)
                        .font(.title3)
                        .foregroundStyle(Color.waveSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                } else if let infoError {
                    Text(infoError)
                        .font(.caption)
                        .foregroundStyle(.red)
                }
                if let author = info?.author {
                    Text(author)
                        .font(.callout)
                        .foregroundStyle(Color.waveTertiary)
                        .lineLimit(2)
                }
            }
            Spacer(minLength: 0)
        }
    }

    // MARK: - Details

    private var detailsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(l(.details))
                .font(.headline)
            detailsGrid
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.gray.opacity(0.07),
                    in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(Color.gray.opacity(0.22), lineWidth: 1)
        }
    }

    /// The values column is monospaced and sits on its own warm-grey card; the
    /// labels stay outside it. Each value cell carries its own inset, so the
    /// card can be drawn from the measured cell frames and the text keeps the
    /// same distance from every edge, even when a value wraps.
    private var detailsGrid: some View {
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.waveWarmGrey.opacity(0.10))
                .overlay {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(Color.waveWarmGrey.opacity(0.55), lineWidth: 1)
                }
                .frame(width: valueColumnFrame.width,
                       height: valueColumnFrame.height + Self.valueInset * 2)
                .offset(x: valueColumnFrame.minX,
                        y: valueColumnFrame.minY - Self.valueInset)
                .opacity(valueColumnFrame.isEmpty ? 0 : 1)
                .allowsHitTesting(false)

            Grid(alignment: .leading, horizontalSpacing: 18, verticalSpacing: 8) {
                if let installed {
                    row(l(.installedLabel), "\(installed.name) \(installed.version)")
                    row(l(.latest), info?.availableVersion ?? "—")
                    if let date = installed.installedDate {
                        row(l(.installedOn), date.formatted(date: .abbreviated, time: .shortened))
                    }
                    row(l(.installReason), InstallReasonText.describe(installed, l))
                    row(l(.size), ByteCountFormatter.string(
                        fromByteCount: Int64(installed.sizeBytes), countStyle: .file))
                    if let arch = installed.arch {
                        row(l(.archLabel), arch)
                    }
                    row(l(.pathLabel), installed.path)
                    if !installed.commands.isEmpty {
                        row(l(.commandsLabel), installed.commands.joined(separator: ", "))
                    }
                    if !installed.source.isEmpty {
                        row(l(.sourceLabel), installed.source)
                    }
                } else {
                    row(l(.latest), info?.availableVersion ?? "—")
                }

                if let license = info?.license, !license.isEmpty {
                    GridRow {
                        Text(l(.license)).foregroundStyle(Color.waveSecondary)
                        valueCell(license)
                    }
                }
                if let homepage = info?.homepage, let url = URL(string: homepage) {
                    GridRow {
                        Text(l(.homepage)).foregroundStyle(Color.waveSecondary)
                        Link(destination: url) {
                            Text(homepage)
                                .font(.body.monospaced())
                                .multilineTextAlignment(.leading)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, Self.valueInset)
                        }
                        .measureValueColumn()
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .coordinateSpace(name: Self.valueColumnSpace)
        .onPreferenceChange(ValueColumnFrames.self) { frames in
            valueColumnFrame = frames.reduce(CGRect.null) { $0.union($1) }
        }
    }

    private var dependenciesSection: some View {
        GroupBox(l(.dependencies) + " (\(installed?.deps.count ?? 0))") {
            let deps = installed?.deps ?? []
            if deps.isEmpty {
                Text("—").padding(8).frame(maxWidth: .infinity, alignment: .leading)
            } else {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(deps, id: \.self) { dependency in
                        Text(dependency).font(.callout.monospaced())
                    }
                }
                .padding(8)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private var dependentsSection: some View {
        GroupBox(l(.dependents)) {
            if dependents.isEmpty {
                Text(l(.noneDependents))
                    .foregroundStyle(Color.waveSecondary)
                    .padding(8)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(dependents, id: \.self) { name in
                        Label(name, systemImage: "arrow.turn.down.right")
                            .font(.callout)
                    }
                }
                .padding(8)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    @ViewBuilder
    private var uninstallSection: some View {
        if let installed {
            if installed.isRemovable {
                GroupBox(l(.uninstall)) {
                    HStack(spacing: 10) {
                        Text(uninstallCommand)
                            .font(.callout.monospaced())
                            .textSelection(.enabled)
                        Spacer()
                        Button {
                            copyUninstallCommand()
                        } label: {
                            Label(copied ? l(.copied) : l(.copyCommand),
                                  systemImage: copied ? "checkmark" : "doc.on.doc")
                        }
                        .controlSize(.small)
                    }
                    .padding(8)
                }
            } else {
                // Dependencies are not standalone: they exist for the packages
                // that need them, so offering an uninstall command would invite
                // breaking those packages.
                GroupBox(l(.uninstall)) {
                    Label(l(.dependencyNotRemovable), systemImage: "lock.fill")
                        .font(.callout)
                        .foregroundStyle(Color.waveSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
    }

    private var uninstallCommand: String {
        "wave uninstall \(packageName)"
    }

    private func copyUninstallCommand() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(uninstallCommand, forType: .string)
        copied = true
        Task {
            try? await Task.sleep(for: .seconds(2))
            copied = false
        }
    }

    private func row(_ label: String, _ value: String) -> some View {
        GridRow {
            Text(label).foregroundStyle(Color.waveSecondary)
            valueCell(value)
        }
    }

    private func valueCell(_ value: String) -> some View {
        Text(value)
            .font(.body.monospaced())
            .textSelection(.enabled)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Self.valueInset)
            .measureValueColumn()
    }

    private func loadInfo() async {
        switch await model.info(packageName) {
        case let .success(value): info = value
        case let .failure(error): infoError = error.localizedDescription
        }
    }
}

/// Collects the bounds of the monospaced value cells so one card can be drawn
/// behind all of them.
private struct ValueColumnFrames: PreferenceKey {
    static let defaultValue: [CGRect] = []

    static func reduce(value: inout [CGRect], nextValue: () -> [CGRect]) {
        value += nextValue()
    }
}

private extension View {
    func measureValueColumn() -> some View {
        background(GeometryReader { proxy in
            Color.clear.preference(
                key: ValueColumnFrames.self,
                value: [proxy.frame(in: .named(PackageDetailView.valueColumnSpace))]
            )
        })
    }
}
