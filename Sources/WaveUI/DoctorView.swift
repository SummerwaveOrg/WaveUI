import SwiftUI
import WaveKit

/// `wave doctor --raw`, rendered as a list of findings.
struct DoctorView: View {
    @Environment(AppModel.self) private var model
    @Environment(Localizer.self) private var l
    @State private var checked = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(l(.sectionDoctor))
                        .font(.title3.weight(.semibold))
                    Spacer()
                    Button {
                        Task {
                            await model.refreshDoctor()
                            checked = true
                        }
                    } label: {
                        Label(l(.runCheck), systemImage: "stethoscope")
                    }
                }
                Text(l(.doctorHint))
                    .font(.caption)
                    .foregroundStyle(Color.waveSecondary)
            }
            .padding(16)

            Divider()

            if !checked && model.doctorFindings.isEmpty {
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if model.doctorFindings.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "checkmark.seal.fill")
                        .font(.system(size: 40))
                        .foregroundStyle(.green)
                    Text(l(.doctorClean))
                        .font(.headline)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List(model.doctorFindings) { finding in
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Image(systemName: finding.isError
                            ? "xmark.octagon.fill" : "exclamationmark.triangle.fill")
                            .foregroundStyle(finding.isError ? .red : .orange)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(finding.check).font(.callout.weight(.semibold))
                            Text(finding.detail)
                                .font(.callout)
                                .foregroundStyle(Color.waveSecondary)
                                .textSelection(.enabled)
                        }
                    }
                    .padding(.vertical, 3)
                }
                .listStyle(.inset)
            }
        }
        .navigationTitle(l(.sectionDoctor))
        .task {
            guard !checked else { return }
            await model.refreshDoctor()
            checked = true
        }
    }
}
