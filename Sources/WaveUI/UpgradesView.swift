import SwiftUI
import WaveKit

/// `wave outdated` — packages with a newer version in the index.
struct UpgradesView: View {
    @Environment(AppModel.self) private var model
    @Environment(Localizer.self) private var l
    @State private var target: String?
    @State private var upgradingAll = false
    @State private var showingSheet = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            Divider()
            list
        }
        .navigationTitle(l(.sectionUpgrades))
        .task { await model.refreshOutdated() }
        .sheet(isPresented: $showingSheet) {
            InstallSheet(
                packageName: target ?? "",
                operation: .upgrade,
                upgradeAll: upgradingAll,
            )
            .environment(model)
        }
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(l(.upgradesTitle))
                .font(.title3.weight(.semibold))
            Text(l(.upgradesCount, model.outdated.count))
                .font(.callout)
                .foregroundStyle(Color.waveSecondary)
            Spacer()
            Button {
                target = ""
                upgradingAll = true
                showingSheet = true
            } label: {
                Label(l(.upgradeAllAction), systemImage: "arrow.up.circle.fill")
            }
            .disabled(model.outdated.isEmpty)
        }
        .padding(16)
    }

    private var list: some View {
        Group {
            if model.outdated.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "checkmark.seal.fill")
                        .font(.system(size: 40))
                        .foregroundStyle(.green)
                    Text(l(.upgradesNone))
                        .font(.headline)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List(model.outdated) { item in
                    HStack(spacing: 12) {
                        Image(systemName: "arrow.up.circle.fill")
                            .foregroundStyle(.orange)

                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.name).font(.body.weight(.semibold))
                            HStack(spacing: 6) {
                                Text(item.installed)
                                Image(systemName: "arrow.right")
                                    .font(.caption2)
                                Text(item.latest)
                                    .foregroundStyle(.green)
                            }
                            .font(.caption.monospaced())
                            .foregroundStyle(Color.waveSecondary)
                        }

                        Spacer()

                        Button(l(.upgradeAction)) {
                            target = item.name
                            upgradingAll = false
                            showingSheet = true
                        }
                        .controlSize(.small)
                    }
                    .padding(.vertical, 2)
                }
                .listStyle(.inset)
            }
        }
    }
}
