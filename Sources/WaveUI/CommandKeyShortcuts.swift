import AppKit
import SwiftUI

/// `⌘↩` to confirm, `⌘.` to cancel.
///
/// `.keyboardShortcut` cannot express these: AppKit claims `⌘.` for
/// `cancelOperation:` before SwiftUI's key-equivalent handling runs, so both
/// keys are taken from a local event monitor while the view is on screen.
private struct CommandKeyShortcuts: ViewModifier {
    let onConfirm: () -> Void
    let onCancel: () -> Void

    @State private var monitor: Any?

    func body(content: Content) -> some View {
        content
            .onAppear {
                monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
                    let isCommand = event.modifierFlags.contains(.command)
                    switch event.charactersIgnoringModifiers {
                    case "\u{1b}":
                        onCancel()
                    case "\r", "\u{3}" where isCommand:
                        onConfirm()
                    case "." where isCommand:
                        onCancel()
                    default:
                        return event
                    }
                    return nil
                }
            }
            .onDisappear {
                if let monitor {
                    NSEvent.removeMonitor(monitor)
                }
                monitor = nil
            }
    }
}

extension View {
    /// Adds `⌘↩` / `⌘.` while the view is on screen. Both closures read the live
    /// state of the caller, so they can no-op when an action is unavailable.
    func commandKeyShortcuts(
        onConfirm: @escaping () -> Void,
        onCancel: @escaping () -> Void,
    ) -> some View {
        modifier(CommandKeyShortcuts(onConfirm: onConfirm, onCancel: onCancel))
    }
}
