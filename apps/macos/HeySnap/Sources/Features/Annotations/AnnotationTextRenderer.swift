import AppKit

enum AnnotationTextRenderer {
    // Keep the glyph origin fixed when switching between plain and filled text.
    private static let horizontalInset: CGFloat = 8
    private static let verticalInset: CGFloat = 4
    private static let cornerRadius: CGFloat = 6

    static func font(size: CGFloat, scale: CGFloat = 1) -> NSFont {
        let points = max(8, size) * scale
        return NSFont(name: "PingFangSC-Regular", size: points) ?? NSFont.systemFont(ofSize: points, weight: .regular)
    }

    static func lineHeight(for font: NSFont) -> CGFloat { ceil(font.ascender - font.descender + font.leading) }

    static func paragraph() -> NSParagraphStyle {
        let style = NSMutableParagraphStyle()
        style.alignment = .left
        return style
    }

    static func boxSize(for text: String, fontSize: CGFloat, scale: CGFloat = 1) -> CGSize {
        let font = font(size: fontSize, scale: scale)
        // Measure explicit lines independently: neither the image nor a dragged box
        // supplies a wrap width. Keep trailing spaces and a newly inserted blank line.
        let lines = text.components(separatedBy: "\n")
        let width = lines.map { ($0 as NSString).size(withAttributes: [.font: font]).width }.max() ?? 0
        let layoutText = text.isEmpty || text.hasSuffix("\n") ? text + " " : text
        let measured = layoutText.boundingRect(
            with: CGSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading], attributes: [.font: font, .paragraphStyle: paragraph()]).size
        return CGSize(width: max(1 * scale, ceil(width)) + 2 * horizontalInset * scale,
                      height: max(lineHeight(for: font), ceil(measured.height)) + 2 * verticalInset * scale)
    }

    static func fittedRect(from start: CGPoint, to end: CGPoint, text: String, fontSize: CGFloat, within bounds: CGRect, scale: CGFloat = 1, isFlipped: Bool = true) -> CGRect {
        let raw = AnnotationShapeGeometry.normalized(from: start, to: end)
        let dragged = raw.width >= 4 * scale || raw.height >= 4 * scale
        let anchor = dragged ? CGPoint(x: raw.minX, y: isFlipped ? raw.minY : raw.maxY) : start
        let size = boxSize(for: text, fontSize: fontSize, scale: scale)
        if dragged {
            return CGRect(x: anchor.x, y: isFlipped ? anchor.y : anchor.y - size.height, width: size.width, height: size.height)
        }
        // A click places the insertion point, not the padded box's corner.
        // Align the first line's caret center to the click in either coordinate system.
        let caretCenterFromTop = verticalInset * scale + lineHeight(for: font(size: fontSize, scale: scale)) / 2
        return CGRect(x: start.x - horizontalInset * scale,
                      y: isFlipped ? start.y - caretCenterFromTop : start.y + caretCenterFromTop - size.height,
                      width: size.width, height: size.height)
    }

    static func autosizedRect(_ old: CGRect, text: String, fontSize: CGFloat, within bounds: CGRect, scale: CGFloat = 1, isFlipped: Bool = true) -> CGRect {
        let size = boxSize(for: text, fontSize: fontSize, scale: scale)
        return CGRect(x: old.minX, y: isFlipped ? old.minY : old.maxY - size.height, width: size.width, height: size.height)
    }

    static func style(filled: Bool, color: NSColor, fillColor: NSColor) -> (color: NSColor, fill: NSColor) {
        let base = fillColor.alphaComponent > 0 ? fillColor : color
        return filled ? (.white, base) : (base, .clear)
    }

    static func draw(_ text: String, in rect: CGRect, color: NSColor, fontSize: CGFloat, fillColor: NSColor = .clear, selected: Bool = false, scale: CGFloat = 1, magnification: CGFloat = 1) {
        if fillColor.alphaComponent > 0 {
            fillColor.setFill()
            NSBezierPath(roundedRect: rect, xRadius: cornerRadius * scale, yRadius: cornerRadius * scale).fill()
        }
        if selected {
            let gap = 4 / magnification
            let ring = NSBezierPath(roundedRect: rect.insetBy(dx: -gap, dy: -gap), xRadius: cornerRadius * scale + gap, yRadius: cornerRadius * scale + gap)
            NSColor.controlAccentColor.setStroke()
            ring.lineWidth = 1.8 / magnification
            ring.stroke()
        }
        guard !text.isEmpty else { return }
        let font = font(size: fontSize, scale: scale)
        let height = boxSize(for: text, fontSize: fontSize, scale: scale).height - 2 * verticalInset * scale
        let content = CGRect(x: rect.minX + horizontalInset * scale, y: rect.midY - height / 2,
                             width: max(1, rect.width - 2 * horizontalInset * scale), height: height)
        text.draw(in: content, withAttributes: [.font: font, .foregroundColor: color, .paragraphStyle: paragraph()])
    }

    static func configure(_ editor: AnnotationInlineTextView, color: NSColor, fillColor: NSColor, fontSize: CGFloat, scale: CGFloat = 1, magnification: CGFloat = 1) {
        let font = font(size: fontSize, scale: scale)
        let attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color, .paragraphStyle: paragraph()]
        editor.minSize = .zero
        editor.maxSize = CGSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        editor.isHorizontallyResizable = false
        editor.isVerticallyResizable = false
        editor.font = font
        editor.alignment = .left
        editor.textColor = color
        editor.insertionPointColor = color
        editor.customCaretColor = color
        editor.typingAttributes = attributes
        editor.textStorage?.setAttributes(attributes, range: NSRange(location: 0, length: (editor.string as NSString).length))
        editor.textContainerInset = CGSize(width: horizontalInset * scale, height: verticalInset * scale)
        editor.textContainer?.lineFragmentPadding = 0
        editor.textContainer?.widthTracksTextView = false
        editor.textContainer?.heightTracksTextView = false
        editor.textContainer?.containerSize = CGSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        editor.wantsLayer = true
        editor.layer?.cornerRadius = cornerRadius * scale
        editor.layer?.borderWidth = 0
        editor.layer?.backgroundColor = fillColor.cgColor
        updateSelectionRing(editor, scale: scale, magnification: magnification)
    }

    static func updateSelectionRing(_ editor: AnnotationInlineTextView, scale: CGFloat = 1, magnification: CGFloat = 1) {
        let gap = 4 / magnification, width = 1.8 / magnification
        let frame = editor.bounds.insetBy(dx: -gap - width, dy: -gap - width)
        let ringRect = CGRect(x: width, y: width, width: max(1, frame.width - width * 2), height: max(1, frame.height - width * 2))
        editor.layer?.masksToBounds = false
        let ring = editor.selectionRingLayer
        ring.frame = frame
        ring.path = CGPath(roundedRect: ringRect, cornerWidth: cornerRadius * scale + gap, cornerHeight: cornerRadius * scale + gap, transform: nil)
        ring.fillColor = NSColor.clear.cgColor
        ring.strokeColor = NSColor.controlAccentColor.cgColor
        ring.lineWidth = width
        if ring.superlayer == nil { editor.layer?.addSublayer(ring) }
    }
}
