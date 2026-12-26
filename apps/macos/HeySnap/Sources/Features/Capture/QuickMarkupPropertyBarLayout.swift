import AppKit

struct QuickMarkupPropertyBarLayout {
    static let fontSizes: [CGFloat] = [12, 14, 16, 20, 28]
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

    private static let styleWidth: CGFloat = 38

    static var textBarSize: CGSize {
        let sizes = Self(sizeCount: fontSizes.count).size
        return CGSize(width: sizes.width + 12 + styleWidth * 2, height: sizes.height)
    }

    static func textStyleRect(filled: Bool, in bar: CGRect) -> CGRect {
        let x = bar.maxX - 6 - styleWidth * (filled ? 1 : 2)
        return CGRect(x: x, y: bar.midY - 15, width: styleWidth, height: 30)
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
