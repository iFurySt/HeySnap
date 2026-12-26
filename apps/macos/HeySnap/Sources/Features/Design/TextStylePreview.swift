import AppKit

/// The same plain and reversed type samples in the editor and capture overlay.
@MainActor
enum TextStylePreview {
    static let plain = makeImage(filled: false)
    static let filled = makeImage(filled: true)

    private static func makeImage(filled: Bool) -> NSImage {
        let image = NSImage(size: CGSize(width: 26, height: 20), flipped: false) { rect in
            let sample = "Aa" as NSString
            let attributes: [NSAttributedString.Key: Any] = [
                .font: NSFont.systemFont(ofSize: 13, weight: .semibold),
                .foregroundColor: NSColor.black
            ]
            let size = sample.size(withAttributes: attributes)
            guard let context = NSGraphicsContext.current?.cgContext else { return false }
            context.saveGState()
            context.beginTransparencyLayer(auxiliaryInfo: nil)
            if filled {
                NSColor.black.setFill()
                NSBezierPath(roundedRect: rect, xRadius: 5, yRadius: 5).fill()
                context.setBlendMode(.destinationOut)
            }
            sample.draw(at: CGPoint(x: rect.midX - size.width / 2, y: rect.midY - size.height / 2),
                        withAttributes: attributes)
            context.endTransparencyLayer()
            context.restoreGState()
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = filled ? "Text with background" : "Plain text"
        return image
    }
}
