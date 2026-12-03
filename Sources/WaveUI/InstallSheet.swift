import AppKit
import SwiftUI
import WaveKit

/// The install sheet: package name, an operation picker, the common arguments
/// worth a control, a free-form box for everything else, and — once it starts —
/// live progress and the event log.
struct InstallSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(Localizer.self) private var l
    @Environment(\.dismiss) private var dismiss

    @State private var packageName: String
    @State private var operation: WaveCLI.Operation
    @State private var upgradingAll: Bool
    @State private var resume = false
    @State private var removeOldVersions = false
    @State private var maxTime = ""
    @State private var contentTime = ""
    @State private var connectTimeout = ""
    @State private var extraArguments = ""
    @State private var runner = InstallRunner()
    @State private var pendingWarnings: [SafetyWarning] = []
    @State private var copiedReport = false

    init(packageName: String = "", operation: WaveCLI.Operation = .install, upgradeAll: Bool = false) {
        _packageName = State(initialValue: packageName)
        _operation = State(initialValue: operation)
        _upgradingAll = State(initialValue: upgradeAll)
    }

    private var arguments: OperationArguments {
        OperationArguments(
            operation: operation,
            packages: [packageName.trimmingCharacters(in: .whitespaces)],
            resume: resume,
            removeOldVersions: removeOldVersions,
            maxTime: maxTime,
            contentTime: contentTime,
            connectTimeout: connectTimeout,
            extraArguments: extraArguments,
            upgradeAll: upgradingAll,
        )
    }

    private var canStart: Bool {
        guard !runner.isRunning, !arguments.isEmptyPackageList else { return false }
        return upgradingAll || PackageNameRules.isValid(packageName)
    }

    private var packageNameProblems: [PackageNameRules.Problem] {
        upgradingAll ? [] : PackageNameRules.problems(in: packageName)
    }

    /// Why the name is refused, or nil while it is acceptable.
    private var packageNameHint: String? {
        if !packageNameProblems.isEmpty {
            return l(.packageNameInvalidChars)
        }
        if !upgradingAll, PackageNameRules.entries(in: packageName).contains(where: PackageNameRules.startsBadly) {
            return l(.packageNameDash)
        }
        return nil
    }

    /// The typed name with every character the rules refuse marked in red, so it
    /// is clear *which* character is the problem.
    private var highlightedPackageName: AttributedString {
        var text = AttributedString()
        let offending = Set(packageNameProblems.map(\.position))
        let badStart = !upgradingAll
            && PackageNameRules.entries(in: packageName).contains(where: PackageNameRules.startsBadly)
        var atEntryStart = true

        for (position, character) in packageName.enumerated() {
            var piece = AttributedString(String(character))
            if offending.contains(position) || (badStart && atEntryStart && !character.isWhitespace) {
                piece.foregroundColor = .red
                piece.backgroundColor = Color.red.opacity(0.18)
            }
            text += piece
            atEntryStart = character == "," || character.isWhitespace
        }
        return text
    }

    /// The command as it will run: `wave` in grey, the subcommand in blue, the
    /// package name in green, the flags in a dark amber — and red when the name
    /// is one the rules refuse.
    private var previewText: AttributedString {
        let name = upgradingAll ? "" : packageName.trimmingCharacters(in: .whitespaces)
        let refused = !name.isEmpty && !PackageNameRules.isValid(name)
        // One token per name: `foo, bar` is two, and each of them is green.
        let names = Set(PackageNameRules.entries(in: name))

        var text = AttributedString()
        for (index, token) in arguments.preview.split(separator: " ").enumerated() {
            if index > 0 {
                text += AttributedString(" ")
            }
            var piece = AttributedString(String(token))
            if index == 0 {
                // The program name reads as a label, not as part of the command.
                piece.foregroundColor = Color.waveSecondary
            } else if index == 1 {
                piece.foregroundColor = .blue
            } else if names.contains(token.trimmingCharacters(in: CharacterSet(charactersIn: ","))) {
                if refused {
                    piece.foregroundColor = .red
                    piece.backgroundColor = Color.red.opacity(0.15)
                } else {
                    piece.foregroundColor = Color.wavePackageName
                }
            } else {
                piece.foregroundColor = Color.waveArgument
            }
            text += piece
        }
        return text
    }

    /// Warnings for whatever is currently typed, so the red hint appears while
    /// the user types instead of only after pressing Install.
    private var warnings: [SafetyWarning] {
        SafetyWarning.detect(in: ShellWords.split(extraArguments))
    }

    var body: some View {
        ZStack {
            VStack(alignment: .leading, spacing: 16) {
                header

                if runner.isRunning || runner.finished {
                    progressSection
                } else {
                    form
                }

                Divider()
                footer
            }
            .padding(20)
            .frame(width: 560)

            if !pendingWarnings.isEmpty {
                DangerousArgumentsDialog(
                    warnings: pendingWarnings,
                    onCancel: { pendingWarnings = [] },
                    onConfirm: {
                        pendingWarnings = []
                        runner.start(arguments, model: model)
                    },
                )
                .padding(-20)
            }
        }
        .frame(width: 560)
        .interactiveDismissDisabled(runner.isRunning || !pendingWarnings.isEmpty)
        .commandKeyShortcuts(onConfirm: confirm, onCancel: cancel)
    }

    /// `⌘↩`: start, unless something already runs or the dangerous-argument
    /// dialog is asking.
    private func confirm() {
        guard !runner.isRunning, pendingWarnings.isEmpty, canStart else { return }
        start()
    }

    /// `⌘.`: stop a run, or close the sheet. The dialog owns the keys while it
    /// is up.
    private func cancel() {
        guard pendingWarnings.isEmpty else { return }
        if runner.isRunning {
            runner.cancel()
        } else {
            dismiss()
        }
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: 12) {
            AppIconView(size: 40)
            VStack(alignment: .leading, spacing: 2) {
                Text(l(.installTitle))
                    .font(.headline)
                Text(l(.installSubtitle))
                    .font(.caption)
                    .foregroundStyle(Color.waveSecondary)
            }
            Spacer()
        }
    }

    // MARK: - Form

    private var form: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 12) {
                    // Batch upgrades take no name, so the field shows the flag
                    // that replaces one (`-a` is `--all`, per `wave upgrade -h`).
                    TextField(l(.packageNamePrompt), text: Binding(
                        get: { upgradingAll ? "-a" : packageName },
                        set: { packageName = $0 },
                    ))
                    .textFieldStyle(.roundedBorder)
                    .font(.body.monospaced())
                    .onSubmit { if canStart { start() } }
                    .disabled(upgradingAll)

                    Picker("", selection: $operation) {
                        Text(l(.operationInstall)).tag(WaveCLI.Operation.install)
                        Text(l(.operationUpgrade)).tag(WaveCLI.Operation.upgrade)
                        Text(l(.operationReinstall)).tag(WaveCLI.Operation.reinstall)
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .frame(width: 240)
                }

                if let hint = packageNameHint {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.caption2)
                            .foregroundStyle(.red)
                        Text(highlightedPackageName)
                            .font(.callout.monospaced())
                        Text(hint)
                            .font(.caption)
                            .foregroundStyle(Color.waveSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }

            GroupBox {
                VStack(alignment: .leading, spacing: 10) {
                    Toggle(isOn: $resume) {
                        FlagRow(flag: "-C, --continue", detail: l(.resumeDetail))
                    }

                    Toggle(isOn: $removeOldVersions) {
                        FlagRow(flag: "-X, --remove-old-versions",
                                detail: l(.removeOldDetail))
                    }
                    .disabled(!arguments.removeOldVersionsAvailable)
                    .help(arguments.removeOldVersionsAvailable
                        ? l(.removeOldHelpOn)
                        : l(.removeOldHelpOff))

                    TimeoutRow(flag: "--max-time", hint: "40s, 1min, 2h", text: $maxTime)
                    TimeoutRow(flag: "--content-time", hint: "e.g. 2min", text: $contentTime)
                    TimeoutRow(flag: "--connect-timeout", hint: "e.g. 10s", text: $connectTimeout)
                }
                .padding(6)
            } label: {
                Text(l(.arguments))
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(l(.additionalArguments))
                    .font(.caption)
                    .foregroundStyle(Color.waveSecondary)
                TextField("--proxy http://127.0.0.1:8080 --limit-rate 1M", text: $extraArguments,
                          axis: .vertical)
                    .lineLimit(1...3)
                    .textFieldStyle(.roundedBorder)
                    .font(.body.monospaced())

                if !warnings.isEmpty {
                    Label(
                        l(.dangerInline, warnings.map(\.flag).joined(separator: ", ")),
                        systemImage: "exclamationmark.triangle.fill",
                    )
                    .font(.caption)
                    .foregroundStyle(.red)
                }
            }

            GroupBox {
                Text(previewText)
                    .font(.callout.monospaced())
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(6)
                    .foregroundStyle(canStart ? Color.primary : Color.waveSecondary)
            } label: {
                Text(l(.commandPreview))
            }
        }
    }

    // MARK: - Progress

    private var progressSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let failure = runner.failure {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Label(failure, systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(.red)
                            .font(.callout)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 8)
                        Button(action: copyReport) {
                            Label(copiedReport ? l(.copied) : l(.copyError),
                                  systemImage: copiedReport ? "checkmark" : "doc.on.doc")
                                .font(.caption)
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                    if let advice = ErrorAdvice.sentence(for: runner.failureCode, l) {
                        Text(advice)
                            .font(.caption)
                            .foregroundStyle(Color.waveSecondary)
                    }
                }
            } else if runner.finished {
                Label(l(.finished), systemImage: "checkmark.circle.fill")
                    .foregroundStyle(.green)
                    .font(.callout)
            }

            if let percent = runner.percent {
                ProgressView(value: Double(percent), total: 100) {
                    Text(runner.currentStep.isEmpty ? l(.working) : runner.currentStep)
                        .font(.caption)
                } currentValueLabel: {
                    Text("\(percent)%").font(.caption.monospacedDigit())
                }
            } else if runner.isRunning {
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    Text(runner.currentStep.isEmpty ? l(.starting) : runner.currentStep)
                        .font(.caption)
                        .foregroundStyle(Color.waveSecondary)
                }
            }

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 2) {
                    ForEach(runner.log) { line in
                        Text(line.text)
                            .font(.callout.monospaced())
                            .foregroundStyle(line.isError ? Color.red : Color.waveSecondary)
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding(6)
            }
            .frame(height: 320)
            .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 8))
        }
    }

    // MARK: - Footer

    private var footer: some View {
        HStack {
            if runner.finished, let installed = runner.installedPackage {
                Text(l(.isInstalled, installed))
                    .font(.caption)
                    .foregroundStyle(Color.waveSecondary)
            }
            Spacer()
            if runner.isRunning {
                DialogButton(title: l(.cancel), hint: l(.shortcutCancel), tone: .cancel) {
                    runner.cancel()
                }
            } else if runner.finished {
                if ErrorAdvice.isRetryable(runner.failureCode) {
                    DialogButton(title: l(.installAction), hint: l(.shortcutConfirm)) { start() }
                }
                Button(l(.installAnother)) {
                    runner = InstallRunner()
                    packageName = ""
                }
                DialogButton(title: l(.done), hint: l(.shortcutCancel), tone: .cancel) { dismiss() }
            } else {
                DialogButton(title: l(.cancel), hint: l(.shortcutCancel), tone: .cancel) { dismiss() }
                DialogButton(title: l(.installAction), hint: l(.shortcutConfirm), isEnabled: canStart) {
                    start()
                }
            }
        }
    }

    /// The failure plus the whole event log, so a report can be pasted into a
    /// bug report without transcribing the sheet.
    private func copyReport() {
        var lines = [
            "WaveUI \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?")",
            "Summerwave \(model.cliInfo?.version ?? "?") (\(model.cliInfo.map { "\($0.protocolNumber)" } ?? "?"))",
        ]
        if let code = runner.failureCode {
            lines.append("error code: \(code)")
        }
        lines.append("")
        lines.append(contentsOf: runner.log.map(\.text))
        if let failure = runner.failure, !runner.log.contains(where: { $0.text.contains(failure) }) {
            lines.append("failure: \(failure)")
        }

        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(lines.joined(separator: "\n"), forType: .string)
        copiedReport = true
        Task {
            try? await Task.sleep(for: .seconds(2))
            copiedReport = false
        }
    }

    private func start() {
        let found = warnings
        if found.isEmpty {
            runner.start(arguments, model: model)
        } else {
            pendingWarnings = found
        }
    }
}

private struct FlagRow: View {
    let flag: String
    let detail: String

    var body: some View {
        HStack(spacing: 8) {
            Text(flag)
                .font(.callout.monospaced())
            Text(detail)
                .font(.caption)
                .foregroundStyle(Color.waveSecondary)
        }
    }
}

private struct TimeoutRow: View {
    @Environment(Localizer.self) private var l
    let flag: String
    let hint: String
    @Binding var text: String

    var body: some View {
        HStack(spacing: 8) {
            Text(flag)
                .font(.callout.monospaced())
                .frame(width: 170, alignment: .leading)
            TextField(hint, text: $text)
                .textFieldStyle(.roundedBorder)
                .font(.callout.monospaced())
                .frame(width: 160)
            if text.isEmpty {
                Text(l(.notSet)).font(.caption).foregroundStyle(Color.waveTertiary)
            }
            Spacer(minLength: 0)
        }
    }
}
