import AppKit

struct QuickMarkupPropertyBarLayout {
    static let fontSizes: [CGFloat] = [12, 16, 20, 28]
    static let swatches: [NSColor] = [AnnotationDefaults.color, .systemYellow, .systemGreen, .systemBlue, .black, .systemGray, .white]
    let sizeCount: Int

    static func swatchCenter(at index: Int, in bar: CGRect) -> CGPoint {
        CGPoint(x: bar.minX + 18 + CGFloat(index) * 26, y: bar.midY)
    }

    static func swatchIndex(at point: CGPoint, in bar: CGRect) -> Int? {
        swatches.indices.first { index in
            let center = swatchCenter(at: index, in: bar)
            return abs(point.x - center.x) < 13 && abs(point.y - center.y) < 14
        }
    }

    static func shapeRect(at index: Int, in bar: CGRect) -> CGRect {
        CGRect(x: bar.minX + 10 + CGFloat(index) * 36, y: bar.minY + 6, width: 30, height: bar.height - 12)
    }

    var size: CGSize {
        CGSize(width: 198 + CGFloat(sizeCount) * 32 - 4 + 8, height: 42)
    }

    func itemRect(at index: Int, in bar: CGRect) -> CGRect {
        CGRect(x: bar.minX + 198 + CGFloat(index) * 32, y: bar.minY + 6, width: 28, height: bar.height - 12)
    }

    static func textControls(in bar: CGRect) -> CGRect {
        CGRect(x: bar.minX, y: bar.maxY - 42, width: bar.width, height: 42)
    }

    static func textStyleGroup(in bar: CGRect) -> CGRect {
        CGRect(x: bar.minX + 8, y: bar.minY + 5, width: bar.width - 16, height: 28)
    }

    static func textStyleRect(filled: Bool, in bar: CGRect) -> CGRect {
        let group = textStyleGroup(in: bar)
        return CGRect(x: group.minX + (filled ? group.width / 2 : 0), y: group.minY,
                      width: group.width / 2, height: group.height)
    }

    static func textStyle(at point: CGPoint, in bar: CGRect) -> Bool? {
        if textStyleRect(filled: false, in: bar).contains(point) { return false }
        if textStyleRect(filled: true, in: bar).contains(point) { return true }
        return nil
    }

    func sizeIndex(at point: CGPoint, in bar: CGRect) -> Int? {
        (0..<sizeCount).first { itemRect(at: $0, in: bar).contains(point) }
    }
}

enum QuickMarkupPropertyBarIcons {
    static func colorCheckmark(centeredAt center: CGPoint) -> NSBezierPath {
        let check = NSBezierPath()
        check.move(to: CGPoint(x: center.x - 3.3, y: center.y))
        check.line(to: CGPoint(x: center.x - 0.9, y: center.y - 2.4))
        check.line(to: CGPoint(x: center.x + 3.3, y: center.y + 2.4))
        check.lineCapStyle = .round
        check.lineJoinStyle = .round
        check.lineWidth = 1.5
        return check
    }
}

/// A single segmented control, using the same geometry for drawing and hit testing.
enum QuickMarkupTextStyleRenderer {
    static func draw(in bar: CGRect, filled: Bool, hovering: Bool? = nil) {
        let group = QuickMarkupPropertyBarLayout.textStyleGroup(in: bar)
        NSColor.labelColor.withAlphaComponent(0.07).setFill()
        NSBezierPath(roundedRect: group, xRadius: 8, yRadius: 8).fill()
        for (value, label) in [(false, "Normal"), (true, "Filled")] {
            let cell = QuickMarkupPropertyBarLayout.textStyleRect(filled: value, in: bar)
            let selected = filled == value
            let pill = NSBezierPath(roundedRect: cell.insetBy(dx: 2, dy: 2), xRadius: 6, yRadius: 6)
            if selected {
                NSGraphicsContext.saveGraphicsState()
                let shadow = NSShadow()
                shadow.shadowColor = NSColor.black.withAlphaComponent(0.12)
                shadow.shadowBlurRadius = 2
                shadow.shadowOffset = CGSize(width: 0, height: -1)
                shadow.set()
                NSColor.controlBackgroundColor.setFill()
                pill.fill()
                NSGraphicsContext.restoreGraphicsState()
                NSColor.separatorColor.withAlphaComponent(0.3).setStroke()
                pill.lineWidth = 0.5
                pill.stroke()
            } else if hovering == value {
                NSColor.labelColor.withAlphaComponent(0.05).setFill()
                pill.fill()
            }
            let color: NSColor = selected || hovering == value ? .labelColor : .secondaryLabelColor
            let attributes: [NSAttributedString.Key: Any] = [
                .font: NSFont.systemFont(ofSize: 12, weight: selected ? .semibold : .medium),
                .foregroundColor: color
            ]
            let labelSize = (label as NSString).size(withAttributes: attributes)
            let icon = CGRect(x: cell.midX - (16 + 7 + labelSize.width) / 2, y: cell.midY - 8, width: 16, height: 16)
            if value {
                color.setFill()
                NSBezierPath(roundedRect: icon, xRadius: 3, yRadius: 3).fill()
            }
            let glyphAttributes: [NSAttributedString.Key: Any] = [
                .font: NSFont.systemFont(ofSize: 11, weight: .semibold),
                .foregroundColor: value ? NSColor.controlBackgroundColor : color
            ]
            let glyphSize = ("T" as NSString).size(withAttributes: glyphAttributes)
            ("T" as NSString).draw(at: CGPoint(x: icon.midX - glyphSize.width / 2, y: icon.midY - glyphSize.height / 2), withAttributes: glyphAttributes)
            (label as NSString).draw(at: CGPoint(x: icon.maxX + 7, y: cell.midY - labelSize.height / 2), withAttributes: attributes)
        }
    }
}
