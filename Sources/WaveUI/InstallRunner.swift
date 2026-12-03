import Foundation
import Observation
import WaveKit

/// Drives one install / upgrade / reinstall run and republishes its events for
/// the sheet: a progress fraction, a step label and a rolling log.
@MainActor
@Observable
final class InstallRunner {
    struct LogLine: Identifiable, Hashable {
        let id = UUID()
        let text: String
        let isError: Bool
    }

    private(set) var isRunning = false
    private(set) var finished = false
    private(set) var percent: Int?
    private(set) var currentStep = ""
    private(set) var log: [LogLine] = []
    private(set) var installedPackage: String?
    private(set) var failure: String?
    private(set) var failureCode: String?

    private var task: Task<Void, Never>?
    private weak var model: AppModel?
    private var errorEventMessage: String?
    private var errorEventCode: String?

    var succeeded: Bool { finished && failure == nil }

    func start(_ arguments: OperationArguments, model: AppModel) {
        guard !isRunning, let store = model.store else {
            failure = model.setupError ?? "Summerwave is not available."
            finished = true
            return
        }
        self.model = model
        reset()
        isRunning = true

        let argv = arguments.argumentList()
        log.append(LogLine(text: "wave " + argv.joined(separator: " "), isError: false))

        task = Task { [weak self] in
            do {
                for try await event in await store.operation(argv) {
                    self?.handle(event)
                }
                self?.finish(error: nil)
            } catch is CancellationError {
                self?.finish(error: "Cancelled.")
            } catch {
                self?.finish(error: error.localizedDescription)
            }
        }
    }

    func cancel() {
        task?.cancel()
        task = nil
        if isRunning {
            finish(error: "Cancelled.")
        }
    }

    private func reset() {
        log = []
        percent = nil
        currentStep = ""
        finished = false
        failure = nil
        failureCode = nil
        installedPackage = nil
        errorEventMessage = nil
        errorEventCode = nil
    }

    private func handle(_ event: WaveEvent) {
        switch event {
        case let .plan(steps):
            log.append(LogLine(text: "plan: " + steps.joined(separator: " → "), isError: false))
        case let .step(name, status):
            if status == "start" {
                currentStep = name
            }
            log.append(LogLine(text: "\(name) [\(status)]", isError: false))
        case let .progress(_, done, total, value):
            percent = value
            if let done, let total, total > 0 {
                log.append(LogLine(
                    text: String(format: "download %d/%d bytes", done, total),
                    isError: false,
                ))
            }
        case let .package(name, status):
            log.append(LogLine(text: "\(name): \(status)", isError: false))
            if status == "ok" {
                installedPackage = name
            }
        case let .status(package, version, state, fromVersion):
            let transition = fromVersion.map { " (\($0) → \(version))" } ?? " (\(version))"
            log.append(LogLine(text: "\(package): \(state)\(transition)", isError: false))
        case let .summary(upgraded, unchanged, failed):
            log.append(LogLine(
                text: "summary: \(upgraded.count) upgraded, \(unchanged.count) unchanged, \(failed.count) failed",
                isError: !failed.isEmpty,
            ))
        case let .done(package, version, bin, linked):
            let link = linked == true ? ", linked \(bin ?? package)" : ""
            log.append(LogLine(text: "done: \(package)@\(version)\(link)", isError: false))
            installedPackage = package
        case let .error(message, hint, code):
            errorEventMessage = message
            errorEventCode = code
            log.append(LogLine(text: "error: " + message, isError: true))
            for line in hint ?? [] {
                log.append(LogLine(text: "  " + line, isError: true))
            }
        case let .unknown(type):
            log.append(LogLine(text: "ignored unknown event: \(type)", isError: false))
        }
    }

    private func finish(error: String?) {
        isRunning = false
        finished = true
        task = nil
        // A stream that ended cleanly but reported an error event is still a
        // failure from the user's point of view; use the event's message rather
        // than the last log line (hints are logged after it).
        failure = error ?? errorEventMessage
        failureCode = error == nil ? errorEventCode : nil
        currentStep = ""
        Task { await model?.refresh() }
    }
}
