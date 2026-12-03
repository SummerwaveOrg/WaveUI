import Foundation
import Testing
@testable import WaveKit

struct WaveKitTests {
    @Test
    func decodesInstalledList() throws {
        let json = """
        {"packages":[
          {"name":"jq","installed":["1.7.1","1.8.2"]},
          {"name":"yq","installed":["4.45.1"]}
        ]}
        """
        let list = try JSONDecoder().decode(InstalledList.self, from: Data(json.utf8))
        #expect(list.packages.count == 2)
        #expect(list.packages[0].name == "jq")
        #expect(list.packages[0].installed == ["1.7.1", "1.8.2"])
        #expect(list.packages[0].newest == "1.8.2")
    }

    @Test
    func decodesPackageInfoWithNewFields() throws {
        let json = """
        {
          "name": "python3",
          "author": "Python Software Foundation",
          "description": "Python interpreter",
          "homepage": "https://www.python.org",
          "license": "PSF-2.0",
          "installed": ["3.14.10"],
          "available": ["3.14.10", "3.14.8"],
          "latest": "3.14.10",
          "min_os": "12.0",
          "bin_name": "python3",
          "url": "https://conda.anaconda.org/conda-forge/osx-arm64/python-3.14.10.conda",
          "file": "python3@3.14.10.macos-arm64.tar.bz2",
          "sha256": "7cadb9b5",
          "deps": ["openssl@3.6.5", "readline@8.3"]
        }
        """
        let info = try JSONDecoder().decode(PackageInfo.self, from: Data(json.utf8))
        #expect(info.name == "python3")
        #expect(info.binName == "python3")
        #expect(info.displayName == "python3")
        #expect(info.minOS == "12.0")
        #expect(info.deps == ["openssl@3.6.5", "readline@8.3"])
        #expect(info.installedVersion == "3.14.10")
        #expect(info.isInstalled)
    }

    @Test
    func decodesInfoWithoutOptionalFields() throws {
        // `wave info --json` prints null for fields the index does not carry.
        let json = """
        {
          "name": "bare",
          "author": null,
          "description": null,
          "homepage": null,
          "license": null,
          "installed": [],
          "available": ["1.0"],
          "latest": "1.0"
        }
        """
        let info = try JSONDecoder().decode(PackageInfo.self, from: Data(json.utf8))
        #expect(info.author == nil)
        #expect(info.deps == nil)
        #expect(info.displayName == "bare")
        #expect(!info.isInstalled)
    }

    @Test
    func decodesSearchResult() throws {
        let json = """
        {"query":"","all":true,"packages":["jq","yq","ffmpeg"]}
        """
        let result = try JSONDecoder().decode(SearchResult.self, from: Data(json.utf8))
        #expect(result.all)
        #expect(result.packages == ["jq", "yq", "ffmpeg"])
    }
}

// MARK: - Process bridge

private func makeExecutable(_ body: String) throws -> URL {
    let directory = FileManager.default.temporaryDirectory
        .appendingPathComponent(UUID().uuidString, isDirectory: true)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    let script = directory.appendingPathComponent("wave")
    try body.write(to: script, atomically: true, encoding: .utf8)
    try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: script.path)
    return script
}

struct WaveCLIProcessTests {
    @Test
    func runsExecutableAndDecodesList() async throws {
        let script = try makeExecutable("""
        #!/bin/sh
        if [ "$1" = "list" ]; then
          printf '{"packages":[{"name":"jq","installed":["1.8.2"]}]}'
          exit 0
        fi
        exit 1
        """)
        let packages = try await WaveCLI(executable: script).installed()
        #expect(packages.map(\.name) == ["jq"])
        #expect(packages.first?.newest == "1.8.2")
    }

    @Test
    func surfacesNonZeroExitAsError() async throws {
        let script = try makeExecutable("""
        #!/bin/sh
        echo 'Error: index unavailable' >&2
        exit 3
        """)
        let cli = WaveCLI(executable: script)
        await #expect(throws: WaveCLIError.self) {
            _ = try await cli.catalog()
        }
    }
}

// MARK: - Streaming (--json-progress)

