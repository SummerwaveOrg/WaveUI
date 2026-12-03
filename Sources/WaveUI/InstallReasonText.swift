import Foundation
import WaveKit

/// Renders the "安装原因" cell.
///
/// The tree is shared between admins, so the reason has to name *who* installed
/// the package rather than assume it was the person looking at the screen:
///
///   用户zhangsan(你)安装      — installed by the current user
///   用户lisi安装              — installed by someone else
///   用户未知安装              — no receipt and no readable owner (legacy tree)
enum InstallReasonText {
    @MainActor static func describe(_ package: InstalledDetail,
                         currentUser: String = NSUserName(),
                         _ l: Localizer) -> String
    {
        guard package.requested else {
            return l(.reasonDependency)
        }
        guard let user = package.installedByUser, !user.isEmpty else {
            return l(.reasonRequestedUnknown)
        }
        return user == currentUser
            ? l(.reasonRequestedByYou, user)
            : l(.reasonRequestedByOther, user)
    }
}
