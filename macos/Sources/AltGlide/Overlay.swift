import AppKit
import QuartzCore

// Shared SF Symbol mapping so the overlay and shortcut editor stay visually unified.
enum ShortcutSymbols {
    static func name(for kind: ShortcutKind) -> String {
        switch kind {
        case .empty: return "plus"
        case .folder: return "folder"
        case .web: return "globe"
        case .mute: return "speaker.slash.fill"
        case .playPause: return "playpause.fill"
        case .app: return "square.grid.2x2"
        }
    }
}

private final class GlassPillView: NSVisualEffectView {
    let rimLayer = CAGradientLayer()
    let rimMask = CAShapeLayer()
    let tintLayer = CALayer()
    private let cornerRadiusValue: CGFloat

    init(frame: NSRect, cornerRadius: CGFloat) {
        self.cornerRadiusValue = cornerRadius
        super.init(frame: frame)
        material = .hudWindow
        blendingMode = .behindWindow
        state = .active
        wantsLayer = true
        layer?.cornerRadius = cornerRadius
        layer?.cornerCurve = .continuous
        layer?.masksToBounds = true

        // Subtle cool-neutral glass tint for legibility over both bright and dark wallpapers.
        appearance = NSAppearance(named: .darkAqua)
        tintLayer.backgroundColor = NSColor(srgbRed: 0.08, green: 0.08, blue: 0.09, alpha: 0.49).cgColor
        layer?.addSublayer(tintLayer)

        // Delicate specular rim highlight (brighter along top edge, receding at bottom).
        rimLayer.colors = [
            NSColor.white.withAlphaComponent(0.36).cgColor,
            NSColor.white.withAlphaComponent(0.14).cgColor,
            NSColor.white.withAlphaComponent(0.08).cgColor
        ]
        rimLayer.locations = [0.0, 0.45, 1.0]
        rimLayer.startPoint = CGPoint(x: 0.5, y: 1.0)
        rimLayer.endPoint = CGPoint(x: 0.5, y: 0.0)
        rimMask.fillColor = NSColor.clear.cgColor
        rimMask.strokeColor = NSColor.white.cgColor
        rimMask.lineWidth = 1.5
        rimLayer.mask = rimMask
        layer?.addSublayer(rimLayer)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layout() {
        super.layout()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        tintLayer.frame = bounds
        rimLayer.frame = bounds
        let inset = bounds.insetBy(dx: 0.75, dy: 0.75)
        rimMask.path = CGPath(
            roundedRect: inset,
            cornerWidth: max(0, cornerRadiusValue - 0.75),
            cornerHeight: max(0, cornerRadiusValue - 0.75),
            transform: nil
        )
        CATransaction.commit()
    }
}

private final class StripSlotView: NSView {
    let iconView = NSImageView()
    let titleLabel = NSTextField(labelWithString: "")

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true

        iconView.imageScaling = .scaleProportionallyUpOrDown
        iconView.contentTintColor = .white
        iconView.translatesAutoresizingMaskIntoConstraints = false

        titleLabel.font = NSFont.systemFont(ofSize: 12, weight: .medium)
        titleLabel.textColor = NSColor.white.withAlphaComponent(0.92)
        titleLabel.alignment = .center
        titleLabel.lineBreakMode = .byTruncatingTail
        titleLabel.maximumNumberOfLines = 1
        titleLabel.translatesAutoresizingMaskIntoConstraints = false

        addSubview(iconView)
        addSubview(titleLabel)

