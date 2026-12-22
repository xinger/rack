import AppKit

// Only a running server with a known address needs a second click target.
// Keep submenu parents, inactive servers and menu tracking in NSMenu.
final class RunningRow: NSView {
    let openButton = NSButton()
    private let label = NSTextField(labelWithString: "")
    private let launch: () -> Void
    private var tracking: NSTrackingArea?
    private var hovered = false { didSet { needsDisplay = true } }

    init(item: NSMenuItem, url: URL, launch: @escaping () -> Void) {
        self.launch = launch
        let font = NSFont.menuFont(ofSize: 0)
        let width = ceil((item.title as NSString).size(withAttributes: [.font: font]).width)
        super.init(frame: NSRect(x: 0, y: 0, width: min(440, max(178, width + 86)), height: 26))
        autoresizingMask = [.width]
        toolTip = item.toolTip
        label.stringValue = item.title
        label.font = font
        label.lineBreakMode = .byTruncatingMiddle
        label.setAccessibilityElement(false)
        label.frame = NSRect(x: 36, y: 4, width: bounds.width - 79, height: 18)
        label.autoresizingMask = [.width]
        addSubview(label)
        let glyph = NSImage(systemSymbolName: "arrow.up.forward.square", accessibilityDescription: "Open in Browser")
        openButton.image = glyph?.withSymbolConfiguration(.init(pointSize: 13, weight: .medium))
        openButton.title = ""
        openButton.isBordered = false
        openButton.imagePosition = .imageOnly
        openButton.frame = NSRect(x: bounds.width - 39, y: 1, width: 29, height: 24)
        openButton.autoresizingMask = [.minXMargin]
        openButton.target = self
        openButton.action = #selector(openLink)
        openButton.setAccessibilityLabel("Open \(item.title) in Browser")
        openButton.setAccessibilityHelp(url.absoluteString)
        addSubview(openButton)
        setAccessibilityRole(.group)
        setAccessibilityLabel(item.title)
    }

    required init?(coder: NSCoder) { fatalError() }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        let area = NSTrackingArea(rect: .zero, options: [.activeAlways, .mouseEnteredAndExited, .inVisibleRect],
                                  owner: self, userInfo: nil)
        addTrackingArea(area)
        tracking = area
    }

    override func mouseEntered(with event: NSEvent) { hovered = true }
    override func mouseExited(with event: NSEvent) { hovered = false }
    override func viewDidMoveToWindow() { hovered = false }

    override func draw(_ dirtyRect: NSRect) {
        let selected = hovered || enclosingMenuItem?.isHighlighted == true
        if selected {
            NSColor.selectedContentBackgroundColor.setFill()
            NSBezierPath(roundedRect: bounds.insetBy(dx: 5, dy: 0), xRadius: 6, yRadius: 6).fill()
        }
        label.textColor = selected ? .alternateSelectedControlTextColor : .labelColor
        openButton.contentTintColor = selected ? .alternateSelectedControlTextColor : .secondaryLabelColor
        enclosingMenuItem?.image?.draw(in: NSRect(x: 16, y: bounds.midY - 8, width: 16, height: 16))
    }

    override func mouseUp(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        guard bounds.contains(point), point.x < openButton.frame.minX,
              let item = enclosingMenuItem, item.isEnabled, let menu = item.menu else { return }
        let index = menu.index(of: item)
        menu.cancelTracking()
        if index >= 0 { menu.performActionForItem(at: index) }
    }

    @objc private func openLink() {
        enclosingMenuItem?.menu?.cancelTracking()
        launch()
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        let hit = super.hitTest(point)
        return hit === label ? self : hit
    }
}
