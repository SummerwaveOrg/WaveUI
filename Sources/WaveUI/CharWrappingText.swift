import AppKit
import SwiftUI

/// Monospaced text that fills a line before wrapping.
///
/// `Text` breaks at word boundaries, which splits a mirror URL at every `/` and
/// leaves the rest of the line empty; paths and URLs here are single tokens, so
/// a character-wrapped `NSTextField` gives them the full width instead. The
/// string is left untouched, so copying a path or URL yields clean text.
struct CharWrappingText: NSViewRepresentable {
    let text: String
    var link: URL?

    func makeNSView(context: Context) -> NSTextField {
        let field: NSTextField = link == nil ? CharWrappingField() : LinkField()
        field.isEditable = false
        field.isBezeled = false
        field.drawsBackground = false
        field.backgroundColor = .clear
        field.isSelectable = link == nil
        field.maximumNumberOfLines = 0
        field.lineBreakMode = .byCharWrapping
        field.cell?.wraps = true
        field.cell?.isScrollable = false
        apply(to: field)
        return field
    }

    func updateNSView(_ nsView: NSTextField, context: Context) {
        apply(to: nsView)
    }

    func sizeThatFits(_ proposal: ProposedViewSize,
                      nsView: NSTextField,
                      context: Context) -> CGSize? {
        guard let width = proposal.width, width > 0, let cell = nsView.cell else {
            return nil
        }
        let height = cell.cellSize(
            forBounds: NSRect(x: 0, y: 0, width: width, height: .greatestFiniteMagnitude)
        ).height
        return CGSize(width: width, height: ceil(height))
    }

    private func apply(to field: NSTextField) {
        let font = NSFont.monospacedSystemFont(ofSize: NSFont.systemFontSize, weight: .regular)
        var attributes: [NSAttributedString.Key: Any] = [.font: font]
        attributes[.foregroundColor] = link == nil ? NSColor.labelColor : NSColor.linkColor
        if link != nil {
            attributes[.underlineStyle] = NSUnderlineStyle.single.rawValue
        }
        field.attributedStringValue = NSAttributedString(string: text, attributes: attributes)
        (field as? LinkField)?.link = link
    }
}

private final class CharWrappingField: NSTextField {}

private final class LinkField: NSTextField {
    var link: URL?

    override func mouseDown(with event: NSEvent) {
        if let link {
            NSWorkspace.shared.open(link)
        } else {
            super.mouseDown(with: event)
        }
    }

    override func resetCursorRects() {
        addCursorRect(bounds, cursor: .pointingHand)
    }
}
