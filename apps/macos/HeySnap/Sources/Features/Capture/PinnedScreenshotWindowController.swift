import AppKit
import Carbon

final class PinnedScreenshotWindowController: NSWindowController, NSWindowDelegate {
    var onClose: ((PinnedScreenshotWindowController) -> Void)?

    init(image: CGImage, screenRect: CGRect) {
        let imageSize = PinnedScreenshotView.windowSize(forImageSize: CGSize(width: image.width, height: image.height))
        let view = PinnedScreenshotView(image: image)
        let window = PinnedScreenshotWindow(
            contentRect: CGRect(origin: .zero, size: imageSize),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        window.contentView = view
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = true
        window.level = .floating
        window.hidesOnDeactivate = false
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        let frame = CGRect(
            x: screenRect.minX - PinnedScreenshotView.chromeOutset,
            y: screenRect.minY,
            width: screenRect.width + PinnedScreenshotView.chromeOutset * 2,
            height: screenRect.height + PinnedScreenshotView.chromeOutset
        )
        window.setFrame(frame, display: true)
        super.init(window: window)
        window.delegate = self
        view.onClose = { [weak self] in
            self?.close()
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func present() {
        window?.makeKeyAndOrderFront(nil)
    }

    func windowWillClose(_ notification: Notification) {
        onClose?(self)
    }
}

private final class PinnedScreenshotWindow: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

private final class PinnedScreenshotView: NSView {
    static let chromeOutset: CGFloat = 14

    static func windowSize(forImageSize imageSize: CGSize) -> CGSize {
        CGSize(width: imageSize.width + chromeOutset * 2, height: imageSize.height + chromeOutset)
    }

    private let image: CGImage
    private let aspectRatio: CGFloat
    var onClose: (() -> Void)?
    private var dragStartLocation: CGPoint?
    private var dragStartFrame: CGRect?
    private var isMovingWindow = false
    private var isHoveringWindow = false {
        didSet {
            if oldValue != isHoveringWindow {
                needsDisplay = true
            }
        }
    }
    private var isHoveringClose = false {
        didSet {
            if oldValue != isHoveringClose {
                needsDisplay = true
            }
        }
    }

    init(image: CGImage) {
        self.image = image
        self.aspectRatio = max(1, CGFloat(image.width)) / max(1, CGFloat(image.height))
        let size = Self.windowSize(forImageSize: CGSize(width: image.width, height: image.height))
        super.init(frame: CGRect(origin: .zero, size: size))
        wantsLayer = true
        autoresizingMask = [.width, .height]
        addTrackingArea(NSTrackingArea(
            rect: bounds,
            options: [.activeAlways, .mouseMoved, .mouseEnteredAndExited, .inVisibleRect],
            owner: self,
            userInfo: nil
        ))
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var acceptsFirstResponder: Bool { true }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        window?.makeFirstResponder(self)
    }

    override func resetCursorRects() {
        super.resetCursorRects()
        addCursorRect(imageRect, cursor: .editorMove)
        addCursorRect(closeButtonRect, cursor: .pointingHand)
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        context.draw(image, in: imageRect)
        drawPinnedBorder()
        if isHoveringWindow {
            drawCloseButton()
        }
    }

    override func mouseEntered(with event: NSEvent) {
        isHoveringWindow = true
    }

    override func mouseMoved(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        isHoveringWindow = true
        isHoveringClose = closeButtonRect.contains(point)
        if isHoveringClose {
            NSCursor.pointingHand.set()
        } else {
            NSCursor.editorMove.set()
        }
    }

    override func mouseExited(with event: NSEvent) {
        isHoveringWindow = false
        isHoveringClose = false
    }

    override func mouseDown(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        if closeButtonRect.contains(point) {
            onClose?()
            return
        }
        guard imageRect.contains(point) else { return }
        dragStartLocation = NSEvent.mouseLocation
        dragStartFrame = window?.frame
        isMovingWindow = true
    }

    override func mouseDragged(with event: NSEvent) {
        guard isMovingWindow,
              let dragStartLocation,
              let dragStartFrame,
              let window else { return }
        let location = NSEvent.mouseLocation
        let dx = location.x - dragStartLocation.x
        let dy = location.y - dragStartLocation.y
        window.setFrame(dragStartFrame.offsetBy(dx: dx, dy: dy), display: true)
    }

    override func mouseUp(with event: NSEvent) {
        isMovingWindow = false
        dragStartLocation = nil
        dragStartFrame = nil
        let point = convert(event.locationInWindow, from: nil)
        isHoveringWindow = bounds.contains(point)
        isHoveringClose = closeButtonRect.contains(point)
    }

    override func scrollWheel(with event: NSEvent) {
        let delta = event.scrollingDeltaY != 0 ? event.scrollingDeltaY : -event.scrollingDeltaX
        guard delta != 0 else { return }
        let factor = min(max(1 + delta * 0.012, 0.85), 1.18)
        resizeWindow(by: factor)
    }

    override func magnify(with event: NSEvent) {
        resizeWindow(by: min(max(1 + event.magnification, 0.8), 1.25))
    }

    override func keyDown(with event: NSEvent) {
        if event.keyCode == kVK_Escape {
            onClose?()
            return
        }
        if event.keyCode == kVK_ANSI_W && event.modifierFlags.intersection(.deviceIndependentFlagsMask).contains(.command) {
            onClose?()
            return
        }
        super.keyDown(with: event)
    }

    private var closeButtonRect: CGRect {
        CGRect(x: imageRect.maxX - 22, y: imageRect.maxY - 22, width: 28, height: 28)
    }

    private var imageRect: CGRect {
        CGRect(
            x: bounds.minX + Self.chromeOutset,
            y: bounds.minY,
            width: max(1, bounds.width - Self.chromeOutset * 2),
            height: max(1, bounds.height - Self.chromeOutset)
        )
    }

    private func drawPinnedBorder() {
        let border = NSBezierPath(rect: imageRect.insetBy(dx: 0.5, dy: 0.5))
        NSColor.white.withAlphaComponent(0.72).setStroke()
        border.lineWidth = 0.6
        border.stroke()
    }

    private func drawCloseButton() {
        let rect = closeButtonRect
        let path = NSBezierPath(ovalIn: rect)
        if isHoveringClose {
            NSColor.systemRed.setFill()
        } else {
            NSColor.windowBackgroundColor.withAlphaComponent(0.92).setFill()
        }
        path.fill()
        (isHoveringClose ? NSColor.systemRed : NSColor.separatorColor.withAlphaComponent(0.55)).setStroke()
        path.lineWidth = 1
        path.stroke()

        let markInset: CGFloat = 8.5
        let mark = NSBezierPath()
        mark.move(to: CGPoint(x: rect.minX + markInset, y: rect.minY + markInset))
        mark.line(to: CGPoint(x: rect.maxX - markInset, y: rect.maxY - markInset))
        mark.move(to: CGPoint(x: rect.maxX - markInset, y: rect.minY + markInset))
        mark.line(to: CGPoint(x: rect.minX + markInset, y: rect.maxY - markInset))
        mark.lineWidth = 1.8
        (isHoveringClose ? NSColor.white : NSColor.labelColor).setStroke()
        mark.stroke()
    }

    private func resizeWindow(by factor: CGFloat) {
        guard let window else { return }
        let frame = window.frame
        let minWidth: CGFloat = 120
        let maxWidth = (window.screen?.visibleFrame.width ?? 1600) * 0.92
        let imageWidth = frame.width - Self.chromeOutset * 2
        let width = min(max(imageWidth * factor, minWidth), maxWidth)
        let height = width / aspectRatio
        let windowWidth = width + Self.chromeOutset * 2
        let windowHeight = height + Self.chromeOutset
        let newFrame = CGRect(
            x: frame.midX - windowWidth / 2,
            y: frame.midY - windowHeight / 2,
            width: windowWidth,
            height: windowHeight
        )
        window.setFrame(newFrame, display: true)
    }
}
