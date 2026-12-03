import SwiftUI

/// A sheet footer button: the label and a hairline outline share one colour, and
/// the shortcut hint is a faded version of that colour.
///
/// Same shape as the dialog buttons in Voanisa and Elysia, so the three apps'
/// confirm/cancel rows read as one family.
struct DialogButton: View {
    enum Tone {
        case confirm
        case cancel
    }

    let title: String
    var hint: String?
    var tone: Tone = .confirm
    var isEnabled = true
    let action: () -> Void

    private var color: Color {
        guard isEnabled else { return .waveSecondary }
        return tone == .confirm ? .blue : .red
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Text(title)
                    .foregroundStyle(color)
                if let hint {
                    Text(hint)
                        .foregroundStyle(color.opacity(0.55))
                }
            }
            .font(.callout)
            .padding(.horizontal, 10)
            .padding(.vertical, 3)
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .stroke(color.opacity(isEnabled ? 1 : 0.4), lineWidth: 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: 6))
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
    }
}
