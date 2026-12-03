import SwiftUI

/// Primary navigation, mirroring BrewUI's sidebar shape.
enum SidebarItem: String, CaseIterable, Identifiable, Hashable {
    case installed
    case upgrades
    case discover
    case doctor
    case config

    var id: String { rawValue }

    var titleKey: L {
        switch self {
        case .installed: .sectionInstalled
        case .upgrades: .sectionUpgrades
        case .discover: .sectionDiscover
        case .doctor: .sectionDoctor
        case .config: .sectionConfig
        }
    }

    var systemImage: String {
        switch self {
        case .installed: "cube.box.fill"
        case .upgrades: "arrow.up.circle"
        case .discover: "magnifyingglass"
        case .doctor: "stethoscope"
        case .config: "gearshape"
        }
    }
}
