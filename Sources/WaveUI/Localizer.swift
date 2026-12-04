import Foundation
import Observation

/// The UI languages WaveUI ships. Adding one means adding a case plus its
/// entries in `Localizer.tables` — `LocalizerTests` fails if a key is missing,
/// so a half-finished translation cannot ship silently.
enum AppLanguage: String, CaseIterable, Identifiable, Sendable {
    case english = "en"
    case chineseSimplified = "zh-Hans"

    var id: String { rawValue }

    /// Shown in the language picker. Each name is in its own language, as
    /// language pickers conventionally are.
    var displayName: String {
        switch self {
        case .english: "English"
        case .chineseSimplified: "简体中文"
        }
    }

    /// Follow the system's preferred language on first launch.
    static func detect() -> AppLanguage {
        let preferred = Locale.preferredLanguages.first ?? "en"
        return preferred.hasPrefix("zh") ? .chineseSimplified : .english
    }
}

/// Every user-visible string. Keeping the keys as an enum (rather than raw
/// strings) means a typo is a compile error, and the test can assert both
/// tables cover all cases.
enum L: CaseIterable {
    // Sections and sidebar
    case sectionInstalled
    case sectionDiscover
    case sectionDoctor
    case sectionConfig
    case sectionUpgrades
    case language

    // Lists
    case filterInstalled
    case searchIndex
    case selectPackage
    case selectPackageDetail
    case nothingInstalled
    case nothingInstalledDetail
    case readingInstalled
    case readingIndex
    case inTheIndex
    case versionsCount
    case versionsList

    // Detail
    case details
    case latest
    case installedLabel
    case available
    case requiresMacOS
    case binary
    case homepage
    case license
    case dependencies
    case installedBadge

    // Toolbar and status
    case refresh
    case refreshHelp
    case installEllipsis
    case installHelp
    case installedCount
    case indexCount
    case updated
    case waveError
    case ok

    // Install sheet
    case installTitle
    case installSubtitle
    case packageNamePrompt
    case packageNameInvalidChars
    case packageNameDash
    case operationInstall
    case operationUpgrade
    case operationReinstall
    case arguments
    case resumeDetail
    case removeOldDetail
    case removeOldHelpOn
    case removeOldHelpOff
    case additionalArguments
    case commandPreview
    case notSet
    case cancel
    case shortcutCancel
    case shortcutConfirm
    case copyError
    case done
    case installAnother
    case installAction
    case finished
    case starting
    case working
    case cancelled
    case isInstalled
    case summerwaveUnavailable
    case dangerTitle
    case dangerIntro
    case dangerConfirm
    case dangerCancel
    case dangerSkipSSL
    case dangerForce
    case dangerInline
    case yourPackages
    case packagesCount
    case filterAll
    case filterPackages
    case filterDependencies
    case hideDependencies
    case kindPackage
    case kindDependency
    case installedOn
    case installReason
    case reasonRequestedByYou
    case reasonRequestedByOther
    case reasonRequestedUnknown
    case reasonDependency
    case size
    case pathLabel
    case archLabel
    case sourceLabel
    case commandsLabel
    case linkedLabel
    case notLinkedLabel
    case dependents
    case noneDependents
    case uninstall
    case dependencyNotRemovable
    case copyCommand
    case copied
    case doctorHint
    case doctorClean
    case runCheck
    case configHint
    case refreshAction
    case upgradesTitle
    case upgradesNone
    case upgradesCount
    case upgradeAction
    case upgradeAllAction
    case compatTooNew
    case compatMissing
    case mirrorTitle
    case mirrorSource
    case mirrorValue
    case indexTitle
    case indexPath
    case indexAge
    case indexPackages
    case indexState
    case indexFresh
    case indexStale
    case refreshIndex
    case selfUpdateTitle
    case selfUpdateHint
    case selfUpdateAction
    case cliVersion
    case errNetwork
    case errTLS
    case errHTTP
    case errNotFound
    case errData
    case errPermission
    case errDisk
    case errLocked
    case errDeclined
    case errUsage
    case errFailed
}

/// Resolves strings for the current language and persists the user's choice.
@MainActor
@Observable
final class Localizer {
    private static let defaultsKey = "WaveUI.language"

    var language: AppLanguage {
        didSet { UserDefaults.standard.set(language.rawValue, forKey: Self.defaultsKey) }
    }

