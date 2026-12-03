import SwiftUI

/// Turns the CLI's `error.code` into one actionable sentence.
///
/// The code vocabulary is fixed by `docs/CLI-CONTRACT.md`; matching on the code
/// (not on `message`) is what keeps this stable across translations and wording
/// changes.
enum ErrorAdvice {
    @MainActor static func sentence(for code: String?, _ l: Localizer) -> String? {
        guard let code else { return nil }
        switch code {
        case "E_NETWORK": return l(.errNetwork)
        case "E_TLS": return l(.errTLS)
        case "E_HTTP": return l(.errHTTP)
        case "E_NOT_FOUND": return l(.errNotFound)
        case "E_DATA": return l(.errData)
        case "E_PERMISSION": return l(.errPermission)
        case "E_DISK": return l(.errDisk)
        case "E_LOCKED": return l(.errLocked)
        case "E_DECLINED": return l(.errDeclined)
        case "E_USAGE": return l(.errUsage)
        default: return l(.errFailed)
        }
    }

    /// Codes the user can usefully retry immediately.
    static func isRetryable(_ code: String?) -> Bool {
        switch code {
        case "E_NETWORK", "E_HTTP", "E_LOCKED": true
        default: false
        }
    }
}
