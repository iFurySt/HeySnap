import AppKit
import SwiftUI

/// Shared neutral surfaces and interaction states. Annotation pigments stay independent.
enum SnapUI {
    static let canvas = neutral(255, 33)
    static let sidebar = neutral(249, 24)
    static let surface = neutral(255, 48)
    static let ink = neutral(25, 248)
    static let action = neutral(0, 255)
    static let onAction = neutral(255, 0)
    static let hairline = ink.withAlphaComponent(0.13)
    static let hover = ink.withAlphaComponent(0.06)
    static let selected = ink.withAlphaComponent(0.11)

    private static func neutral(_ light: CGFloat, _ dark: CGFloat) -> NSColor {
        NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            return NSColor(white: (isDark ? dark : light) / 255, alpha: 1)
        }
    }

    // A two-tone edge stays legible over both light and dark capture content.
    static func drawSelection(_ rect: CGRect, scale: CGFloat = 1) {
        let border = NSBezierPath(rect: rect)
        NSColor.black.withAlphaComponent(0.6).setStroke()
        border.lineWidth = 2.5 * scale
        border.stroke()
        NSColor.white.setStroke()
        border.lineWidth = 1.25 * scale
        border.stroke()
    }

    static func drawSurface(_ rect: CGRect, radius: CGFloat, shadow: Bool = true) {
        let path = NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)
        NSGraphicsContext.saveGraphicsState()
        if shadow {
            let drop = NSShadow()
            drop.shadowColor = NSColor.black.withAlphaComponent(0.16)
            drop.shadowBlurRadius = 10
            drop.shadowOffset = CGSize(width: 0, height: -3)
            drop.set()
        }
        surface.setFill()
        path.fill()
        NSGraphicsContext.restoreGraphicsState()
        hairline.setStroke()
        path.lineWidth = 0.75
        path.stroke()
    }
}

/// Native templates from Resources/Icons. See docs/SUPPLY_CHAIN_SECURITY.md for provenance.
enum SnapIcon: String, CaseIterable {
    case rectangle = "Rectangle", oval = "EmptyCircle", arrow = "Arrow", line = "Line", text = "Type"
    case mosaic = "Mosaic", highlight = "Highlight", scrolling = "Scroll", pin = "Pin"
    case ocr = "ImageToText", editor = "ComposeEditSquare", save = "Download", cancel = "X", done = "CheckLg"
    case select = "Cursor", copy = "Copy", crop = "Crop", undo = "ArrowCurvedLeft", redo = "ArrowCurvedRight"
    case down = "ArrowDown", pause = "Pause", clear = "XCircleFilled", chevron = "ChevronDown"
    case settings = "SettingsCog", keyboard = "Keyboard", info = "InfoCircle", folder = "Folder"
    case desktop = "Desktop", permissions = "ShieldCheck", updates = "Regenerate"
    case granted = "CheckCircle", required = "ExclamationMarkCircle"

    @MainActor private static var cache: [SnapIcon: NSImage] = [:]

    @MainActor var image: NSImage {
        if let cached = Self.cache[self] { return cached }
        guard let url = Bundle.main.url(forResource: rawValue, withExtension: "svg", subdirectory: "Icons"),
              let image = NSImage(contentsOf: url) else {
            assertionFailure("Missing icon \(rawValue)")
            return NSImage(systemSymbolName: "questionmark.circle", accessibilityDescription: rawValue)!
        }
        image.isTemplate = true
        Self.cache[self] = image
        return image
    }

    @MainActor func view(size: CGFloat = 18) -> some View {
        Image(nsImage: image).renderingMode(.template).resizable().frame(width: size, height: size)
    }

    @MainActor func draw(in rect: CGRect, size: CGFloat = 20, color: NSColor = SnapUI.ink) {
        image.drawTemplate(centeredIn: rect, size: CGSize(width: size, height: size), color: color)
    }
}

extension NSImage {
    func drawTemplate(centeredIn rect: CGRect, size: CGSize, color: NSColor) {
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        let target = CGRect(x: rect.midX - size.width / 2, y: rect.midY - size.height / 2,
                            width: size.width, height: size.height)
        // Isolate source-in from the frozen screenshot underneath the icon.
        context.saveGState()
        context.clip(to: target)
        context.beginTransparencyLayer(auxiliaryInfo: nil)
        draw(in: target, from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
        color.setFill()
        target.fill(using: .sourceIn)
        context.endTransparencyLayer()
        context.restoreGState()
    }
}
