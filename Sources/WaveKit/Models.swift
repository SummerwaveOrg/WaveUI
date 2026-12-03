import Foundation

/// One package as returned by `wave list --json`.
///
/// `installed` may hold several versions: Summerwave keeps old versions around
/// until you remove them, and the GUI must not flatten that away.
public struct InstalledPackage: Decodable, Identifiable, Hashable, Sendable {
    public var id: String { name }
    public let name: String
    public let installed: [String]

    public init(name: String, installed: [String]) {
        self.name = name
        self.installed = installed
    }

    /// The version the unversioned link normally points at (the newest one).
    public var newest: String? { installed.last }
}

public struct InstalledList: Decodable, Sendable {
    public let packages: [InstalledPackage]
}

/// `wave info <name> --json`.
///
/// Optional fields are optional on purpose: the index does not carry all of them
/// for every package yet, and a missing field must not fail decoding.
public struct PackageInfo: Decodable, Identifiable, Hashable, Sendable {
    public var id: String { name }
    public let name: String
    public let author: String?
    public let description: String?
    public let homepage: String?
    public let license: String?
    public let installed: [String]
    public let available: [String]
    public let latest: String?
    public let minOS: String?
    public let binName: String?
    public let url: String?
    public let file: String?
    public let sha256: String?
    public let deps: [String]?

    enum CodingKeys: String, CodingKey {
        case name, author, description, homepage, license
        case installed, available, latest
        case minOS = "min_os"
        case binName = "bin_name"
        case url, file, sha256, deps
    }

    public var displayName: String { binName ?? name }
    public var installedVersion: String? { installed.last }
    public var availableVersion: String? { available.first }
    public var isInstalled: Bool { !installed.isEmpty }

    /// A newer version exists in the index. This is intentionally a string
    /// comparison: the CLI is the authority on version ordering, and M0 does not
    /// try to reimplement it. The Upgrades view is out of scope for M0 anyway.
    public var hasUpgrade: Bool {
        guard let installedVersion, let availableVersion else { return false }
        return installedVersion != availableVersion
    }
}

/// `wave search --all --json` and `wave search <keyword> --json`.
public struct SearchResult: Decodable, Sendable {
    public let query: String
    public let all: Bool
    public let packages: [String]
}
