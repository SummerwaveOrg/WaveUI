import Foundation
import Testing
import WaveKit
@testable import WaveUI

@MainActor
struct InstallRunnerTests {
    private func makeExecutable(_ body: String) throws -> URL {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let script = directory.appendingPathComponent("wave")
        try body.write(to: script, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: script.path)
        return script
    }

    private func waitUntilFinished(_ runner: InstallRunner) async throws {
        for _ in 0..<200 {
            if runner.finished { return }
            try await Task.sleep(for: .milliseconds(25))
        }
        Issue.record("runner did not finish in time")
    }

    @Test
    func recordsProgressAndCompletion() async throws {
        let script = try makeExecutable(#"""
        #!/bin/sh
        printf '%s\n' '{"event":"plan","steps":["download"]}'
        printf '%s\n' '{"event":"step","name":"download","status":"start"}'
        printf '%s\n' '{"event":"progress","step":"download","done":100,"total":100,"percent":100}'
        printf '%s\n' '{"event":"done","package":"jq","version":"1.8.2","bin":"jq","linked":true}'
        exit 0
        """#)
        let model = AppModel(cli: WaveCLI(executable: script))
        let runner = InstallRunner()

        runner.start(OperationArguments(operation: .install, packages: ["jq"]), model: model)
        try await waitUntilFinished(runner)

        #expect(runner.succeeded)
        #expect(runner.percent == 100)
        #expect(runner.installedPackage == "jq")
        #expect(runner.failure == nil)
        #expect(runner.log.contains { $0.text.contains("done: jq@1.8.2") })
    }

    @Test
    func errorEventBecomesFailure() async throws {
        let script = try makeExecutable(#"""
        #!/bin/sh
        printf '%s\n' '{"event":"error","message":"payload not found","hint":["retry later"]}'
        exit 1
        """#)
        let model = AppModel(cli: WaveCLI(executable: script))
        let runner = InstallRunner()

        runner.start(OperationArguments(operation: .install, packages: ["jq"]), model: model)
        try await waitUntilFinished(runner)

        #expect(!runner.succeeded)
        #expect(runner.failure?.contains("payload not found") == true)
        #expect(runner.log.contains { $0.isError && $0.text.contains("retry later") })
    }

    @Test
    func silentExitWithoutErrorEventBecomesFailure() async throws {
        let script = try makeExecutable(#"""
        #!/bin/sh
        echo 'boom' >&2
        exit 3
        """#)
        let model = AppModel(cli: WaveCLI(executable: script))
        let runner = InstallRunner()

        runner.start(OperationArguments(operation: .upgrade, packages: ["jq"]), model: model)
        try await waitUntilFinished(runner)

        #expect(!runner.succeeded)
        #expect(runner.failure?.contains("boom") == true)
    }

    @Test
    func passedArgumentsReachTheProcess() async throws {
        // The fake reports its own argv so the test also pins --json-progress.
        let script = try makeExecutable(#"""
        #!/bin/sh
        printf '{"event":"package","name":"%s","status":"ok"}\n' "$*"
        exit 0
        """#)
        let model = AppModel(cli: WaveCLI(executable: script))
        let runner = InstallRunner()
        let arguments = OperationArguments(
            operation: .upgrade,
            packages: ["jq"],
            removeOldVersions: true,
            maxTime: "1min",
        )

        runner.start(arguments, model: model)
        try await waitUntilFinished(runner)

        let line = runner.log.map(\.text).joined(separator: "\n")
        #expect(line.contains("upgrade jq --remove-old-versions --max-time 1min --yes --json-progress"))
    }
}

// MARK: - Localization

@MainActor
struct LocalizerTests {
    @Test
    func everyKeyExistsInEveryLanguage() {
        var problems: [String] = []
        for language in AppLanguage.allCases {
            let table = Localizer.table(language)
            for key in L.allCases where table[key] == nil || table[key]?.isEmpty == true {
                problems.append("\(language.rawValue) is missing \(key)")
            }
        }
        #expect(problems.isEmpty, "\(problems)")
    }

    @Test
    func formatArgumentsAreApplied() {
        let english = Localizer(language: .english)
        #expect(english(.installedCount, 3) == "3 installed")

        let chinese = Localizer(language: .chineseSimplified)
        #expect(chinese(.installedCount, 3) == "已安装 3 个")
        #expect(chinese(.isInstalled, "jq") == "jq 已安装")
        #expect(chinese(.versionsCount, "1.8.2") == "版本 1.8.2")
    }

    @Test
    func languageChangeIsPersistedAndRead() {
        let defaults = UserDefaults.standard
        let previous = defaults.string(forKey: "WaveUI.language")
        defer {
            if let previous { defaults.set(previous, forKey: "WaveUI.language") }
            else { defaults.removeObject(forKey: "WaveUI.language") }
        }

        let localizer = Localizer(language: .chineseSimplified)
        #expect(localizer(.cancel) == "取消")
        #expect(defaults.string(forKey: "WaveUI.language") == "zh-Hans")

        let reloaded = Localizer()
        #expect(reloaded.language == .chineseSimplified)
    }
}

// MARK: - Install reason wording

@MainActor
struct InstallReasonTextTests {
    private func package(
        requested: Bool,
        user: String?,
    ) -> InstalledDetail {
        let json = """
        {"name":"jq","version":"1.8.2","versions":["1.8.2"],"kind":"pkg",
         "requested":\(requested),"installed_at":null,"arch":"arm64","tree":false,
         "linked":true,"linked_version":"1.8.2","commands":[],"deps":[],
         "path":"/opt/macwave/Shore/jq/1.8.2","size_bytes":1,"file":"","sha256":"",
         "source":"","installed_by":null,
         "installed_by_user":\(user.map { "\"\($0)\"" } ?? "null")}
        """
        return try! JSONDecoder().decode(InstalledDetail.self, from: Data(json.utf8))
    }

    @Test
    func namesTheUserAndMarksYourself() {
        let chinese = Localizer(language: .chineseSimplified)
        #expect(InstallReasonText.describe(package(requested: true, user: "zhangsan"),
                                          currentUser: "zhangsan", chinese)
            == "用户zhangsan(你)安装")
        #expect(InstallReasonText.describe(package(requested: true, user: "lisi"),
                                          currentUser: "zhangsan", chinese)
            == "用户lisi安装")

        let english = Localizer(language: .english)
        #expect(InstallReasonText.describe(package(requested: true, user: "zhangsan"),
                                          currentUser: "zhangsan", english)
            == "Installed by user zhangsan (you)")
        #expect(InstallReasonText.describe(package(requested: true, user: "lisi"),
                                          currentUser: "zhangsan", english)
            == "Installed by user lisi")
    }

    @Test
    func unknownUserAndDependencies() {
        let chinese = Localizer(language: .chineseSimplified)
        #expect(InstallReasonText.describe(package(requested: true, user: nil),
                                          currentUser: "zhangsan", chinese)
            == "用户未知安装")
        #expect(InstallReasonText.describe(package(requested: false, user: "zhangsan"),
                                          currentUser: "zhangsan", chinese)
            == "作为依赖被带入")
    }
}


// MARK: - Removability

@MainActor
struct RemovabilityTests {
    private func detail(kind: String) -> InstalledDetail {
        let json = """
        {"name":"libcxx","version":"23.1.2","versions":["23.1.2"],"kind":"\(kind)",
         "requested":false,"installed_at":null,"arch":"arm64","tree":false,
         "linked":false,"linked_version":null,"commands":[],"deps":[],
         "path":"/opt/macwave/Shore/libcxx/23.1.2","size_bytes":1,"file":"",
         "sha256":"","source":"","installed_by":null,"installed_by_user":null}
        """
        return try! JSONDecoder().decode(InstalledDetail.self, from: Data(json.utf8))
    }

    @Test
    func onlyPackagesAreRemovable() {
        #expect(detail(kind: "pkg").isRemovable)
        #expect(!detail(kind: "dep").isRemovable)
    }
}
