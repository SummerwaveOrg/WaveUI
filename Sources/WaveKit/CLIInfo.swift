import Foundation

/// `wave version --json` / `wave -V --json`: what the installed CLI can do.
///
/// The app refuses to drive a CLI whose `protocol` is newer than it understands,
/// and hides features whose capability is missing — much better than calling a
/// command that does not exist and showing a decode error.
public struct CLIInfo: Decodable, Sendable {
    /// The protocol this build of WaveUI understands (see docs/CLI-CONTRACT.md).
    public static let supportedProtocol = 1

    public let version: String
    public let protocolNumber: Int
    public let capabilities: [String]
    public let platform: String?
    public let baseDir: String?

    enum CodingKeys: String, CodingKey {
        case version, capabilities, platform
        case protocolNumber = "protocol"
        case baseDir = "base_dir"
    }

    public func supports(_ capability: String) -> Bool {
        capabilities.contains(capability)
    }

    /// Newer protocol than we know: fields may have changed meaning.
    public var isTooNew: Bool { protocolNumber > Self.supportedProtocol }

    /// Capabilities WaveUI needs for its write path.
    public var missingRequiredCapabilities: [String] {
        ["json-progress", "status"].filter { !supports($0) }
    }
}

/// `wave catalog --json`: the whole index projected into one document, served
/// from a local snapshot. This is what the Discover list reads; searching is a
/// local filter, so typing never hits the network.
public struct CatalogDocument: Decodable, Sendable {
    public let schema: Int?
    public let generatedAt: String?
    public let packages: [CatalogPackage]

    enum CodingKeys: String, CodingKey {
        case schema, packages
        case generatedAt = "generated_at"
    }
}

public struct CatalogPackage: Decodable, Identifiable, Hashable, Sendable {
    public enum Kind: String, Decodable, Sendable {
        case package = "pkg"
        /// The catalog spells it `deps`; `wave status` spells it `dep`.
        case dependency = "deps"
    }

    public var id: String { name }
    public let name: String
    public let description: String?
    public let kind: Kind
    public let latest: String?
    public let versions: [String]
}

/// One row of `wave outdated --json`.
public struct OutdatedItem: Decodable, Identifiable, Hashable, Sendable {
    public var id: String { name }
    public let name: String
    public let installed: String
    public let latest: String
    public let status: String
    public let linked: String?
}

/// `wave mirror get --json`.
public struct MirrorConfig: Decodable, Sendable {
    public let mirrors: [MirrorEntry]
}

public struct MirrorEntry: Decodable, Identifiable, Hashable, Sendable {
    public var id: String { name }
    public let name: String
    public let env: String?
    public let source: String
    public let requiresAuth: Bool?
    public let user: String?
    /// Already masked by the CLI (`******`); never printed raw by the app.
    public let value: String?

    enum CodingKeys: String, CodingKey {
        case name, env, source, user, value
        case requiresAuth = "requires_auth"
    }
}

/// `wave index status --json`.
public struct IndexStatus: Decodable, Sendable {
    public let path: String
    public let exists: Bool
    public let ageSeconds: Int?
    public let fresh: Bool?
    public let maxAgeSeconds: Int?
    public let schema: Int?
    public let generatedAt: String?
    public let indexCommit: String?
    public let packages: Int?

    enum CodingKeys: String, CodingKey {
        case path, exists, fresh, schema, packages
        case ageSeconds = "age_seconds"
        case maxAgeSeconds = "max_age_seconds"
        case generatedAt = "generated_at"
        case indexCommit = "index_commit"
    }
}
