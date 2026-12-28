import AppKit

final class StripView: NSView {
    var shortcuts: [Shortcut] = Shortcut.defaults() {
        didSet { needsDisplay = true }
    }
    var activeIndex: Int = -1 {
        didSet { needsDisplay = true }
    }

    private func symbolName(for kind: ShortcutKind) -> String {
        switch kind {
        case .notes, .textEdit: return "note.text"
        case .chatGPT: return "bubble.left.and.text.bubble.right"
        case .documents, .folder: return "folder.fill"
        case .website: return "globe"
        case .mute: return "speaker.slash.fill"
        case .playPause: return "playpause.fill"
        case .file: return "doc.fill"
        }
    }

    private func drawGradientPill(rect: NSRect, radius: CGFloat, top: NSColor, bottom: NSColor, border: NSColor, lineWidth: CGFloat = 1.5) {
        let path = NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)
        let gradient = NSGradient(starting: top, ending: bottom)
        gradient?.draw(in: path, angle: -90)
        border.setStroke()
        path.lineWidth = lineWidth
        path.stroke()
    }

    private func drawSymbol(_ name: String, in rect: NSRect, pointSize: CGFloat, color: NSColor) {
        let config = NSImage.SymbolConfiguration(pointSize: pointSize, weight: .semibold)
        guard let image = NSImage(systemSymbolName: name, accessibilityDescription: nil)?
            .withSymbolConfiguration(config) else { return }

        let size = image.size
        let drawRect = NSRect(
            x: rect.midX - size.width / 2,
            y: rect.midY - size.height / 2,
            width: size.width,
            height: size.height
        )
        let tinted = NSImage(size: size, flipped: false) { bounds in
            image.draw(in: bounds)
            color.set()
            bounds.fill(using: .sourceAtop)
            return true
        }
        tinted.draw(in: drawRect)
    }

    private static func color(hex: UInt32, alpha: CGFloat = 1.0) -> NSColor {
        let r = CGFloat((hex >> 16) & 0xff) / 255.0
        let g = CGFloat((hex >> 8) & 0xff) / 255.0
        let b = CGFloat(hex & 0xff) / 255.0
        return NSColor(srgbRed: r, green: g, blue: b, alpha: alpha)
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        NSColor.clear.set()
        dirtyRect.fill()

        guard activeIndex >= 0, shortcuts.count == 5 else { return }

        let scale = bounds.width / 700.0
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        paragraph.lineBreakMode = .byTruncatingTail

        let textAttrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 13 * scale, weight: .bold),
            .foregroundColor: NSColor.white,
            .paragraphStyle: paragraph
        ]

        if activeIndex < 5 {
            let panelRect = NSRect(x: 30.5 * scale, y: 30.5 * scale, width: 639 * scale, height: 79 * scale)
            drawGradientPill(
                rect: panelRect,
                radius: 20 * scale,
                top: Self.color(hex: 0x2c303d, alpha: 0.96),
                bottom: Self.color(hex: 0x1d202b, alpha: 0.96),
                border: Self.color(hex: 0xaab0bc, alpha: 0.85),
                lineWidth: 1.25 * scale
            )

            for i in 0..<5 {
                let x = (37.5 + Double(i) * 126.0) * scale
                let itemRect = NSRect(x: x, y: 37.5 * scale, width: 121 * scale, height: 65 * scale)
                if activeIndex == i {
                    drawGradientPill(
                        rect: itemRect,
                        radius: 15 * scale,
                        top: Self.color(hex: 0x23a6ff),
                        bottom: Self.color(hex: 0x0879ee),
                        border: Self.color(hex: 0x64dcff),
                        lineWidth: 1.2 * scale
                    )
                } else {
                    drawGradientPill(
                        rect: itemRect,
                        radius: 15 * scale,
                        top: Self.color(hex: 0x3d414d),
                        bottom: Self.color(hex: 0x30333f),
                        border: Self.color(hex: 0x303340),
                        lineWidth: 1.0 * scale
                    )
                }

                let iconRect = NSRect(x: x, y: 69 * scale, width: 121 * scale, height: 24 * scale)
                drawSymbol(symbolName(for: shortcuts[i].kind), in: iconRect, pointSize: 18 * scale, color: .white)

                let labelRect = NSRect(x: x + 4 * scale, y: 44 * scale, width: 113 * scale, height: 20 * scale)
                NSString(string: shortcuts[i].label).draw(in: labelRect, withAttributes: textAttrs)
            }
        } else if activeIndex < 10 {
            let active = shortcuts[activeIndex - 5]
            let label = NSString(string: active.label)
            let measured = label.size(withAttributes: textAttrs).width
            let width = 62 * scale + ceil(measured) + 12 * scale
            let x = (bounds.width - width) / 2.0
            let pillRect = NSRect(x: x, y: 44 * scale, width: width, height: 51 * scale)
            drawGradientPill(
                rect: pillRect,
                radius: 25 * scale,
                top: Self.color(hex: 0x2c303d, alpha: 0.96),
                bottom: Self.color(hex: 0x1d202b, alpha: 0.96),
                border: Self.color(hex: 0xaab0bc, alpha: 0.85),
                lineWidth: 1.25 * scale
            )

            let badgeRect = NSRect(x: x + 7 * scale, y: 52.5 * scale, width: 34 * scale, height: 34 * scale)
            let badgePath = NSBezierPath(ovalIn: badgeRect)
            Self.color(hex: 0x0c89f9).setFill()
            badgePath.fill()
            drawSymbol(symbolName(for: active.kind), in: badgeRect, pointSize: 15 * scale, color: .white)

            let leftAttrs: [NSAttributedString.Key: Any] = [
                .font: NSFont.systemFont(ofSize: 13 * scale, weight: .bold),
                .foregroundColor: NSColor.white
            ]
            let textHeight = label.size(withAttributes: leftAttrs).height
            let textRect = NSRect(
                x: x + 49 * scale,
                y: pillRect.midY - textHeight / 2.0,
                width: width - 58 * scale,
                height: textHeight
            )
            label.draw(in: textRect, withAttributes: leftAttrs)
        }
    }
}

final class OverlayController {
    private let panel: NSPanel
    private let stripView: StripView
    private var lastIndex = -1

    init(shortcuts: [Shortcut]) {
        stripView = StripView(frame: NSRect(x: 0, y: 0, width: 700, height: 150))
        stripView.shortcuts = shortcuts

        panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 700, height: 150),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle, .transient]
        panel.contentView = stripView
    }

    func setShortcuts(_ items: [Shortcut]) {
        display(-1)
        stripView.shortcuts = items
    }

    func display(_ index: Int) {
        if index < 0 {
            if panel.isVisible {
                panel.orderOut(nil)
            }
            lastIndex = -1
            return
        }
        if lastIndex == index && panel.isVisible {
            return
        }

        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first(where: { NSMouseInRect(mouse, $0.frame, false) }) ?? NSScreen.main
        if let screen {
            let visible = screen.visibleFrame
            let width = min(700.0, visible.width - 24.0)
            let height = width * (150.0 / 700.0)
            let originX = visible.midX - width / 2.0
            let originY = visible.minY
            panel.setFrame(NSRect(x: originX, y: originY, width: width, height: height), display: true)
            stripView.frame = NSRect(x: 0, y: 0, width: width, height: height)
        }

        stripView.activeIndex = index
        lastIndex = index
        if !panel.isVisible {
            panel.orderFrontRegardless()
        }
    }
}