        NSLayoutConstraint.activate([
            iconView.centerXAnchor.constraint(equalTo: centerXAnchor),
            iconView.topAnchor.constraint(equalTo: topAnchor, constant: 14),
            iconView.widthAnchor.constraint(equalToConstant: 24),
            iconView.heightAnchor.constraint(equalToConstant: 22),

            titleLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
            titleLabel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8),
            titleLabel.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -11)
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(with shortcut: Shortcut, selected: Bool) {
        iconView.contentTintColor = selected ? .black : .white
        titleLabel.textColor = selected ? .black : .white
        iconView.isHidden = !shortcut.isAssigned
        titleLabel.isHidden = !shortcut.isAssigned
        layer?.cornerRadius = 16
        layer?.backgroundColor = shortcut.isAssigned ? nil : NSColor.white.withAlphaComponent(0.055).cgColor
        let weight: NSFont.Weight = selected ? .semibold : .regular
        let config = NSImage.SymbolConfiguration(pointSize: 19, weight: weight)
        iconView.image = NSImage(systemSymbolName: ShortcutSymbols.name(for: shortcut.kind), accessibilityDescription: shortcut.label)?
            .withSymbolConfiguration(config)
        titleLabel.stringValue = shortcut.label

        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.14
            ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
            iconView.animator().alphaValue = selected ? 1.0 : 0.78
            titleLabel.animator().alphaValue = selected ? 1.0 : 0.74
        }
        titleLabel.font = NSFont.systemFont(ofSize: 12, weight: selected ? .semibold : .medium)
    }
}

private final class StripContentView: NSView {
    private let pillWidth: CGFloat = 620
    private let pillHeight: CGFloat = 82
    private let slotPadding: CGFloat = 7
    private let slotSpacing: CGFloat = 4

    private let stripGlass: GlassPillView
    private let selectionCapsule = NSView()
    private let selectionRim = CAGradientLayer()
    private let selectionMask = CAShapeLayer()
    private var slotViews: [StripSlotView] = []

    private let chipGlass: GlassPillView
    private let chipIconWell = NSView()
    private let chipIconView = NSImageView()
    private let chipLabel = NSTextField(labelWithString: "")

    var shortcuts: [Shortcut] = Shortcut.defaults() {
        didSet { refreshLabels() }
    }

