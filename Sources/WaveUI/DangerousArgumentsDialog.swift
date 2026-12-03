import SwiftUI
import WaveKit

/// The confirmation step shown when "additional arguments" contain a flag that
/// weakens a safety check.
///
/// Deliberately not a `.alert`: the requirement is a red dialog whose confirm
/// button is red-on-white-text on the right and whose cancel button is a light,
/// red-text button on the left, which the system alert cannot express.
struct DangerousArgumentsDialog: View {
    @Environment(Localizer.self) private var l

    let warnings: [SafetyWarning]
    let onCancel: () -> Void
    let onConfirm: () -> Void

    var body: some View {
        ZStack {
            Color.black.opacity(0.28)
                .ignoresSafeArea()
                .onTapGesture(perform: onCancel)

            VStack(spacing: 0) {
                header
                bodyContent
                footer
            }
            .frame(width: 430)
            .background(Color(nsColor: .windowBackgroundColor))
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(Color.red.opacity(0.75), lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.28), radius: 24, y: 10)
            .accessibilityElement(children: .contain)
            .accessibilityAddTraits(.isModal)
        }
        .transition(.opacity)
        .commandKeyShortcuts(onConfirm: onConfirm, onCancel: onCancel)
    }

    private var header: some View {
        HStack(spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.title3)
            Text(l(.dangerTitle))
                .font(.headline)
            Spacer(minLength: 0)
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
        .background(Color.red)
    }

    private var bodyContent: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(l(.dangerIntro))
                .font(.callout)
                .foregroundStyle(Color.waveSecondary)

            ForEach(warnings) { warning in
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(warning.flag)
                        .font(.callout.monospaced().weight(.semibold))
                        .foregroundStyle(.red)
                    Text(reasonText(warning))
                        .font(.callout)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
    }

    private var footer: some View {
        HStack(spacing: 12) {
            Button(action: onCancel) {
                Text(l(.dangerCancel))
                    .font(.callout.weight(.medium))
                    .foregroundStyle(.red)
                    .frame(minWidth: 84)
                    .padding(.vertical, 7)
                    .padding(.horizontal, 14)
                    .background(Color(nsColor: .controlBackgroundColor))
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .stroke(Color.red.opacity(0.55), lineWidth: 1)
                    )
            }
            .buttonStyle(.plain)

            Spacer(minLength: 0)

            Button(action: onConfirm) {
                Text(l(.dangerConfirm))
                    .font(.callout.weight(.semibold))
                    .foregroundStyle(.white)
                    .padding(.vertical, 7)
                    .padding(.horizontal, 16)
                    .background(Color.red)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 18)
        .padding(.bottom, 16)
    }

    private func reasonText(_ warning: SafetyWarning) -> String {
        switch warning.reason {
        case .insecureTransport: l(.dangerSkipSSL)
        case .unsupportedOS: l(.dangerForce)
        }
    }
}
