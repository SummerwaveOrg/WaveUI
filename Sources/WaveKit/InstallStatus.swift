import Foundation

/// `wave status --json`: the local inventory. No network involved.
public struct InstallStatus: Decodable, Sendable {
    public let baseDir: String
    public let packages: [InstalledDetail]

    enum CodingKeys: String, CodingKey {
        case baseDir = "base_dir"
        case packages
    }

    /// `dep name → names that depend on it`, derived client-side: the CLI
    /// deliberately stores no back-references (see pkg/receipt.py), so the GUI
    /// derives them from the `deps` arrays it already has.
    public var dependents: [String: [String]] {
        var map: [String: [String]] = [:]
        for package in packages {
            for dependency in package.deps {
                let name = dependency.split(separator: "@", maxSplits: 1).first.map(String.init)
                    ?? dependency
                map[name, default: []].append(package.name)
            }
        }
        return map
    }

    public func dependents(of name: String) -> [String] {
        (dependents[name] ?? []).sorted()
    }

    public func package(named name: String) -> InstalledDetail? {
        packages.first { $0.name == name }
    }
}

public struct InstalledDetail: Decodable, Identifiable, Hashable, Sendable {
    public enum Kind: String, Decodable, Sendable {
        case package = "pkg"
        case dependency = "dep"
    }

    public var id: String { name }

    public let name: String
    public let version: String
    public let versions: [String]
    public let kind: Kind
    public let requested: Bool
    public let installedAt: String?
    public let arch: String?
    public let tree: Bool
    public let linked: Bool
    public let linkedVersion: String?
    public let commands: [String]
    public let deps: [String]
    public let path: String
    public let sizeBytes: Int
    public let file: String
    public let sha256: String
    public let source: String
    public let installedBy: String?
    /// Which user wrote the receipt. Multi-user trees are expected: /opt/macwave
    /// is group-writable by admins, so different people can install packages.
    public let installedByUser: String?

    enum CodingKeys: String, CodingKey {
        case name, version, versions, kind, requested, arch, tree, linked
        case commands, deps, path, file, sha256, source
        case installedAt = "installed_at"
        case linkedVersion = "linked_version"
        case sizeBytes = "size_bytes"
        case installedBy = "installed_by"
        case installedByUser = "installed_by_user"
    }

    /// Packages may be removed on their own; dependencies belong to whoever
    /// needs them, so `wave uninstall <dep>` is not a supported action.
    public var isRemovable: Bool { kind == .package }

    /// The unversioned link points somewhere other than the newest version.
    public var linkIsStale: Bool {
        linked && linkedVersion != version
    }

    /// `2026-12-01T10:00:00Z` → a locale-formatted date, when parseable.
    public var installedDate: Date? {
        guard let installedAt else { return nil }
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter.date(from: installedAt)
    }
}

/// One line of `wave doctor --raw`: `severity<TAB>check<TAB>detail`.
public struct DoctorFinding: Identifiable, Hashable, Sendable {
    public let severity: String
    public let check: String
    public let detail: String

    public var id: String { "\(severity)|\(check)|\(detail)" }
    public var isError: Bool { severity.lowercased() == "error" }

    public static func parse(_ output: String) -> [DoctorFinding] {
        output.split(separator: "\n").compactMap { line in
            let parts = line.split(separator: "\t", maxSplits: 2, omittingEmptySubsequences: false)
            guard parts.count == 3 else { return nil }
            return DoctorFinding(
                severity: String(parts[0]).trimmingCharacters(in: .whitespaces),
                check: String(parts[1]),
                detail: String(parts[2]),
            )
        }
    }
}