    init(language: AppLanguage? = nil) {
        let resolved: AppLanguage
        if let language {
            resolved = language
        } else if let raw = UserDefaults.standard.string(forKey: Self.defaultsKey),
                  let stored = AppLanguage(rawValue: raw)
        {
            resolved = stored
        } else {
            resolved = AppLanguage.detect()
        }
        self.language = resolved
        // `didSet` does not run for assignments made inside `init`, so the
        // preference has to be written explicitly here too.
        UserDefaults.standard.set(resolved.rawValue, forKey: Self.defaultsKey)
    }

    /// `l(.cancel)` reads better at call sites than `l.text(.cancel)`.
    func callAsFunction(_ key: L) -> String {
        Self.tables[language]?[key] ?? Self.tables[.english]?[key] ?? "\(key)"
    }

    func callAsFunction(_ key: L, _ arguments: CVarArg...) -> String {
        String(format: self(key), arguments: arguments)
    }

    static func table(_ language: AppLanguage) -> [L: String] {
        tables[language] ?? [:]
    }

    private static let tables: [AppLanguage: [L: String]] = [
        .english: [
            .sectionInstalled: "Installed",
            .sectionDiscover: "Discover",
            .sectionDoctor: "Doctor",
            .sectionConfig: "Configuration",
            .sectionUpgrades: "Upgrades",
            .language: "Language",

            .filterInstalled: "Filter installed packages",
            .searchIndex: "Search the package index",
            .selectPackage: "Select a package",
            .selectPackageDetail: "Pick a package on the left to see its details.",
            .nothingInstalled: "Nothing installed",
            .nothingInstalledDetail: "Install a package with wave install <name>.",
            .readingInstalled: "Reading installed packages…",
            .readingIndex: "Reading the package index…",
            .inTheIndex: "In the index",
            .versionsCount: "Version %1$@",
            .versionsList: "%d versions: %@",

            .details: "Details",
            .latest: "Latest",
            .installedLabel: "Installed",
            .available: "Available",
            .requiresMacOS: "Requires macOS",
            .binary: "Binary",
            .homepage: "Homepage",
            .license: "License",
            .dependencies: "Dependencies",
            .installedBadge: "Installed",

            .refresh: "Refresh",
            .refreshHelp: "Reload the installed list and the package index",
            .installEllipsis: "Install…",
            .installHelp: "Install a package with wave",
            .installedCount: "%d installed",
            .indexCount: "%d in the index",
            .updated: "Updated %@",
            .waveError: "wave error",
            .ok: "OK",

            .installTitle: "Install a package",
            .installSubtitle: "Runs wave with --json-progress and shows every event.",
            .packageNamePrompt: "Package name (e.g. jq, ffmpeg@6.1)",
            .packageNameInvalidChars: "Letters, digits and . _ + - @ only; separate names with a comma or a space.",
            .packageNameDash: "A name must start with a letter or digit.",
            .operationInstall: "Install",
            .operationUpgrade: "Upgrade",
            .operationReinstall: "Reinstall",
            .arguments: "Arguments",
            .resumeDetail: "Resume an interrupted download",
            .removeOldDetail: "Remove older versions after upgrading",
            .removeOldHelpOn: "Only keep the version just installed",
            .removeOldHelpOff: "Only wave upgrade accepts this flag",
            .additionalArguments: "Additional arguments",
            .commandPreview: "Command preview",
            .notSet: "not set",
            .cancel: "Cancel",
            .shortcutCancel: "Esc / ⌘.",
            .shortcutConfirm: "⌘ ↩",
            .copyError: "Copy error",
            .done: "Done",
            .installAnother: "Install another",
            .installAction: "Install",
            .finished: "Finished",
            .starting: "Starting…",
            .working: "Working…",
            .cancelled: "Cancelled.",
            .isInstalled: "%@ is installed",
            .summerwaveUnavailable: "Summerwave is not available.",
            .dangerTitle: "Dangerous arguments",
            .dangerIntro: "These arguments weaken a safety check:",
            .dangerConfirm: "Install anyway",
            .dangerCancel: "Cancel",
            .dangerSkipSSL: "turns off TLS certificate verification",
            .dangerForce: "installs even when the package declares a newer macOS",
            .dangerInline: "Dangerous: %@",

            .yourPackages: "Your packages",
            .packagesCount: "%d packages",
            .filterAll: "All",
            .filterPackages: "Packages",
            .filterDependencies: "Dependencies",
            .hideDependencies: "Hide dependencies",
            .kindPackage: "PACKAGE",
            .kindDependency: "DEPENDENCY",
            .installedOn: "Installed on",
            .installReason: "Reason",
            .reasonRequestedByYou: "Installed by user %@ (you)",
            .reasonRequestedByOther: "Installed by user %@",
            .reasonRequestedUnknown: "Installed by an unknown user",
            .reasonDependency: "Brought in as a dependency",
            .size: "Size",
            .pathLabel: "Path",
            .archLabel: "Architecture",
            .sourceLabel: "Source",
            .commandsLabel: "Commands",
            .linkedLabel: "linked",
            .notLinkedLabel: "not linked",
            .dependents: "Required by",
            .noneDependents: "Nothing depends on it.",
            .uninstall: "Uninstall",
            .dependencyNotRemovable: "Dependencies are installed for the packages that need them and cannot be removed on their own. Uninstall that package instead.",
            .copyCommand: "Copy",
            .copied: "Copied",
            .doctorHint: "Read-only check of the install tree. The exit code is the number of findings.",
            .doctorClean: "No problems found.",
            .runCheck: "Run again",
            .configHint: "What wave actually uses: the install root and every data source. Passwords are masked by the CLI.",
            .refreshAction: "Refresh",
            .upgradesTitle: "Updates available",
            .upgradesNone: "Everything is up to date.",
            .upgradesCount: "%d updates",
            .upgradeAction: "Upgrade",
            .upgradeAllAction: "Upgrade all",
            .compatTooNew: "The installed wave speaks protocol %d; this WaveUI understands %d. Please update WaveUI.",
            .compatMissing: "wave %@ is missing %@. Run `wave selfupdate`.",
            .mirrorTitle: "Data sources",
            .mirrorSource: "Source",
            .mirrorValue: "Address",
            .indexTitle: "Local index",
            .indexPath: "Path",
            .indexAge: "Age",
            .indexPackages: "Packages",
            .indexState: "State",
            .indexFresh: "up to date",
            .indexStale: "stale",
            .refreshIndex: "Refresh index",
            .selfUpdateTitle: "Summerwave CLI",
            .selfUpdateHint: "Runs `wave selfupdate`: the CLI fetches the published build and replaces itself in place.",
            .selfUpdateAction: "Update CLI",
            .cliVersion: "Version",
            .errNetwork: "Network problem. Check the connection or proxy, then retry.",
            .errTLS: "Certificate problem. Check the mirror address or ask the administrator.",
            .errHTTP: "The server answered with an error. Retry later.",
            .errNotFound: "The package name was not found in the index.",
            .errData: "The index record is defective. Report it to the administrator.",
            .errPermission: "Permission denied: this install tree is not writable.",
            .errDisk: "Not enough disk space.",
            .errLocked: "Another wave is running. Wait for it to finish.",
            .errDeclined: "A confirmation was declined.",
            .errUsage: "The command line was invalid.",
            .errFailed: "The operation failed.",
        ],
        .chineseSimplified: [
            .sectionInstalled: "已安装",
            .sectionDiscover: "浏览索引",
            .sectionDoctor: "诊断",
            .sectionConfig: "配置",
            .sectionUpgrades: "升级",
            .language: "语言",

            .filterInstalled: "筛选已安装的软件包",
            .searchIndex: "搜索软件包索引",
            .selectPackage: "选择一个软件包",
            .selectPackageDetail: "在左侧选一个软件包查看详情。",
            .nothingInstalled: "还没有安装任何软件包",
            .nothingInstalledDetail: "用 wave install <名称> 安装一个。",
            .readingInstalled: "正在读取已安装的软件包…",
            .readingIndex: "正在读取软件包索引…",
            .inTheIndex: "索引中",
            .versionsCount: "版本 %1$@",
            .versionsList: "%d 个版本：%@",

            .details: "详情",
            .latest: "最新版本",
            .installedLabel: "已安装",
            .available: "可安装",
            .requiresMacOS: "需要 macOS",
            .binary: "可执行文件",
            .homepage: "主页",
            .license: "许可证",
            .dependencies: "依赖",
            .installedBadge: "已安装",

            .refresh: "刷新",
            .refreshHelp: "重新读取已安装列表与软件包索引",
            .installEllipsis: "安装…",
            .installHelp: "用 wave 安装一个软件包",
            .installedCount: "已安装 %d 个",
            .indexCount: "索引共 %d 个",
            .updated: "更新于 %@",
            .waveError: "wave 出错",
            .ok: "确定",

            .installTitle: "安装软件包",
            .installSubtitle: "以 --json-progress 运行 wave，并显示每一个事件。",
            .packageNamePrompt: "软件包名（例如 jq、ffmpeg@6.1）",
            .packageNameInvalidChars: "只允许字母、数字和 . _ + - @，多个包用逗号或空格分隔。",
            .packageNameDash: "包名必须以字母或数字开头。",
            .operationInstall: "安装",
            .operationUpgrade: "升级",
            .operationReinstall: "重装",
            .arguments: "参数",
            .resumeDetail: "续传被中断的下载",
            .removeOldDetail: "升级后移除旧版本",
            .removeOldHelpOn: "只保留刚装上的版本",
            .removeOldHelpOff: "只有 wave upgrade 接受这个参数",
            .additionalArguments: "附加参数",
            .commandPreview: "命令预览",
            .notSet: "未设置",
            .cancel: "取消",
            .shortcutCancel: "Esc 或 ⌘.",
            .shortcutConfirm: "⌘ ↩",
            .copyError: "复制报错",
            .done: "完成",
            .installAnother: "再装一个",
            .installAction: "安装",
            .finished: "已完成",
            .starting: "正在启动…",
            .working: "正在执行…",
            .cancelled: "已取消。",
            .isInstalled: "%@ 已安装",
            .summerwaveUnavailable: "Summerwave 不可用。",
            .dangerTitle: "存在危险参数",
            .dangerIntro: "下面这些参数会降低安全性或兼容性检查：",
            .dangerConfirm: "仍然安装",
            .dangerCancel: "取消",
            .dangerSkipSSL: "关闭 TLS 证书校验",
            .dangerForce: "即使软件包声明更高的 macOS 版本也强行安装",
            .dangerInline: "危险参数：%@",

            .yourPackages: "你的软件包",
            .packagesCount: "%d 个软件包",
            .filterAll: "全部",
            .filterPackages: "软件包",
            .filterDependencies: "依赖",
            .hideDependencies: "隐藏依赖项",
            .kindPackage: "软件包",
            .kindDependency: "依赖",
            .installedOn: "安装日期",
            .installReason: "安装原因",
            .reasonRequestedByYou: "用户%@(你)安装",
            .reasonRequestedByOther: "用户%@安装",
            .reasonRequestedUnknown: "用户未知安装",
            .reasonDependency: "作为依赖被带入",
            .size: "大小",
            .pathLabel: "路径",
            .archLabel: "架构",
            .sourceLabel: "来源",
            .commandsLabel: "可执行文件",
            .linkedLabel: "已链接",
            .notLinkedLabel: "未链接",
            .dependents: "依赖此项的软件包",
            .noneDependents: "没有软件包依赖它。",
            .uninstall: "卸载",
            .dependencyNotRemovable: "依赖是为需要它的软件包安装的，不能单独卸载。请卸载对应的软件包。",
            .copyCommand: "复制",
            .copied: "已复制",
            .doctorHint: "只读检查安装树；退出码就是发现的问题数量。",
            .doctorClean: "未发现问题。",
            .runCheck: "重新检查",
            .configHint: "wave 实际使用的地址：安装根与各数据源。密码由 CLI 打码。",
            .refreshAction: "刷新",
            .upgradesTitle: "有可用更新",
            .upgradesNone: "全部已是最新。",
            .upgradesCount: "%d 个更新",
            .upgradeAction: "升级",
            .upgradeAllAction: "全部升级",
            .compatTooNew: "本机 wave 的协议号是 %d，本界面只认到 %d。请升级 WaveUI。",
            .compatMissing: "wave %@ 缺少能力：%@。请先运行 `wave selfupdate`。",
            .mirrorTitle: "数据源",
            .mirrorSource: "来源",
            .mirrorValue: "地址",
            .indexTitle: "本地索引",
            .indexPath: "路径",
            .indexAge: "已存在时长",
            .indexPackages: "包数",
            .indexState: "状态",
            .indexFresh: "最新",
            .indexStale: "已过期",
            .refreshIndex: "刷新索引",
            .selfUpdateTitle: "Summerwave 本体",
            .selfUpdateHint: "调用 `wave selfupdate`：CLI 下载已发布的版本并就地替换自己。",
            .selfUpdateAction: "更新本体",
            .cliVersion: "版本",
            .errNetwork: "网络问题：检查连接或代理后重试。",
            .errTLS: "证书问题：检查镜像地址，或联系管理员换证书。",
            .errHTTP: "服务器返回错误，稍后重试。",
            .errNotFound: "索引里没有这个包名。",
            .errData: "索引记录有缺陷，请报告给管理员。",
            .errPermission: "权限不足：这棵安装树不可写。",
            .errDisk: "磁盘空间不足。",
            .errLocked: "另一个 wave 正在运行，等它结束。",
            .errDeclined: "有一项确认被拒绝了。",
            .errUsage: "命令行本身写错了。",
            .errFailed: "操作失败。",
        ],
    ]
}
