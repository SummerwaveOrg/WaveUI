import SwiftUI

/// The Summerwave logo shipped in `Resources/`.
///
/// Loaded through `Bundle.module` rather than an asset catalog: the package has
/// no asset catalog yet, and a loose PNG is enough for a single icon. If more
/// images appear, moving to `Assets.xcassets` is the natural next step.
enum AppIcon {
    static let image: NSImage? = {
        guard let url = Bundle.module.url(forResource: "SummerwaveIcon", withExtension: "png") else {
            return nil
        }
        return NSImage(contentsOf: url)
    }()
}

/// The logo as a SwiftUI view, falling back to an SF Symbol if the resource is
/// missing (a broken bundle should not leave a hole in the layout).
struct AppIconView: View {
    var size: CGFloat = 44

    var body: some View {
        if let image = AppIcon.image {
            Image(nsImage: image)
                .resizable()
                .interpolation(.high)
                .aspectRatio(contentMode: .fit)
                .frame(width: size, height: size)
                .clipShape(RoundedRectangle(cornerRadius: size * 0.22, style: .continuous))
                .accessibilityHidden(true)
        } else {
            Image(systemName: "water.waves")
                .font(.system(size: size * 0.8))
                .foregroundStyle(.tint)
                .frame(width: size, height: size)
                .accessibilityHidden(true)
        }
    }
}
