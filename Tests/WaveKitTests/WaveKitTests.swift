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

    @Test(.timeLimit(.minutes(1)))
    func readsOutputLargerThanThePipeBuffer() async throws {
        // A `--json` payload past the pipe buffer used to deadlock: stdout was
        // only read after the child exited, so the child blocked writing.
        let script = try makeExecutable("""
        #!/bin/sh
        i=0
        while [ $i -lt 4000 ]; do
          printf '%s' '01234567890123456789012345678901234567890123456789'
          i=$((i + 1))
        done
        printf 'END'
        """)
        let result = try await WaveCLI(executable: script).run([])
        #expect(result.stdout.count == 4000 * 50 + 3)
        #expect(result.stdout.hasSuffix("END"))
    }

    @Test
    func selfUpdateRunsTheCommandAndKeepsItsOutput() async throws {
        // `selfupdate` prints progress rather than JSON, so the whole point is
        // that the output survives untouched for the log in the UI.
        let script = try makeExecutable("""
        #!/bin/sh
        printf '%s\\n' "argv: $*"
        printf '%s\\n' 'downloaded summerwave 0.2.1'
        """)
        let result = try await WaveCLI(executable: script).selfUpdate()
        #expect(result.succeeded)
        #expect(result.stdout.contains("argv: selfupdate"))
        #expect(result.stdout.contains("downloaded summerwave 0.2.1"))
    }

    @Test
    func selfUpdateFailureKeepsTheCLIErrorText() async throws {
        // A failed update is a result, not a thrown error: the UI shows the CLI's
        // own message in its log instead of a bare exit status.
        let script = try makeExecutable("""
        #!/bin/sh
        echo 'E_NETWORK: the self-update repository is unreachable' >&2
        exit 4
        """)
        let result = try await WaveCLI(executable: script).selfUpdate()
        #expect(!result.succeeded)
        #expect(result.exitCode == 4)
        #expect(result.message.contains("E_NETWORK"))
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
        #expect(error == .error(message: "payload not found", hint: ["retry later"], code: nil))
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

// MARK: - Arguments builder

struct OperationArgumentsTests {
    @Test
    func buildsTheCommonFlagsInOrder() {
        let arguments = OperationArguments(
            operation: .install,
            packages: ["jq", "yq"],
            resume: true,
            maxTime: "1min",
            contentTime: "2min",
            connectTimeout: "10s",
            extraArguments: "--proxy http://127.0.0.1:8080",
        )
        #expect(arguments.argumentList() == [
            "install", "jq", "yq",
            "--continue",
            "--max-time", "1min",
            "--content-time", "2min",
            "--connect-timeout", "10s",
            "--yes",
            "--proxy", "http://127.0.0.1:8080",
        ])
        #expect(arguments.preview.hasPrefix("wave install jq yq --continue"))
    }

    @Test
    func emptyValuesAreOmitted() {
        let arguments = OperationArguments(packages: ["jq"], maxTime: "   ", contentTime: "")
        #expect(arguments.argumentList() == ["install", "jq", "--yes"])
    }

    @Test
    func removeOldVersionsOnlyForUpgrade() {
        var arguments = OperationArguments(operation: .install, packages: ["jq"], removeOldVersions: true)
        #expect(!arguments.argumentList().contains("--remove-old-versions"))
        #expect(!arguments.removeOldVersionsAvailable)

        arguments.operation = .upgrade
        #expect(arguments.removeOldVersionsAvailable)
        #expect(arguments.argumentList().contains("--remove-old-versions"))
    }

    @Test
    func extraArgumentsSurviveQuoting() {
        let arguments = OperationArguments(
            packages: ["jq"],
            extraArguments: #"--proxy "http://127.0.0.1:8080" --limit-rate '1M'"#,
        )
        #expect(arguments.argumentList() == [
            "install", "jq", "--yes", "--proxy", "http://127.0.0.1:8080", "--limit-rate", "1M",
        ])
    }

    @Test
    func extraArgumentsComeLastSoTheTerminatorStillWorks() {
        let arguments = OperationArguments(
            operation: .upgrade,
            extraArguments: "-- --not-a-flag",
            upgradeAll: true,
        )
        // A trailing `--` means "no more options": nothing of ours may follow it.
        #expect(arguments.argumentList() == ["upgrade", "--all", "--yes", "--", "--not-a-flag"])
    }
}

