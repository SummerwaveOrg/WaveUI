import SwiftUI
import WaveKit

/// `wave mirror get --json` + `wave index status --json`, read-only except for
/// refreshing the index. Passwords are masked by the CLI before they get here.
struct ConfigView: View {
    @Environment(AppModel.self) private var model
    @Environment(Localizer.self) private var l
    @State private var isRefreshingIndex = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                HStack {
                    Text(l(.sectionConfig)).font(.title3.weight(.semibold))
                    Spacer()
                    Button {
                        Task {
                            await model.refreshMirrorAndIndex()
                        }
                    } label: {
                        Label(l(.refreshAction), systemImage: "arrow.clockwise")
                    }
                }
                Text(l(.configHint))
                    .font(.caption)
                    .foregroundStyle(Color.waveSecondary)

                mirrorSection
                indexSection
            }
            .padding(16)
            .frame(maxWidth: 900, alignment: .leading)
        }
        .navigationTitle(l(.sectionConfig))
        .task {
            if model.mirror == nil { await model.refreshMirrorAndIndex() }
        }
    }

    private var mirrorSection: some View {
        GroupBox(l(.mirrorTitle)) {
            VStack(alignment: .leading, spacing: 8) {
                if let baseDir = model.cliInfo?.baseDir {
                    Text("base_dir: \(baseDir)")
                        .font(.caption.monospaced())
                        .textSelection(.enabled)
                }
                if let mirrors = model.mirror?.mirrors {
                    Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 6) {
                        GridRow {
                            Text(l(.mirrorTitle)).font(.caption.weight(.semibold))
                            Text(l(.mirrorSource)).font(.caption.weight(.semibold))
                            Text(l(.mirrorValue)).font(.caption.weight(.semibold))
                        }
                        Divider()
                        ForEach(mirrors) { entry in
                            GridRow {
                                Text(entry.name).font(.callout.monospaced())
                                Text(entry.source).font(.caption).foregroundStyle(Color.waveSecondary)
                                Text(entry.value ?? "—")
                                    .font(.caption.monospaced())
                                    .textSelection(.enabled)
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                            }
                        }
                    }
                    .padding(6)
                } else {
                    ProgressView().controlSize(.small).padding(6)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var indexSection: some View {
        GroupBox(l(.indexTitle)) {
            VStack(alignment: .leading, spacing: 8) {
                if let index = model.indexStatus {
                    Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 6) {
                        GridRow {
                            Text(l(.indexPath)).foregroundStyle(Color.waveSecondary)
                            Text(index.path).font(.caption.monospaced()).textSelection(.enabled)
                        }
                        if let age = index.ageSeconds {
                            GridRow {
                                Text(l(.indexAge)).foregroundStyle(Color.waveSecondary)
                                Text(ageText(age)).font(.caption)
                            }
                        }
                        if let packages = index.packages {
                            GridRow {
                                Text(l(.indexPackages)).foregroundStyle(Color.waveSecondary)
                                Text("\(packages)").font(.caption)
                            }
                        }
                        GridRow {
                            Text(l(.indexState)).foregroundStyle(Color.waveSecondary)
                            Text(index.fresh == true ? l(.indexFresh) : l(.indexStale))
                                .font(.caption)
                                .foregroundStyle(index.fresh == true ? .green : .orange)
                        }
                    }
                    .padding(6)
                }

                HStack {
                    if isRefreshingIndex {
                        ProgressView().controlSize(.small)
                    }
                    Button {
                        Task {
                            isRefreshingIndex = true
                            await model.refreshIndex()
                            isRefreshingIndex = false
                        }
                    } label: {
                        Label(l(.refreshIndex), systemImage: "arrow.triangle.2.circlepath")
                    }
                    .disabled(isRefreshingIndex)
                }
                .padding(.leading, 6)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func ageText(_ seconds: Int) -> String {
        if seconds < 60 { return "\(seconds)s" }
        if seconds < 3600 { return "\(seconds / 60)m" }
        return "\(seconds / 3600)h"
    }
}
