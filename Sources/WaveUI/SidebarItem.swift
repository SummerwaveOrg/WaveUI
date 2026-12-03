import SwiftUI

/// Primary navigation, mirroring BrewUI's sidebar shape.
enum SidebarItem: String, CaseIterable, Identifiable, Hashable {
    case installed
    case discover

    var id: String { rawValue }

    var title: String {
        switch self {
        case .installed: "Installed"
        case .discover: "Discover"
        }
    }

    var systemImage: String {
        switch self {
        case .installed: "cube.box.fill"
        case .discover: "magnifyingglass"
        }
    }
}