    override init(frame: NSRect) {
        stripGlass = GlassPillView(
            frame: NSRect(x: 40, y: 20, width: 620, height: 82),
            cornerRadius: 24
        )
        chipGlass = GlassPillView(
            frame: NSRect(x: 240, y: 34, width: 220, height: 50),
            cornerRadius: 25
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
        // Outer soft ambient shadow (applied on a container layer via panel shadow or view shadow).
        stripGlass.frame = NSRect(x: (bounds.width - pillWidth) / 2.0, y: 20, width: pillWidth, height: pillHeight)
        stripGlass.shadow = makeSoftShadow(radius: 22, opacity: 0.34, yOffset: -8)

        // Sliding Liquid Glass highlight capsule behind the active slot.
        selectionCapsule.wantsLayer = true
        selectionCapsule.frame = slotFrame(for: 0)
        selectionCapsule.layer?.cornerRadius = 17
        selectionCapsule.layer?.cornerCurve = .continuous
        selectionCapsule.layer?.backgroundColor = NSColor.white.withAlphaComponent(0.94).cgColor

        selectionRim.colors = [
            NSColor.white.withAlphaComponent(0.55).cgColor,
            NSColor.white.withAlphaComponent(0.18).cgColor
        ]
        selectionRim.startPoint = CGPoint(x: 0.5, y: 1.0)
        selectionRim.endPoint = CGPoint(x: 0.5, y: 0.0)
        selectionMask.fillColor = NSColor.clear.cgColor
        selectionMask.strokeColor = NSColor.white.cgColor
        selectionMask.lineWidth = 1.25
        selectionRim.mask = selectionMask
        selectionCapsule.layer?.addSublayer(selectionRim)
        updateSelectionRim()

        stripGlass.addSubview(selectionCapsule)

        for i in 0..<5 {
            let slotView = StripSlotView(frame: slotFrame(for: i))
            stripGlass.addSubview(slotView)
            slotViews.append(slotView)
        }

        addSubview(stripGlass)
        refreshLabels()
    }

    private func buildChip() {
        chipGlass.isHidden = true
        chipGlass.shadow = makeSoftShadow(radius: 18, opacity: 0.32, yOffset: -6)

        chipIconWell.wantsLayer = true
        chipIconWell.layer?.cornerRadius = 17
        chipIconWell.layer?.backgroundColor = NSColor.white.withAlphaComponent(0.94).cgColor
        chipIconWell.frame = NSRect(x: 8, y: 8, width: 34, height: 34)

        chipIconView.imageScaling = .scaleProportionallyUpOrDown
        chipIconView.contentTintColor = .black
        chipIconView.frame = NSRect(x: 8, y: 8, width: 18, height: 18)
        chipIconWell.addSubview(chipIconView)

        chipLabel.font = NSFont.systemFont(ofSize: 13.5, weight: .semibold)
        chipLabel.textColor = .white
        chipLabel.lineBreakMode = .byTruncatingTail

        chipGlass.addSubview(chipIconWell)
        chipGlass.addSubview(chipLabel)
        addSubview(chipGlass)
    }

    private func makeSoftShadow(radius: CGFloat, opacity: Float, yOffset: CGFloat) -> NSShadow {
        let shadow = NSShadow()
        shadow.shadowColor = NSColor.black.withAlphaComponent(CGFloat(opacity))
        shadow.shadowBlurRadius = radius
        shadow.shadowOffset = NSSize(width: 0, height: yOffset)
        return shadow
    }

    private func updateSelectionRim() {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        selectionRim.frame = selectionCapsule.bounds
        let inset = selectionCapsule.bounds.insetBy(dx: 0.65, dy: 0.65)
        selectionMask.path = CGPath(roundedRect: inset, cornerWidth: 16.35, cornerHeight: 16.35, transform: nil)
        CATransaction.commit()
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
            stripGlass.isHidden = false
            chipGlass.isHidden = true

            stripGlass.frame.origin.x = (bounds.width - pillWidth) / 2.0
            selectionCapsule.isHidden = !shortcuts[index].isAssigned
            let targetFrame = slotFrame(for: index)

            if animateSelection {
                NSAnimationContext.runAnimationGroup { ctx in
                    ctx.duration = 0.16
                    ctx.timingFunction = CAMediaTimingFunction(controlPoints: 0.22, 1.0, 0.36, 1.0)
                    selectionCapsule.animator().frame = targetFrame
                }
            } else {
                selectionCapsule.frame = targetFrame
            }
            updateSelectionRim()

            for i in 0..<5 {
                slotViews[i].configure(with: shortcuts[i], selected: i == index)
            }
        } else if index >= 5 && index < 10 {
            stripGlass.isHidden = true
            chipGlass.isHidden = false

            let active = shortcuts[index - 5]
            let config = NSImage.SymbolConfiguration(pointSize: 15, weight: .semibold)
            chipIconView.image = NSImage(systemSymbolName: ShortcutSymbols.name(for: active.kind), accessibilityDescription: active.label)?
                .withSymbolConfiguration(config)
            chipLabel.stringValue = active.label
            chipLabel.sizeToFit()

            let textWidth = min(chipLabel.frame.width, 220)
            let chipWidth = 52 + textWidth + 20
            chipGlass.frame = NSRect(
                x: (bounds.width - chipWidth) / 2.0,
                y: 34,
                width: chipWidth,
                height: 50
            )
            chipLabel.frame = NSRect(
                x: 50,
                y: (50 - chipLabel.frame.height) / 2.0,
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
        contentView = StripContentView(frame: NSRect(x: 0, y: 0, width: 700, height: 122))
        contentView.shortcuts = shortcuts

        panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 700, height: 122),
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
        panel.contentView = contentView
        panel.alphaValue = 0
    }

    func setShortcuts(_ items: [Shortcut]) {
        display(-1)
        contentView.shortcuts = items
    }

    func display(_ index: Int) {
        if index < 0 || ((5..<10).contains(index) && !contentView.shortcuts[index - 5].isAssigned) {
            guard lastIndex != -1 else { return }
            lastIndex = -1
            hideGeneration += 1
            let gen = hideGeneration
            NSAnimationContext.runAnimationGroup({ ctx in
                ctx.duration = 0.14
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
            let width = min(700.0, visible.width - 24.0)
            let height: CGFloat = 122.0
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
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.16
            ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
            panel.animator().alphaValue = 1
        }
    }
}