struct WaveEventStreamTests {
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
    func streamsEventsInOrder() async throws {
        let script = try makeExecutable("""
        #!/bin/sh
        printf '%s\\n' '{"event":"plan","steps":["download","verify and install"]}'
        printf '%s\\n' '{"event":"step","name":"download","status":"start"}'
        printf '%s\\n' '{"event":"progress","step":"download","done":50,"total":100,"percent":50}'
        printf '%s\\n' '{"event":"done","package":"jq","version":"1.8.2","bin":"jq","linked":true}'
        exit 0
        """)
        var events: [WaveEvent] = []
        for try await event in WaveCLI(executable: script).operation(.install, packages: ["jq"]) {
            events.append(event)
        }

        #expect(events.count == 4)
        #expect(events.first == .plan(steps: ["download", "verify and install"]))
        #expect(events[1] == .step(name: "download", status: "start"))
        #expect(events[2] == .progress(step: "download", done: 50, total: 100, percent: 50))
        #expect(events.last == .done(package: "jq", version: "1.8.2", bin: "jq", linked: true))
    }

    @Test
    func forwardsTheJSONProgressFlag() async throws {
        // The fake echoes its argv as an event, so the assertion also pins the
        // flag being appended (the CLI would reject a mutating run without it).
        let script = try makeExecutable("""
        #!/bin/sh
        for arg in "$@"; do
          case "$arg" in
            --json-progress) printf '%s\\n' '{"event":"done","package":"flag","version":"seen"}' ;;
          esac
        done
        exit 0
        """)
        var sawDone = false
        for try await event in WaveCLI(executable: script).operation(.upgrade, packages: ["jq"]) {
            if case .done = event { sawDone = true }
        }
        #expect(sawDone)
    }

    @Test
    func emitsErrorEventBeforeNonZeroExit() async throws {
        let script = try makeExecutable("""
        #!/bin/sh
        printf '%s\\n' '{"event":"error","message":"payload not found","hint":["retry later"]}'
        exit 1
        """)
        var error: WaveEvent?
        for try await event in WaveCLI(executable: script).stream(["install", "jq", "--json-progress"]) {
            if case .error = event { error = event }
        }
        #expect(error == .error(message: "payload not found", hint: ["retry later"]))
    }

    @Test
    func throwsWhenNoErrorEventExplainsTheFailure() async throws {
        let script = try makeExecutable("""
        #!/bin/sh
        echo 'boom' >&2
        exit 3
        """)
        await #expect(throws: WaveCLIError.self) {
            for try await _ in WaveCLI(executable: script).stream(["install", "jq", "--json-progress"]) {}
        }
    }

    @Test
    func skipsLinesThatAreNotEvents() async throws {
        let script = try makeExecutable("""
        #!/bin/sh
        echo 'a stray warning on stdout'
        printf '%s\\n' '{"event":"done","package":"jq","version":"1.0"}'
        printf '%s' '{"event":"package","name":"jq","status":"ok"}'
        exit 0
        """)
        var events: [WaveEvent] = []
        for try await event in WaveCLI(executable: script).stream(["install", "jq", "--json-progress"]) {
            events.append(event)
        }
        #expect(events.count == 2)
        // The last event has no trailing newline and must still be read.
        #expect(events.last == .package(name: "jq", status: "ok"))
    }
}

// MARK: - Status / summary events

struct WaveEventVariantsTests {
    private func decode(_ line: String) throws -> WaveEvent {
        try JSONDecoder().decode(WaveEvent.self, from: Data(line.utf8))
    }

    @Test
    func decodesUpgradeStatus() throws {
        let event = try decode(
            #"{"event":"status","package":"jq","version":"1.8.2","state":"upgrading","from_version":"1.7.1"}"#,
        )
        #expect(event == .status(package: "jq", version: "1.8.2", state: "upgrading", fromVersion: "1.7.1"))
    }

    @Test
    func decodesUpToDateStatusWithoutFromVersion() throws {
        let event = try decode(
            #"{"event":"status","package":"jq","version":"1.8.2","state":"up-to-date"}"#,
        )
        #expect(event == .status(package: "jq", version: "1.8.2", state: "up-to-date", fromVersion: nil))
    }

    @Test
    func decodesSummary() throws {
        let event = try decode(
            #"{"event":"summary","upgraded":["jq"],"unchanged":["yq"],"failed":["ffmpeg"]}"#,
        )
        #expect(event == .summary(upgraded: ["jq"], unchanged: ["yq"], failed: ["ffmpeg"]))
    }

    @Test
    func unknownEventTypeIsNotAnError() throws {
        // A newer CLI must not break an older app: unknown types decode to `.unknown`.
        let event = try decode(#"{"event":"someday-new-event","payload":1}"#)
        #expect(event == .unknown(type: "someday-new-event"))
    }
}
