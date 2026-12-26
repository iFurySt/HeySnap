import AppKit

@main
struct BasicAnnotationTests {
    static func main() throws {
        let bounds = CGRect(x: 0, y: 0, width: 640, height: 480)
        let rect = CGRect(x: 70, y: 100, width: 200, height: 120)
        for kind in [AnnotationShapeKind.rectangle, .oval] {
            precondition(!AnnotationShapeGeometry.hitStroke(at: CGPoint(x: rect.midX, y: rect.midY), kind: kind, rect: rect, width: 5), "Hollow interiors must not grab the shape")
            precondition(AnnotationShapeGeometry.hitStroke(at: CGPoint(x: rect.maxX, y: rect.midY), kind: kind, rect: rect, width: 5))
        }
        let flippedRect = mirror(rect, within: bounds)
        for handle in AnnotationShapeHandle.allCases {
            let topDown = handle.point(in: rect)
            let bottomUp = handle.point(in: flippedRect, flipped: false)
            precondition(near(topDown, mirror(bottomUp, within: bounds)), "Visual handles must agree across coordinate systems")
            let target = CGPoint(x: topDown.x + 25, y: topDown.y + 17)
            for constrained in [false, true] {
                let editorRect = AnnotationShapeGeometry.resized(rect, handle: handle, to: target, within: bounds, constrained: constrained)
                let overlay = OverlayMarkupAnnotation(tool: .rectangle, start: flippedRect.origin, end: CGPoint(x: flippedRect.maxX, y: flippedRect.maxY))
                let quickRect = overlay.updating(handle: OverlayAnnotationHandle(shapeHandle: handle), to: mirror(target, within: bounds), within: bounds, constrained: constrained).rect
                precondition(editorRect == mirror(quickRect, within: bounds), "Resize adapters must preserve Editor behavior for all eight handles")
                if constrained { precondition(editorRect.width == editorRect.height) }
            }
        }
        let square = AnnotationShapeGeometry.normalized(from: CGPoint(x: 100, y: 100), to: CGPoint(x: 40, y: 260), constrained: true)
        precondition(square == CGRect(x: 40, y: 100, width: 60, height: 60))

        for handle in AnnotationShapeHandle.allCases {
            let anchor = handle.point(in: rect, kind: .oval)
            let nx = (anchor.x - rect.midX) / (rect.width / 2)
            let ny = (anchor.y - rect.midY) / (rect.height / 2)
            precondition(abs(nx * nx + ny * ny - 1) < 0.0001, "Every ellipse anchor must sit on its outline")
            precondition(AnnotationShapeGeometry.hitHandle(at: anchor, rect: rect, kind: .oval) == handle)
            let unchanged = AnnotationShapeGeometry.resized(rect, handle: handle, to: anchor, within: bounds, constrained: false, kind: .oval)
            precondition(near(unchanged.origin, rect.origin) && abs(unchanged.width - rect.width) < 0.001 && abs(unchanged.height - rect.height) < 0.001, "Grabbing an ellipse knob must not jump")
            let target = CGPoint(x: anchor.x + 10, y: anchor.y + 10)
            let resized = AnnotationShapeGeometry.resized(rect, handle: handle, to: target, within: bounds, constrained: false, kind: .oval)
            if handle.isCorner { precondition(near(handle.point(in: resized, kind: .oval), target), "The diagonal knob must follow the pointer") }
            for constrained in [false, true] {
                let editor = AnnotationShapeGeometry.resized(rect, handle: handle, to: target, within: bounds, constrained: constrained, kind: .oval)
                let overlay = OverlayMarkupAnnotation(tool: .oval, start: flippedRect.origin, end: CGPoint(x: flippedRect.maxX, y: flippedRect.maxY))
                let quick = mirror(overlay.updating(handle: OverlayAnnotationHandle(shapeHandle: handle), to: mirror(target, within: bounds), within: bounds, constrained: constrained).rect, within: bounds)
                precondition(near(editor.origin, quick.origin) && abs(editor.width - quick.width) < 0.001 && abs(editor.height - quick.height) < 0.001)
                if constrained { precondition(abs(editor.width - editor.height) < 0.001) }
            }
        }
        precondition(AnnotationShapeGeometry.hitHandle(at: rect.origin, rect: rect, kind: .oval) == nil, "Old bounding corners must not remain clickable")

        let start = CGPoint(x: 40, y: 60), end = CGPoint(x: 240, y: 60), control = CGPoint(x: 140, y: 60)
        let straight = EditorAnnotation(kind: .line(control: control), start: start, end: end, color: .red, lineWidth: 5)
        let adjusted = straight.updatingLineHandle(.start, to: CGPoint(x: 10, y: 20))
        precondition(adjusted.lineControlPoint() == CGPoint(x: 125, y: 40))
        let vertical = adjusted.updatingLineHandle(.end, to: CGPoint(x: 10, y: 180))
        precondition(vertical.lineCurveMidpoint() == CGPoint(x: 10, y: 100))
        let short = AnnotationLineGeometry(start: .zero, control: CGPoint(x: 8, y: 0), end: CGPoint(x: 16, y: 0))
        precondition(short.hitHandle(at: short.end) == .end && short.hitHandle(at: short.midpoint) == .control)
        let shifted = short.updating(.control, to: CGPoint(x: 10, y: 0)).offsetBy(dx: 0.1, dy: 0.2)
        let resized = shifted.updating(.start, to: CGPoint(x: 20.5, y: 40))
        precondition(near(resized.control, CGPoint(x: 18.3, y: 20.1)))
        let pointer = CGPoint(x: 170, y: 150)
        let editorLine = EditorAnnotation(kind: .line(control: control), start: start, end: end, color: AnnotationDefaults.color, lineWidth: 5).updatingLineHandle(.control, to: pointer)
        let quickLine = OverlayMarkupAnnotation(tool: .line, start: start, end: end).updating(handle: .control, to: pointer, within: bounds, constrained: false)
        precondition(editorLine.lineControlPoint() == quickLine.control)
        let bent = editorLine.updatingLineHandle(.end, to: CGPoint(x: 200, y: 110))
        precondition(bent.lineControlPoint() == editorLine.lineControlPoint(), "Resizing a curve must retain the bend")
        precondition(editorLine.lineCurveMidpoint() == pointer && quickLine.handlePoints[1].1 == pointer, "Line's middle handle must stay on the drawn curve")
        let geometry = quickLine.arrowGeometry
        precondition(geometry.hit(at: pointer, width: 5, curved: false, includesArrowhead: false), "Bent line must be hittable off its endpoint chord")
        precondition(!geometry.hit(at: CGPoint(x: 140, y: 60), width: 5, curved: false, includesArrowhead: false), "Empty chord must not grab a bent line")
        let path = AnnotationLineRenderer.path(start: start, control: geometry.control, end: end, width: 5)
        precondition(path.lineCapStyle == .round)
        let translated = quickLine.offsetBy(dx: 30, dy: -10)
        let movedEditor = editorLine.offsetBy(dx: 30, dy: -10)
        precondition(translated.control == movedEditor.lineControlPoint() && translated.start == movedEditor.start && translated.end == movedEditor.end)

        let normal = OverlayMarkupAnnotation(tool: .text, start: rect.origin, end: CGPoint(x: rect.maxX, y: rect.maxY), text: "中文 Text")
        let filled = normal.withTextStyle(filled: true)
        precondition(filled.color == .white && filled.textFillColor == normal.color)
        let plainAgain = filled.withTextStyle(filled: false)
        precondition(plainAgain.color == normal.color && plainAgain.textFillColor.alphaComponent == 0)
        precondition(filled.withStyle(color: filled.color, lineWidth: 7, fontSize: 20).textFillColor == filled.textFillColor, "Font/style copies must keep text background")
        precondition(normal.fontSize == 14 && AnnotationDefaults.textFontSize == 14)
        for text in ["", "中文 Text", "第一行\nSecond line", "A long piece of text that must grow while typing"] {
            let one = AnnotationTextRenderer.boxSize(for: text, fontSize: 14)
            let two = AnnotationTextRenderer.boxSize(for: text, fontSize: 14, scale: 2)
            precondition(abs(two.width - 2 * one.width) <= 2 && abs(two.height - 2 * one.height) <= 2, "Retina text geometry must scale font and padding together")
        }
        let grown = AnnotationTextRenderer.autosizedRect(rect, text: String(repeating: "Text ", count: 8), fontSize: 14, within: bounds)
        let shrunk = AnnotationTextRenderer.autosizedRect(grown, text: "Hi", fontSize: 14, within: bounds)
        precondition(shrunk.width < grown.width, "Deleting text must shrink the box like Editor")
        precondition(AnnotationTextRenderer.boxSize(for: "A\nB", fontSize: 14).height > AnnotationTextRenderer.boxSize(for: "A", fontSize: 14).height)
        let reverse = AnnotationTextRenderer.fittedRect(from: CGPoint(x: 220, y: 150), to: CGPoint(x: 80, y: 60), text: "", fontSize: 14, within: bounds)
        precondition(reverse.minX == 80 && reverse.minY == 60, "Reverse text drags must use the normalized origin")
        let edgeRect = CGRect(x: bounds.maxX - 10, y: bounds.maxY - 10, width: 29, height: 30)
        let longText = String(repeating: "中文 Long text ", count: 40)
        let overflowing = AnnotationTextRenderer.autosizedRect(edgeRect, text: longText, fontSize: 14, within: bounds)
        precondition(overflowing.origin == edgeRect.origin && overflowing.width > bounds.width, "Typing must grow rightward beyond the page without moving the anchor")
        let multiline = AnnotationTextRenderer.autosizedRect(overflowing, text: "Wide first line\n短\n", fontSize: 14, within: bounds)
        precondition(multiline.origin == edgeRect.origin && multiline.width < overflowing.width)
        precondition(multiline.height > AnnotationTextRenderer.boxSize(for: "Wide first line\n短", fontSize: 14).height, "Return must immediately add room for the empty last line")
        precondition(multiline.size == AnnotationTextRenderer.boxSize(for: "Wide first line\n短\n", fontSize: 14))
        let overlayMultiline = AnnotationTextRenderer.autosizedRect(edgeRect, text: "A\nB\nC", fontSize: 14, within: bounds, isFlipped: false)
        precondition(overlayMultiline.minX == edgeRect.minX && overlayMultiline.maxY == edgeRect.maxY, "Overlay must keep its visual top-left anchor while growing downward")
        let clicked = AnnotationTextRenderer.fittedRect(from: edgeRect.origin, to: edgeRect.origin, text: longText, fontSize: 14, within: bounds)
        precondition(clicked.minX + 8 == edgeRect.minX && clicked.width > bounds.width)
        for scale: CGFloat in [1, 2] {
            for flipped in [false, true] {
                let click = CGPoint(x: 200, y: 160)
                let empty = AnnotationTextRenderer.fittedRect(from: click, to: click, text: "", fontSize: 14,
                                                              within: bounds, scale: scale, isFlipped: flipped)
                let caretHeight = AnnotationTextRenderer.lineHeight(for: AnnotationTextRenderer.font(size: 14, scale: scale))
                precondition(empty.width == 17 * scale && empty.height == caretHeight + 8 * scale)
                let caretX = empty.minX + 8 * scale
                let caretY = flipped ? empty.minY + 4 * scale + caretHeight / 2 : empty.maxY - 4 * scale - caretHeight / 2
                precondition(abs(caretX - click.x) < 0.001 && abs(caretY - click.y) < 0.001, "Click must place the caret center directly under the pointer in both canvases and at Retina scale")
                let typed = AnnotationTextRenderer.autosizedRect(empty, text: "A long line\nSecond line", fontSize: 14,
                                                                within: bounds, scale: scale, isFlipped: flipped)
                precondition(typed.minX == empty.minX && (flipped ? typed.minY == empty.minY : typed.maxY == empty.maxY), "Typing after click must preserve the initial text origin")
            }
        }
        precondition(AnnotationTextRenderer.paragraph().alignment == .left)
        let input = AnnotationInlineTextView(frame: rect)
        var updates = 0, cancelled = false
        input.onEditingLayoutChange = { updates += 1 }
        input.onCancel = { cancelled = true }
        AnnotationTextRenderer.configure(input, color: filled.color, fillColor: filled.textFillColor, fontSize: 14)
        precondition(input.textContainerInset == CGSize(width: 8, height: 4) && input.layer?.cornerRadius == 6)
        input.insertText("中文 Text", replacementRange: NSRange(location: 0, length: 0))
        precondition(input.string == "中文 Text" && updates > 0, "Shared text input must publish live layout changes")
        input.string = longText
        AnnotationTextRenderer.configure(input, color: filled.color, fillColor: filled.textFillColor, fontSize: 12)
        precondition(input.alignment == .left && !input.isHorizontallyResizable && !input.isVerticallyResizable)
        let manager = input.layoutManager!, container = input.textContainer!
        manager.ensureLayout(for: container)
        var lineCount = 0
        manager.enumerateLineFragments(forGlyphRange: NSRange(location: 0, length: manager.numberOfGlyphs)) { _, _, _, _, _ in lineCount += 1 }
        precondition(lineCount == 1, "A long line must never wrap at the input frame or page boundary")
        input.setSelectedRange(NSRange(location: (input.string as NSString).length, length: 0))
        input.doCommand(by: #selector(NSResponder.insertNewline(_:)))
        precondition(input.string.hasSuffix("\n"), "Return inserts a user-controlled line break")
        input.string = "中文 Text"
        input.doCommand(by: #selector(NSResponder.cancelOperation(_:)))
        precondition(cancelled, "Escape must route to canceling the text edit")
        precondition(input.selectionRingLayer.superlayer != nil)

        let parent = NSView(frame: bounds)
        parent.addSubview(input)
        input.forwardsBorderMouseEvents = true
        let border = CGPoint(x: rect.minX + 3, y: rect.midY)
        precondition(parent.hitTest(border) === parent, "Text border must pass mouse events to the canvas for dragging")
        precondition(parent.hitTest(CGPoint(x: rect.midX, y: rect.midY)) === input, "Text interior must remain editable")
        let movedText = filled.offsetBy(dx: 20, dy: 30)
        precondition(movedText.rect == filled.rect.offsetBy(dx: 20, dy: 30) && movedText.text == filled.text && movedText.textFillColor == filled.textFillColor)

        if CommandLine.arguments.count > 1 {
            for scale: CGFloat in [1, 2] { try preview(scale: scale).write(to: URL(fileURLWithPath: CommandLine.arguments[1] + "-\(Int(scale))x.png")) }
        }
        print("Basic annotations passed: hollow shape hit tests, 16 resize/coordinate adapters, line midpoint and movement, normal/filled text, autosizing, Retina, shared text input and style controls.")
    }

    static func preview(scale: CGFloat) throws -> Data {
        let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(640 * scale), pixelsHigh: Int(360 * scale), bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
        NSColor.white.setFill()
        CGRect(x: 0, y: 0, width: 640 * scale, height: 360 * scale).fill()
        let transform = NSAffineTransform(); transform.scale(by: scale); transform.concat()
        let color = AnnotationDefaults.color
        let rectangle = CGRect(x: 35, y: 195, width: 165, height: 110)
        let oval = CGRect(x: 245, y: 195, width: 165, height: 110)
        AnnotationShapeGeometry.draw(.rectangle, in: rectangle, color: color, width: 5)
        AnnotationShapeGeometry.draw(.oval, in: oval, color: color, width: 5)
        for (rect, kind) in [(rectangle, AnnotationShapeKind.rectangle), (oval, .oval)] {
            for handle in AnnotationShapeHandle.allCases { AnnotationArrowGeometry.drawHandle(at: handle.point(in: rect, kind: kind)) }
        }
        let line = AnnotationLineGeometry(start: CGPoint(x: 455, y: 280), control: CGPoint(x: 620, y: 255), end: CGPoint(x: 480, y: 180))
        AnnotationLineRenderer.draw(start: line.start, control: line.control, end: line.end, color: color, width: 5)
        for (_, p) in line.handles { AnnotationArrowGeometry.drawHandle(at: p) }
        let size = AnnotationDefaults.textFontSize
        for (index, text) in ["Normal 中文", "Filled 中文", "第一行\nSecond line"].enumerated() {
            let box = AnnotationTextRenderer.boxSize(for: text, fontSize: size)
            let rect = CGRect(x: 35 + CGFloat(index) * 210, y: 95 - box.height / 2, width: box.width, height: box.height)
            AnnotationTextRenderer.draw(text, in: rect, color: index == 1 ? .white : color, fontSize: size,
                                        fillColor: index == 1 ? color : .clear, selected: index != 2)
        }
        NSGraphicsContext.restoreGraphicsState()
        return bitmap.representation(using: .png, properties: [:])!
    }

    static func mirror(_ point: CGPoint, within bounds: CGRect) -> CGPoint { CGPoint(x: point.x, y: bounds.minY + bounds.maxY - point.y) }
    static func mirror(_ rect: CGRect, within bounds: CGRect) -> CGRect { CGRect(x: rect.minX, y: bounds.minY + bounds.maxY - rect.maxY, width: rect.width, height: rect.height) }
    static func near(_ a: CGPoint, _ b: CGPoint) -> Bool { hypot(a.x - b.x, a.y - b.y) < 0.001 }
}
