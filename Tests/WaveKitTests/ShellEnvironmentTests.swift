import Foundation
import Testing
@testable import WaveKit

struct ShellEnvironmentTests {
    private func makeShell(_ body: String, named name: String = "shell") throws -> URL {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let script = directory.appendingPathComponent(name)
        try body.write(to: script, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: script.path)
        return script
    }

    @Test
    func keepsOnlyTheKeysTheCLIReads() throws {
        let shell = try makeShell("""
        #!/bin/sh
        printf '%s\\n' 'SUMMERWAVE_API_DOMAIN=https://mirror.example/index'
        printf '%s\\n' 'MACWAVE_TEST=/tmp/root'
        printf '%s\\n' 'PATH=/usr/bin:/bin'
        """)
        let values = ShellEnvironment.mirrorVariables(shells: [shell.path])
        #expect(values["SUMMERWAVE_API_DOMAIN"] == "https://mirror.example/index")
        #expect(values["MACWAVE_TEST"] == "/tmp/root")
        #expect(values["PATH"] == nil)
    }

    @Test
    func theFirstShellThatDefinesAKeyWins() throws {
        // zsh is asked first, so its value is the one the CLI gets; a key only
        // the later shell defines is still picked up.
        let zsh = try makeShell("""
        #!/bin/sh
        printf '%s\\n' 'SUMMERWAVE_API_DOMAIN=https://from-zsh'
        """, named: "zsh")
        let bash = try makeShell("""
        #!/bin/sh
        printf '%s\\n' 'SUMMERWAVE_API_DOMAIN=https://from-bash'
        printf '%s\\n' 'SUMMERWAVE_BOTTLE_DOMAIN=https://bottles'
        """, named: "bash")

        let values = ShellEnvironment.mirrorVariables(shells: [zsh.path, bash.path])
        #expect(values["SUMMERWAVE_API_DOMAIN"] == "https://from-zsh")
        #expect(values["SUMMERWAVE_BOTTLE_DOMAIN"] == "https://bottles")
    }

    @Test
    func shellsThatAreNotInstalledAreSkipped() throws {
        let shell = try makeShell("""
        #!/bin/sh
        printf '%s\\n' 'SUMMERWAVE_RELEASE_DOMAIN=https://releases'
        """)
        let values = ShellEnvironment.mirrorVariables(
            shells: ["/nonexistent/fish", shell.path])
        #expect(values == ["SUMMERWAVE_RELEASE_DOMAIN": "https://releases"])
    }

    @Test
    func valuesMayContainEqualsSigns() {
        let parsed = ShellEnvironment.parse("""
        SUMMERWAVE_MIRROR_USER=user:token==
        not a pair
        =missing-key
        """)
        #expect(parsed["SUMMERWAVE_MIRROR_USER"] == "user:token==")
        #expect(parsed.count == 1)
    }
}
