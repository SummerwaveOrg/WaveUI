import Foundation

/// What the sheet's "copy error" button puts on the pasteboard: the two
/// versions, the CLI's error code and the whole event log, in the order a
/// person reading a bug report wants them.
struct OperationReport {
    var appVersion: String
    var cliVersion: String?
    var cliProtocol: Int?
    var errorCode: String?
    var log: [String]
    var failure: String?

    var text: String {
        var lines = [
            "WaveUI \(appVersion)",
            "Summerwave \(cliVersion ?? "?") (protocol \(cliProtocol.map(String.init) ?? "?"))",
        ]
        if let errorCode {
            lines.append("error code: \(errorCode)")
        }
        lines.append("")
        lines.append(contentsOf: log)
        // The failure can come from the stream itself rather than an event, in
        // which case it is not in the log yet.
        if let failure, !log.contains(where: { $0.contains(failure) }) {
            lines.append("failure: \(failure)")
        }
        return lines.joined(separator: "\n")
    }
}
