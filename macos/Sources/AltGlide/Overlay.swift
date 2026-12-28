import AppKit
import QuartzCore

// Shared SF Symbol mapping so the overlay and shortcut editor stay visually unified.
enum ShortcutSymbols {
    static func name(for kind: ShortcutKind) -> String {
        switch kind {
        case .notes: return "note.text"
        case .textEdit: return "doc.text"
        case .chatGPT: return "bubble.left.and.text.bubble.right"
        case .documents: return "folder"
        case .folder: return "folder.fill"
        case .website: return "globe"
        case .mute: return "speaker.slash.fill"
        case .playPause: return "playpause.fill"
        case .file: return "doc"
        }
    }
}

/// Generates a crisp stretchable mask image so NSVisualEffectView clips blur
/// cleanly to rounded corners with zero jagged edges or fringe artifacts.
private func makeRoundedMaskImage(cornerRadius: CGFloat) -> NSImage {
    let side = cornerRadius * 2 + 2
    let img = NSImage(size: NSSize(width: side, height: side), flipped: false) { rect in
        NSColor.black.setFill()
        NSBezierPath(roundedRect: rect, xRadius: cornerRadius, yRadius: cornerRadius).fill()
        return true
    }
    img.capInsets = NSEdgeInsets(top: cornerRadius, left: cornerRadius, bottom: cornerRadius, right: cornerRadius)
    img.resizingMode = .stretch
    return img
}

private final class MinimalSurfaceView: NSView {
    private let effectView = NSVisualEffectView()
    private let tintView = NSView()
    private let borderLayer = CALayer()
    private let radius: CGFloat

    init(frame: NSRect, cornerRadius: CGFloat) {
        self.radius = cornerRadius
        super.init(frame: frame)
        wantsLayer = true
        layer?.cornerRadius = cornerRadius
        layer?.cornerCurve = .continuous
        layer?.masksToBounds = true

        // Clean frosted graphite surface using Apple's supported maskImage for sharp blur corners.
        effectView.frame = bounds
        effectView.autoresizingMask = [.width, .height]
        effectView.material = .popover
        effectView.blendingMode = .behindWindow
        effectView.state = .active
        effectView.appearance = NSAppearance(named: .darkAqua)
        effectView.maskImage = makeRoundedMaskImage(cornerRadius: cornerRadius)
        addSubview(effectView)

        // Subtle neutral dark tint for crisp contrast on any wallpaper (no harsh neon).
        tintView.frame = bounds
        tintView.autoresizingMask = [.width, .height]
        tintView.wantsLayer = true
        tintView.layer?.backgroundColor = NSColor(srgbRed: 0.09, green: 0.095, blue: 0.11, alpha: 0.72).cgColor
        addSubview(tintView)

        // Uniform 1px hairline border matching the exact concentric radius.
        borderLayer.cornerRadius = cornerRadius
        borderLayer.cornerCurve = .continuous
        borderLayer.borderWidth = 1.0
        borderLayer.borderColor = NSColor.white.withAlphaComponent(0.14).cgColor
        borderLayer.frame = bounds
        layer?.addSublayer(borderLayer)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layout() {
        super.layout()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        borderLayer.frame = bounds
        CATransaction.commit()
    }
}

private final class StripSlotView: NSView {
    private let iconView = NSImageView()
    private let titleLabel = NSTextField(labelWithString: "")

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true

        iconView.imageScaling = .scaleProportionallyUpOrDown
        iconView.translatesAutoresizingMaskIntoConstraints = false

        titleLabel.font = NSFont.systemFont(ofSize: 11.5, weight: .medium)
        titleLabel.alignment = .center
        titleLabel.lineBreakMode = .byTruncatingTail
        titleLabel.maximumNumberOfLines = 1
        titleLabel.translatesAutoresizingMaskIntoConstraints = false

        addSubview(iconView)
        addSubview(titleLabel)