struct ShellWordsTests {
    @Test
    func splitsOnWhitespace() {
        #expect(ShellWords.split("  --a   b\tc \n") == ["--a", "b", "c"])
    }

    @Test
    func keepsQuotedSpacesInOneWord() {
        #expect(ShellWords.split(#"--path "/tmp/a b/c""#) == ["--path", "/tmp/a b/c"])
        #expect(ShellWords.split("--path '/tmp/a b/c'") == ["--path", "/tmp/a b/c"])
    }

    @Test
    func emptyInputIsNoArguments() {
        #expect(ShellWords.split("   ") == [])
    }

    @Test
    func escapesInsideDoubleQuotes() {
        #expect(ShellWords.split(#""a\"b""#) == [#"a"b"#])
    }
}

// MARK: - Safety warnings

struct SafetyWarningTests {
    @Test
    func flagsTheInsecureTransport() {
        let warnings = SafetyWarning.detect(in: ShellWords.split("--skip-ssl"))
        #expect(warnings == [SafetyWarning(flag: "--skip-ssl", reason: .insecureTransport)])
    }

    @Test
    func normalisesForceSpellings() {
        let shorthand = SafetyWarning.detect(in: ShellWords.split("-F"))
        let longhand = SafetyWarning.detect(in: ShellWords.split("--force"))
        #expect(shorthand == longhand)
        #expect(shorthand.first?.flag == "--force")
        #expect(shorthand.first?.reason == .unsupportedOS)
    }

    @Test
    func deduplicatesByReason() {
        let warnings = SafetyWarning.detect(in: ShellWords.split("-F --force --skip-ssl --limit-rate 1M"))
        #expect(warnings.count == 2)
        // Order follows the input, so the dialog lists flags as the user typed them.
        #expect(warnings.map(\.flag) == ["--force", "--skip-ssl"])
    }

    @Test
    func safeArgumentsProduceNoWarnings() {
        #expect(SafetyWarning.detect(in: ShellWords.split("--proxy http://127.0.0.1:8080 --max-time 1min")).isEmpty)
        #expect(SafetyWarning.detect(in: []).isEmpty)
    }

    @Test
    func detectsFlagsWrittenWithAnEqualsSign() {
        // `--skip-ssl=true` is not a real spelling, but the splitter should still
        // normalise `name=value` rather than miss the flag entirely.
        let warnings = SafetyWarning.detect(in: ["--force=1"])
        #expect(warnings.map(\.reason) == [.unsupportedOS])
    }
}

// MARK: - Install status

struct InstallStatusTests {
    private let json = """
    {
      "base_dir": "/opt/macwave",
      "packages": [
        {"name":"python3","version":"3.14.10","versions":["3.14.8","3.14.10"],
         "kind":"pkg","requested":true,"installed_at":"2026-12-01T10:00:00Z",
         "arch":"arm64","tree":true,"linked":true,"linked_version":"3.14.8",
         "commands":["python3"],"deps":["openssl@3.6.5"],
         "path":"/opt/macwave/Shore/python3/3.14.10","size_bytes":1048576,
         "file":"python3@3.14.10.macos-arm64.tar.bz2","sha256":"abc",
         "source":"https://mirror.example/python3","installed_by":"0.1.4"},
        {"name":"openssl","version":"3.6.5","versions":["3.6.5"],
         "kind":"dep","requested":false,"installed_at":null,"arch":"arm64",
         "tree":false,"linked":false,"linked_version":null,"commands":[],
         "deps":[],"path":"/opt/macwave/Shore/openssl/3.6.5","size_bytes":2048,
         "file":"","sha256":"","source":"","installed_by":null}
      ]
    }
    """

