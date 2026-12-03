import SwiftUI

/// `wave mirror` + `wave basedir`, read-only. Passwords are masked by the CLI,
/// so the text is safe to display and copy.
struct ConfigView: View {
    @Environment(AppModel.self) private var model
    @Environment(Localizer.self) private var l

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(l(.sectionConfig))
                        .font(.title3.weight(.semibold))
                    Spacer()
                    Button {
                        Task { await model.refreshConfiguration() }
                    } label: {
                        Label(l(.refreshAction), systemImage: "arrow.clockwise")
                    }
                }
                Text(l(.configHint))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(16)

            Divider()

            ScrollView {
                Text(model.configuration.isEmpty ? "…" : model.configuration)
                    .font(.callout.monospaced())
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16)
            }
        }
        .navigationTitle(l(.sectionConfig))
        .task {
            if model.configuration.isEmpty {
                await model.refreshConfiguration()
            }
        }
    }
}
