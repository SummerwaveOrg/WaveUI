import SwiftUI
import WaveKit

@main
struct WaveUIApp: App {
    @State private var model = AppModel()
    @State private var localizer = Localizer()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(model)
                .environment(localizer)
        }
        .defaultSize(width: 1120, height: 720)
        .windowToolbarStyle(.unified)
    }
}