        NSLayoutConstraint.activate([
            iconView.centerXAnchor.constraint(equalTo: centerXAnchor),
            iconView.topAnchor.constraint(equalTo: topAnchor, constant: 13),
            iconView.widthAnchor.constraint(equalToConstant: 21),
            iconView.heightAnchor.constraint(equalToConstant: 20),

            titleLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 6),
            titleLabel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -6),
            titleLabel.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -10)
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(with shortcut: Shortcut, selected: Bool) {
        let weight: NSFont.Weight = selected ? .semibold : .regular
        let config = NSImage.SymbolConfiguration(pointSize: 17, weight: weight)
        iconView.image = NSImage(systemSymbolName: ShortcutSymbols.name(for: shortcut.kind), accessibilityDescription: shortcut.label)?
            .withSymbolConfiguration(config)
        iconView.contentTintColor = selected ? .white : NSColor.white.withAlphaComponent(0.66)
        titleLabel.stringValue = shortcut.label
        titleLabel.textColor = selected ? .white : NSColor.white.withAlphaComponent(0.62)
        titleLabel.font = NSFont.systemFont(ofSize: 11.5, weight: selected ? .semibold : .medium)
    }
}

private final class StripContentView: NSView {
    // Mathematically concentric geometry: outer radius (18) = inner radius (12) + padding (6).
    private let pillWidth: CGFloat = 580
    private let pillHeight: CGFloat = 74
    private let outerRadius: CGFloat = 18
    private let slotPadding: CGFloat = 6
    private let slotSpacing: CGFloat = 4
    private var innerRadius: CGFloat { outerRadius - slotPadding } // 12pt

    private let stripSurface: MinimalSurfaceView
    private let selectionPill = NSView()
    private var slotViews: [StripSlotView] = []

    private let chipSurface: MinimalSurfaceView
    private let chipIconView = NSImageView()
    private let chipLabel = NSTextField(labelWithString: "")

    var shortcuts: [Shortcut] = Shortcut.defaults() {
        didSet { refreshLabels() }
    }

    override init(frame: NSRect) {
        stripSurface = MinimalSurfaceView(
            frame: NSRect(x: 40, y: 18, width: 580, height: 74),
            cornerRadius: 18
        )
        chipSurface = MinimalSurfaceView(
            frame: NSRect(x: 240, y: 32, width: 200, height: 42),
            cornerRadius: 21
        )
        super.init(frame: frame)
        wantsLayer = true
        buildStrip()
        buildChip()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func slotFrame(for index: Int) -> NSRect {
        let innerWidth = pillWidth - slotPadding * 2 - slotSpacing * 4
        let slotWidth = innerWidth / 5.0
        let x = slotPadding + CGFloat(index) * (slotWidth + slotSpacing)
        return NSRect(x: x, y: slotPadding, width: slotWidth, height: pillHeight - slotPadding * 2)
    }

    private func buildStrip() {
        stripSurface.frame = NSRect(x: (bounds.width - pillWidth) / 2.0, y: 18, width: pillWidth, height: pillHeight)

        // Minimal translucent highlight pill (macOS Spotlight/Command-palette feel).
        selectionPill.wantsLayer = true
        selectionPill.frame = slotFrame(for: 0)
        selectionPill.layer?.cornerRadius = innerRadius
        selectionPill.layer?.cornerCurve = .continuous
        selectionPill.layer?.backgroundColor = NSColor.white.withAlphaComponent(0.15).cgColor
        selectionPill.layer?.borderWidth = 0.5
        selectionPill.layer?.borderColor = NSColor.white.withAlphaComponent(0.22).cgColor
        stripSurface.addSubview(selectionPill)

        for i in 0..<5 {
            let slotView = StripSlotView(frame: slotFrame(for: i))
            stripSurface.addSubview(slotView)
            slotViews.append(slotView)
        }

        addSubview(stripSurface)
        refreshLabels()
    }

    private func buildChip() {
        chipSurface.isHidden = true

        chipIconView.imageScaling = .scaleProportionallyUpOrDown
        chipIconView.contentTintColor = .white
        chipIconView.frame = NSRect(x: 15, y: 12, width: 18, height: 18)

        chipLabel.font = NSFont.systemFont(ofSize: 13, weight: .semibold)
        chipLabel.textColor = .white
        chipLabel.lineBreakMode = .byTruncatingTail

        chipSurface.addSubview(chipIconView)
        chipSurface.addSubview(chipLabel)
        addSubview(chipSurface)
    }

    private func refreshLabels() {
        guard shortcuts.count == 5, slotViews.count == 5 else { return }
        for i in 0..<5 {
            slotViews[i].configure(with: shortcuts[i], selected: false)
        }
    }

    func update(index: Int, animateSelection: Bool) {
        guard shortcuts.count == 5 else { return }

        if index >= 0 && index < 5 {
            stripSurface.isHidden = false
            chipSurface.isHidden = true
            stripSurface.frame.origin.x = (bounds.width - pillWidth) / 2.0

            let targetFrame = slotFrame(for: index)
            if animateSelection {
                NSAnimationContext.runAnimationGroup { ctx in
                    ctx.duration = 0.14
                    ctx.timingFunction = CAMediaTimingFunction(controlPoints: 0.25, 1.0, 0.4, 1.0)
                    selectionPill.animator().frame = targetFrame
                }
            } else {
                selectionPill.frame = targetFrame
            }

            for i in 0..<5 {
                slotViews[i].configure(with: shortcuts[i], selected: i == index)
            }
        } else if index >= 5 && index < 10 {
            stripSurface.isHidden = true
            chipSurface.isHidden = false

            let active = shortcuts[index - 5]
            let config = NSImage.SymbolConfiguration(pointSize: 14, weight: .semibold)
            chipIconView.image = NSImage(systemSymbolName: ShortcutSymbols.name(for: active.kind), accessibilityDescription: active.label)?
                .withSymbolConfiguration(config)
            chipLabel.stringValue = active.label
            chipLabel.sizeToFit()

            let textWidth = min(chipLabel.frame.width, 220)
            let chipWidth = 40 + textWidth + 18
            chipSurface.frame = NSRect(
                x: (bounds.width - chipWidth) / 2.0,
                y: 32,
                width: chipWidth,
                height: 42
            )
            chipLabel.frame = NSRect(
                x: 40,
                y: (42 - chipLabel.frame.height) / 2.0,
                width: textWidth,
                height: chipLabel.frame.height
            )
        }
    }
}

final class OverlayController {
    private let panel: NSPanel
    private let contentView: StripContentView
    private var lastIndex = -1
    private var hideGeneration = 0

