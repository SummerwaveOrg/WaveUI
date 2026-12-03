import Testing
@testable import WaveUI

struct OperationReportTests {
    @Test
    func listsVersionsCodeAndTheWholeLog() {
        let report = OperationReport(
            appVersion: "0.1.0",
            cliVersion: "0.2.0",
            cliProtocol: 1,
            errorCode: "E_NOT_FOUND",
            log: ["wave install zzznope --yes", "plan: parse command line", "error: no such package"],
            failure: "no such package",
        )

        let lines = report.text.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
        #expect(lines[0] == "WaveUI 0.1.0")
        #expect(lines[1] == "Summerwave 0.2.0 (protocol 1)")
        #expect(lines[2] == "error code: E_NOT_FOUND")
        #expect(lines[3] == "")
        #expect(Array(lines[4...6]) == [
            "wave install zzznope --yes", "plan: parse command line", "error: no such package",
        ])
        // Already in the log, so not repeated at the end.
        #expect(lines.count == 7)
    }

    @Test
    func appendsAFailureTheStreamReported() {
        let report = OperationReport(
            appVersion: "0.1.0",
            cliVersion: nil,
            cliProtocol: nil,
            errorCode: nil,
            log: ["wave install jq --yes"],
            failure: "Cancelled.",
        )
        #expect(report.text.hasSuffix("failure: Cancelled."))
        #expect(report.text.contains("Summerwave ? (protocol ?)"))
    }
}