    @Test
    func decodesFields() throws {
        let status = try JSONDecoder().decode(InstallStatus.self, from: Data(json.utf8))
        #expect(status.baseDir == "/opt/macwave")
        #expect(status.packages.count == 2)

        let python = try #require(status.package(named: "python3"))
        #expect(python.kind == .package)
        #expect(python.versions == ["3.14.8", "3.14.10"])
        #expect(python.linkedVersion == "3.14.8")
        #expect(python.linkIsStale)
        #expect(python.deps == ["openssl@3.6.5"])
        #expect(python.sizeBytes == 1_048_576)
        #expect(python.installedDate != nil)

        let openssl = try #require(status.package(named: "openssl"))
        #expect(openssl.kind == .dependency)
        #expect(openssl.installedDate == nil)
        #expect(!openssl.linkIsStale)
    }

    @Test
    func derivesDependentsFromDeps() throws {
        let status = try JSONDecoder().decode(InstallStatus.self, from: Data(json.utf8))
        #expect(status.dependents(of: "openssl") == ["python3"])
        #expect(status.dependents(of: "python3").isEmpty)
    }
}

// MARK: - Doctor output

struct DoctorFindingTests {
    @Test
    func parsesRawLines() {
        let output = """
        error\tlinks\tbin/jq points at a missing version
        warning\torphans\tShore/libfoo/1.0 has no commands
        not a finding line
        """
        let findings = DoctorFinding.parse(output)
        #expect(findings.count == 2)
        #expect(findings[0].severity == "error")
        #expect(findings[0].isError)
        #expect(findings[1].check == "orphans")
        #expect(!findings[1].isError)
    }

    @Test
    func cleanOutputIsEmpty() {
        #expect(DoctorFinding.parse("").isEmpty)
    }
}

// MARK: - 0.2.0 contract

struct CLIContractTests {
    @Test
    func decodesVersionInfoAndCapabilities() throws {
        let json = """
        {"version":"0.2.0@2026-12-03T1355Z","protocol":1,
         "capabilities":["catalog","json-progress","status"],
         "platform":"macos-arm64","base_dir":"/opt/macwave"}
        """
        let info = try JSONDecoder().decode(CLIInfo.self, from: Data(json.utf8))
        #expect(info.protocolNumber == 1)
        #expect(info.platform == "macos-arm64")
        #expect(info.baseDir == "/opt/macwave")
        #expect(info.supports("json-progress"))
        #expect(!info.isTooNew)
        #expect(info.missingRequiredCapabilities.isEmpty)
    }

    @Test
    func flagsAnOlderCLI() throws {
        let json = """
        {"version":"0.1.1","protocol":1,"capabilities":["status"],"platform":null,"base_dir":null}
        """
        let info = try JSONDecoder().decode(CLIInfo.self, from: Data(json.utf8))
        #expect(info.missingRequiredCapabilities == ["json-progress"])
    }

    @Test
    func flagsANewerProtocol() throws {
        let json = """
        {"version":"9.0","protocol":7,"capabilities":[],"platform":null,"base_dir":null}
        """
        let info = try JSONDecoder().decode(CLIInfo.self, from: Data(json.utf8))
        #expect(info.isTooNew)
    }

    @Test
    func decodesCatalog() throws {
        let json = """
        {"schema":1,"generated_at":"2026-12-03T13:00:00Z",
         "packages":[{"name":"jq","description":"JSON processor","kind":"pkg",
                      "latest":"1.8.2","versions":["1.8.2","1.7.1"]},
                     {"name":"liblzma","description":null,"kind":"deps",
                      "latest":"5.8.3","versions":["5.8.3"]}]}
        """
        let document = try JSONDecoder().decode(CatalogDocument.self, from: Data(json.utf8))
        #expect(document.packages.count == 2)
        #expect(document.packages[0].kind == .package)
        #expect(document.packages[1].kind == .dependency)
        #expect(document.packages[0].versions == ["1.8.2", "1.7.1"])
    }

