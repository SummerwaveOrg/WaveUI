import SwiftUI

/// The leading glyph for a row, by kind.
///
/// Packages keep the orange shipping box (the same symbol the rest of the UI
/// uses for "a package you installed"). Dependencies get a puzzle piece: they
/// exist only as a part of something else, which is also why they cannot be
/// uninstalled on their own.
struct PackageKindIcon: View {
    let isDependency: Bool
    var size: CGFloat = 13

    var body: some View {
        Image(systemName: isDependency ? "puzzlepiece.extension.fill" : "shippingbox.fill")
            .font(.system(size: size))
            .foregroundStyle(isDependency ? Color.blue : Color.orange)
            .frame(width: 18)
            .accessibilityHidden(true)
    }
}
