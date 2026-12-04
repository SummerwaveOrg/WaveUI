import Foundation
import Testing
import WaveKit
@testable import WaveUI

@MainActor
struct SelfUpdateTests {
    private func makeExecutable(_ body: String) throws -> URL {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let script = directory.appendingPathComponent("wave")
        try body.write(to: script, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: script.path)
        return script
    }

    @Test
    func keepsTheOutputAndStaysSuccessful() async throws {
        let script = try makeExecutable(#"""
        #!/bin/sh
        case "$1" in
          selfupdate) printf '%s\n' 'downloaded summerwave 0.2.1' ;;
        esac
        exit 0
        """#)
        let model = AppModel(cli: WaveCLI(executable: script))

        await model.selfUpdate()

        #expect(model.selfUpdateOutput == "downloaded summerwave 0.2.1")
        #expect(!model.selfUpdateFailed)
        #expect(!model.isSelfUpdating)
    }

    @Test
    func flagsAFailedUpdateAndShowsWhy() async throws {
        let script = try makeExecutable(#"""
        #!/bin/sh
        case "$1" in
          selfupdate) printf '%s\n' 'E_NETWORK: repository unreachable' >&2; exit 4 ;;
        esac
        exit 0
        """#)
        let model = AppModel(cli: WaveCLI(executable: script))

        await model.selfUpdate()

        #expect(model.selfUpdateFailed)
        #expect(model.selfUpdateOutput.contains("E_NETWORK"))
    }
}