    init(shortcuts: [Shortcut]) {
        contentView = StripContentView(frame: NSRect(x: 0, y: 0, width: 660, height: 110))
        contentView.shortcuts = shortcuts

        panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 660, height: 110),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.ignoresMouseEvents = true
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle, .transient]
        panel.contentView = contentView
        panel.alphaValue = 0
    }

    func setShortcuts(_ items: [Shortcut]) {
        display(-1)
        contentView.shortcuts = items
    }

    func display(_ index: Int) {
        if index < 0 {
            guard lastIndex != -1 else { return }
            lastIndex = -1
            hideGeneration += 1
            let gen = hideGeneration
            NSAnimationContext.runAnimationGroup({ ctx in
                ctx.duration = 0.12
                ctx.timingFunction = CAMediaTimingFunction(name: .easeIn)
                panel.animator().alphaValue = 0
            }, completionHandler: { [weak self] in
                guard let self, self.hideGeneration == gen, self.lastIndex == -1 else { return }
                self.panel.orderOut(nil)
            })
            return
        }

        hideGeneration += 1
        let wasVisible = panel.isVisible && lastIndex >= 0
        if lastIndex == index && panel.isVisible {
            return
        }

        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first(where: { NSMouseInRect(mouse, $0.frame, false) }) ?? NSScreen.main
        if let screen {
            let visible = screen.visibleFrame
            let width = min(660.0, visible.width - 24.0)
            let height: CGFloat = 110.0
            let originX = visible.midX - width / 2.0
            let originY = visible.minY + 10.0
            panel.setFrame(NSRect(x: originX, y: originY, width: width, height: height), display: true)
            contentView.frame = NSRect(x: 0, y: 0, width: width, height: height)
        }

        let shouldAnimateSlide = wasVisible && lastIndex < 5 && index < 5
        contentView.update(index: index, animateSelection: shouldAnimateSlide)
        lastIndex = index

        if !panel.isVisible {
            panel.alphaValue = 0
            panel.orderFrontRegardless()
        }
        panel.invalidateShadow()
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.14
            ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
            panel.animator().alphaValue = 1
        }
    }
}