    @Test
    func decodesOutdated() throws {
        let json = """
        [{"name":"uv","installed":"0.13.10","latest":"0.13.12",
          "status":"update-available","linked":"0.13.10"}]
        """
        let items = try JSONDecoder().decode([OutdatedItem].self, from: Data(json.utf8))
        #expect(items.first?.name == "uv")
        #expect(items.first?.status == "update-available")
    }

    @Test
    func decodesMirrorAndIndex() throws {
        let mirror = """
        {"mirrors":[{"name":"api","env":"SUMMERWAVE_API_DOMAIN","source":"file",
                     "requires_auth":true,"user":"u","value":"https://u:******@m/HEAD"}]}
        """
        let config = try JSONDecoder().decode(MirrorConfig.self, from: Data(mirror.utf8))
        #expect(config.mirrors.first?.source == "file")
        #expect(config.mirrors.first?.requiresAuth == true)

        let index = """
        {"path":"/opt/macwave/var/cache/index/catalog.json","exists":true,
         "age_seconds":284,"fresh":true,"max_age_seconds":21600,"schema":1,
         "generated_at":"2026-12-03T14:00:54Z","index_commit":"","packages":178}
        """
        let status = try JSONDecoder().decode(IndexStatus.self, from: Data(index.utf8))
        #expect(status.packages == 178)
        #expect(status.fresh == true)
    }

    @Test
    func decodesErrorCodeInProgressEvents() throws {
        let line = #"{"event":"error","message":"nope","code":"E_NOT_FOUND","hint":["check the name"]}"#
        let event = try JSONDecoder().decode(WaveEvent.self, from: Data(line.utf8))
        #expect(event == .error(message: "nope", hint: ["check the name"], code: "E_NOT_FOUND"))
    }
}

struct OperationArgumentsYesAndAllTests {
    @Test
    func passesYesByDefault() {
        let arguments = OperationArguments(packages: ["jq"])
        #expect(arguments.argumentList().last == "--yes")
    }

    @Test
    func yesCanBeOmitted() {
        let arguments = OperationArguments(packages: ["jq"], assumeYes: false)
        #expect(!arguments.argumentList().contains("--yes"))
    }

    @Test
    func upgradeAllReplacesPackageNames() {
        let arguments = OperationArguments(operation: .upgrade, packages: ["jq"], upgradeAll: true)
        #expect(arguments.argumentList() == ["upgrade", "--all", "--yes"])
        #expect(!arguments.isEmptyPackageList)
    }
}

// MARK: - Package names

struct PackageNameRulesTests {
    @Test
    func acceptsOrdinaryNames() {
        for name in ["jq", "python3", "ca-certificates", "lib_x.y", "ffmpeg@6.1", "jq+dev"] {
            #expect(PackageNameRules.isValid(name), "\(name) should be accepted")
        }
    }

    @Test
    func acceptsSeveralNamesSeparatedByCommasOrSpaces() {
        // `wave install foo, bar` and `wave install foo bar` are both legal: the
        // CLI splits the command line on whitespace and commas.
        for list in ["jq, yq", "jq,yq", "jq yq", "  jq ,  yq  ", "jq,,yq"] {
            #expect(PackageNameRules.isValid(list), "\(list) should be accepted")
        }
        #expect(PackageNameRules.entries(in: "jq, yq") == ["jq", "yq"])
    }

    @Test
    func refusesShellCharacters() {
        for name in ["jq;rm -rf /", "jq|tee", "a&b", "$HOME", "`id`", "foo/bar", "软件包"] {
            #expect(!PackageNameRules.isValid(name), "\(name) should be refused")
        }
    }

    @Test
    func eachNameMustStartWithALetterOrDigit() {
        #expect(!PackageNameRules.isValid("-jq"))
        #expect(!PackageNameRules.isValid(".hidden"))
        #expect(!PackageNameRules.isValid("jq, -yq"))
        #expect(PackageNameRules.startsBadly("-jq"))
        #expect(!PackageNameRules.startsBadly("jq-"))
    }

    @Test
    func reportsTheOffendingCharactersInPlace() {
        let problems = PackageNameRules.problems(in: "jq;y")
        #expect(problems.map(\.character) == [";"])
        #expect(problems.map(\.position) == [2])
    }
}
