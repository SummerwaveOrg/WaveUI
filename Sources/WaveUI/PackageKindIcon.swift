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
        Group {
            if isDependency {
                // Tilted 45°: the puzzle piece reads as "a part of something
                // else" from this angle, and it is unmistakably not the
                // package box.
                Image(systemName: "puzzlepiece.fill")
                    .font(.system(size: size))
                    .rotationEffect(.degrees(45))
            } else {
                Image(systemName: "shippingbox.fill")
                    .font(.system(size: size))
            }
        }
        .foregroundStyle(isDependency ? Color.waveDependencyBlue : Color.orange)
        .frame(width: 18, height: 18)
        .accessibilityHidden(true)
    }
}
