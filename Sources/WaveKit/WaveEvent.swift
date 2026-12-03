import Foundation

/// One line of `wave … --json-progress` output.
///
/// The CLI writes NDJSON: one JSON object per line on stdout, nothing else. This
/// enum mirrors the contract documented in `cli/progressjson.py`; anything the
/// app does not know yet decodes to `.unknown` so a newer CLI cannot break the
/// UI (it simply skips events it does not understand).
public enum WaveEvent: Decodable, Hashable, Sendable {
    case plan(steps: [String])
    case step(name: String, status: String)
    case progress(step: String, done: Int?, total: Int?, percent: Int?)
    case package(name: String, status: String)
    /// `upgrade` decides nothing needs downloading: `up-to-date`, `local-is-newer`
    /// or `upgrading` (the last one precedes the install events).
    case status(package: String, version: String, state: String, fromVersion: String?)
    /// End of `upgrade --all`: what happened to each package.
    case summary(upgraded: [String], unchanged: [String], failed: [String])
    case done(package: String, version: String, bin: String?, linked: Bool?)
    /// `code` is the CLI's failure class (`E_NETWORK`, `E_PERMISSION`, …).
    /// Optional so an older CLI's events still decode.
    case error(message: String, hint: [String]?, code: String?)
    case unknown(type: String)

    public var kind: String {
        switch self {
        case .plan: "plan"
        case .step: "step"
        case .progress: "progress"
        case .package: "package"
        case .status: "status"
        case .summary: "summary"
        case .done: "done"
        case .error: "error"
        case .unknown: "unknown"
        }
    }

    private enum CodingKeys: String, CodingKey {
        case event, steps, name, status, step, done, total, percent
        case package, version, bin, linked, message, hint, code
        case state, fromVersion = "from_version"
        case upgraded, unchanged, failed
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let type = try container.decode(String.self, forKey: .event)
        switch type {
        case "plan":
            self = .plan(steps: try container.decodeIfPresent([String].self, forKey: .steps) ?? [])
        case "step":
            self = .step(
                name: try container.decodeIfPresent(String.self, forKey: .name) ?? "",
                status: try container.decodeIfPresent(String.self, forKey: .status) ?? "start",
            )
        case "progress":
            self = .progress(
                step: try container.decodeIfPresent(String.self, forKey: .step) ?? "",
                done: try container.decodeIfPresent(Int.self, forKey: .done),
                total: try container.decodeIfPresent(Int.self, forKey: .total),
                percent: try container.decodeIfPresent(Int.self, forKey: .percent),
            )
        case "package":
            self = .package(
                name: try container.decodeIfPresent(String.self, forKey: .name) ?? "",
                status: try container.decodeIfPresent(String.self, forKey: .status) ?? "",
            )
        case "status":
            self = .status(
                package: try container.decodeIfPresent(String.self, forKey: .package) ?? "",
                version: try container.decodeIfPresent(String.self, forKey: .version) ?? "",
                state: try container.decodeIfPresent(String.self, forKey: .state) ?? "",
                fromVersion: try container.decodeIfPresent(String.self, forKey: .fromVersion),
            )
        case "summary":
            self = .summary(
                upgraded: try container.decodeIfPresent([String].self, forKey: .upgraded) ?? [],
                unchanged: try container.decodeIfPresent([String].self, forKey: .unchanged) ?? [],
                failed: try container.decodeIfPresent([String].self, forKey: .failed) ?? [],
            )
        case "done":
            self = .done(
                package: try container.decodeIfPresent(String.self, forKey: .package) ?? "",
                version: try container.decodeIfPresent(String.self, forKey: .version) ?? "",
                bin: try container.decodeIfPresent(String.self, forKey: .bin),
                linked: try container.decodeIfPresent(Bool.self, forKey: .linked),
            )
        case "error":
            self = .error(
                message: try container.decodeIfPresent(String.self, forKey: .message) ?? "",
                hint: try container.decodeIfPresent([String].self, forKey: .hint),
                code: try container.decodeIfPresent(String.self, forKey: .code),
            )
        default:
            self = .unknown(type: type)
        }
    }
}
