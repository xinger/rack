import AppKit

/// Keep the system's template icon and tint just the top light.
final class RackIndicator: NSView {
    enum State: String, CaseIterable {
        case idle = "Stopped"
        case running = "Running"
        case mixed = "Some servers failed"
        case failed = "All servers failed"

        var color: NSColor? {
            switch self {
            case .idle: return nil // Keep the native dot in the menu bar’s tint.
            case .running: return NSColor(srgbRed: 0.26, green: 0.96, blue: 0.61, alpha: 1)
            case .mixed: return NSColor(srgbRed: 1, green: 0.83, blue: 0.03, alpha: 1)
            case .failed: return NSColor(srgbRed: 1, green: 0.22, blue: 0.19, alpha: 1)
            }
        }
    }

    var state: State = .idle {
        didSet {
            if oldValue != state { needsDisplay = true }
        }
    }

    func install(on button: NSButton) {
        button.image = NSImage(systemSymbolName: "server.rack", accessibilityDescription: "rack")
        button.imagePosition = .imageOnly
        frame = button.bounds
        autoresizingMask = [.width, .height]
        setAccessibilityElement(false)
        button.addSubview(self)
    }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func draw(_ dirtyRect: NSRect) {
        guard let color = state.color, let button = superview as? NSButton, let image = button.image else { return }
        let center = convert(NSPoint(x: button.bounds.midX, y: button.bounds.midY), from: button)
        // The top LED is centered 4.25 pt right and 3.25 pt up in the 18 × 14 symbol.
        let x = center.x + 4.25 * image.size.width / 18
        let y = center.y + 3.25 * image.size.height / 14
        let dot = NSBezierPath(ovalIn: NSRect(x: x - 1.1, y: y - 1.1, width: 2.2, height: 2.2))
        NSColor.black.withAlphaComponent(0.42).setStroke()
        dot.lineWidth = 0.55
        dot.stroke()
        color.setFill()
        dot.fill()
    }
}
