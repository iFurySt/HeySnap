import AppKit
import Carbon

@main
struct QuickMarkupDeletionTests {
    @MainActor static func main() throws {
        _ = NSApplication.shared
        NSApp.setActivationPolicy(.accessory)
        for icon in SnapIcon.allCases {
            precondition(icon.image.isValid && icon.image.isTemplate, "Missing template: \(icon)")
        }
        for width in [CGFloat(480), 800] {
            let bar = CGRect(origin: .zero, size: QuickMarkupBarSlot.size(availableWidth: width))
            precondition(bar.width <= width)
            for slot in QuickMarkupBarSlot.layout(in: bar) {
                precondition(bar.contains(slot.rect))
                precondition(slot.kind.isClickable == (slot.kind.icon != nil))
                let center = CGPoint(x: slot.rect.midX, y: slot.rect.midY)
                precondition(QuickMarkupBarSlot.slot(at: center, in: bar)?.kind == slot.kind)
            }
        }
        let screen = NSScreen.main!.frame
        let session = AreaSelectionSession(quickMarkupEnabled: true, screenSnapshot: nil,
            onScrollingCapture: { _, _, completion in completion(nil) }, onComplete: { _ in })
        session.start()
        defer { session.cancel() }
        let window = NSApp.windows.first { $0.level == .screenSaver && $0.frame == screen }!

        func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: screen.minX + x, y: screen.minY + y)
        }
        func drag(_ start: CGPoint, _ end: CGPoint) {
            session.handleMouseDown(globalPoint: start)
            session.handleMouseDragged(globalPoint: end)
            session.handleMouseUp(globalPoint: end)
        }
        func click(_ p: CGPoint) {
            session.handleMouseDown(globalPoint: p)
            session.handleMouseUp(globalPoint: p)
        }
        func choose(_ tool: QuickMarkupBarSlot.Kind) {
            let bar = session.markupBarRect(in: screen)!
            let slot = QuickMarkupBarSlot.layout(in: bar).first { $0.kind == tool }!
            click(point(slot.rect.midX, slot.rect.midY))
        }
        func chooseTextStyle(filled: Bool) {
            let bar = session.markupPropertyBarRect(in: screen)!
            let cell = QuickMarkupPropertyBarLayout.textStyleRect(filled: filled, in: bar)
            click(point(cell.midX, cell.midY))
            precondition(session.currentPropertyTextFilled == filled)
        }
        func press(_ code: Int, _ characters: String, _ flags: NSEvent.ModifierFlags = []) {
            let event = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: flags,
                timestamp: 0, windowNumber: window.windowNumber, context: nil, characters: characters,
                charactersIgnoringModifiers: characters, isARepeat: false, keyCode: UInt16(code))!
            window.sendEvent(event)
        }

        drag(point(0, 0), point(640, 220))
        let initialBar = session.markupBarRect(in: screen)!
        precondition(initialBar.minY > 220)
        let grip = QuickMarkupBarSlot.layout(in: initialBar).first { $0.kind == .dragHandle }!.rect
        drag(point(grip.midX, grip.midY), point(grip.midX, grip.midY + 30))
        precondition(session.markupBarRect(in: screen) == initialBar.offsetBy(dx: 0, dy: 30))

        session.handleMouseDown(globalPoint: point(320, 110))
        session.handleMouseDragged(globalPoint: point(screen.width / 2, 210))
        let movedBar = session.markupBarRect(in: screen)!
        precondition(movedBar.maxY < 100, "Moving the selection must reposition the toolbar before mouse up")
        precondition(movedBar.midX == screen.width / 2)
        session.handleMouseDragged(globalPoint: point(320, 250))
        session.handleMouseUp(globalPoint: point(320, 250))
        let lowerBar = session.markupBarRect(in: screen)!
        precondition(lowerBar.maxY == movedBar.maxY + 40)
        choose(.arrow)
        precondition(session.markupPropertyBarRect(in: screen)!.maxY < lowerBar.minY)
        session.handleMouseDown(globalPoint: point(320, 140))
        session.handleMouseDragged(globalPoint: point(320, 100))
        precondition(session.markupBarRect(in: screen)!.minY > 360, "Allow room for the open property bar during resize")
        session.handleMouseDragged(globalPoint: point(320, 0))
        session.handleMouseUp(globalPoint: point(320, 0))
        let upperBar = session.markupBarRect(in: screen)!
        precondition(upperBar.minY > 360, "Resizing to the bottom edge must move the toolbar above the selection")
        precondition(session.markupPropertyBarRect(in: screen)!.minY > upperBar.maxY)
        precondition(session.activeGlobalRect == CGRect(origin: screen.origin, size: CGSize(width: 640, height: 360)))
        print("Toolbar positioning passed: manual drag, live move, resize and property bar placement.")

        func render(_ region: CGRect, appearance: NSAppearance.Name) -> NSBitmapImageRep {
            let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(region.width * 2),
                pixelsHigh: Int(region.height * 2), bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true,
                isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
            NSAppearance(named: appearance)!.performAsCurrentDrawingAppearance {
                NSGraphicsContext.saveGraphicsState()
                let context = NSGraphicsContext(bitmapImageRep: rep)!
                NSGraphicsContext.current = context
                context.cgContext.scaleBy(x: 2, y: 2)
                context.cgContext.translateBy(x: -region.minX, y: -region.minY)
                NSColor(white: 0.9, alpha: 1).setFill()
                region.fill()
                window.contentView!.draw(region)
                NSGraphicsContext.restoreGraphicsState()
            }
            return rep
        }

        func checkHandles(_ annotation: OverlayMarkupAnnotation, name: String) throws {
            let region = CGRect(x: 30, y: 30, width: 420, height: 250)
            let rep = render(region, appearance: .aqua)
            for (_, anchor) in annotation.handlePoints {
                let x = Int((anchor.x - region.minX) * 2)
                let y = Int((region.maxY - anchor.y) * 2)
                let center = rep.colorAt(x: x, y: y)!.usingColorSpace(.deviceRGB)!
                precondition(center.alphaComponent > 0.95 && center.greenComponent > 0.95,
                             "Visible white handles must cover the red stroke")
            }
            if CommandLine.arguments.count > 1 {
                let directory = URL(fileURLWithPath: CommandLine.arguments[1])
                try rep.representation(using: .png, properties: [:])!.write(to: directory.appendingPathComponent(name + ".png"))
            }
        }

        if CommandLine.arguments.count > 1 {
            let directory = URL(fileURLWithPath: CommandLine.arguments[1])
            for (name, appearance, tool) in [("light", NSAppearance.Name.aqua, QuickMarkupBarSlot.Kind.arrow),
                                              ("text", .aqua, .text), ("filled", .aqua, .text), ("dark", .darkAqua, .text)] {
                choose(tool)
                if tool == .text { chooseTextStyle(filled: name != "text") }
                precondition(session.isSelected(tool))
                let region = upperBar.union(session.markupPropertyBarRect(in: screen)!).insetBy(dx: -20, dy: -20)
                let rep = render(region, appearance: appearance)
                // A missing or incorrectly tinted icon must fail even when its SVG decoded.
                for slot in QuickMarkupBarSlot.layout(in: upperBar) where slot.kind.isClickable {
                    let x = Int((slot.rect.midX - region.minX) * 2)
                    let y = Int((region.maxY - slot.rect.midY) * 2)
                    let expectDark = (appearance == .aqua) != (slot.kind == .done)
                    var inkPixels = 0
                    for dx in -19...19 {
                        for dy in -19...19 {
                            let color = rep.colorAt(x: x + dx, y: y + dy)!.usingColorSpace(.deviceRGB)!
                            if expectDark ? color.greenComponent < 0.35 : color.greenComponent > 0.75 {
                                inkPixels += 1
                            }
                        }
                    }
                    precondition(inkPixels > 40, "Missing contrast on \(slot.kind) in \(name) appearance")
                }
                try rep.representation(using: .png, properties: [:])!.write(to: directory.appendingPathComponent("toolbar-\(name).png"))
            }
        }

        let drawingTools: [(QuickMarkupBarSlot.Kind, OverlayMarkupTool)] = [
            (.arrow, .arrow), (.line, .line), (.rectangle, .rectangle),
            (.oval, .oval), (.highlight, .highlighter), (.mosaic, .blur)
        ]
        for (slot, tool) in drawingTools {
            choose(slot)
            drag(point(100, 100), point(300, 200))
            let first = session.selectedMarkupAnnotation(in: screen)!
            let count = tool == .line || tool == .arrow ? 3 : 8
            precondition(first.tool == tool && first.handlePoints.count == count)
            if tool == .blur || tool == .highlighter {
                let property = session.markupPropertyBarRect(in: screen)!
                click(point(property.minX + (tool == .blur ? 226 : 274), property.midY))
                let edited = session.selectedMarkupAnnotation(in: screen)!
                precondition(tool == .blur ? edited.mosaicIntensity > 0.7 : edited.highlightOpacity > 0.7)
                session.undoMarkup()
            }
            let handle = first.handlePoints[0].1
            drag(point(handle.x, handle.y), point(handle.x + 15, handle.y + 10))
            let resized = session.selectedMarkupAnnotation(in: screen)!
            precondition(resized.id == first.id && resized.rect != first.rect)
            session.undoMarkup()
            precondition(session.selectedMarkupAnnotation(in: screen)?.rect == first.rect)
            drag(point(350, 100), point(500, 200))
            let pair = session.markupAnnotations(in: screen)
            precondition(pair.map(\.tool) == [tool, tool], "Two drags must draw two \(tool) annotations")
            precondition(session.selectedMarkupAnnotation(in: screen)?.id == pair[1].id)
            session.undoMarkup()
            precondition(session.markupAnnotations(in: screen).map(\.id) == [pair[0].id])
            precondition(session.selectedMarkupAnnotation(in: screen) == nil)
            session.redoMarkup()
            precondition(session.markupAnnotations(in: screen).map(\.id) == pair.map(\.id))
            precondition(session.selectedMarkupAnnotation(in: screen)?.id == pair[1].id)
            session.undoMarkup()
            session.undoMarkup()
        }

        choose(.line)
        drag(point(100, 120), point(300, 120))
        let line = session.selectedMarkupAnnotation(in: screen)!
        precondition(line.handlePoints.count == 3)
        try checkHandles(line, name: "line-created")
        drag(point(100, 120), point(60, 60))
        precondition(session.selectedMarkupAnnotation(in: screen)?.control == CGPoint(x: 180, y: 90))
        drag(point(300, 120), point(420, 240))
        precondition(session.selectedMarkupAnnotation(in: screen)?.control == CGPoint(x: 240, y: 150))
        try checkHandles(session.selectedMarkupAnnotation(in: screen)!, name: "line-endpoints")
        drag(point(240, 150), point(210, 250))
        let curve = session.selectedMarkupAnnotation(in: screen)!
        try checkHandles(curve, name: "line-middle")
        precondition(curve.id == line.id && curve.arrowGeometry.midpoint == CGPoint(x: 210, y: 250))
        drag(point(420, 240), point(450, 230))
        precondition(session.selectedMarkupAnnotation(in: screen)?.control == curve.control)
        session.undoMarkup()
        session.undoMarkup()
        precondition(session.selectedMarkupAnnotation(in: screen)?.control == CGPoint(x: 240, y: 150))
        session.redoMarkup()
        precondition(session.selectedMarkupAnnotation(in: screen)?.control == curve.control)
        press(kVK_Delete, "\u{7f}")
        precondition(session.markupAnnotations(in: screen).isEmpty)

        choose(.arrow)
        drag(point(100, 100), point(300, 200))
        let arrow = session.markupAnnotations(in: screen).last!.id
        choose(.rectangle)
        drag(point(350, 100), point(500, 200))
        let rectangle = session.markupAnnotations(in: screen).last!.id
        precondition(session.selectedMarkupAnnotation(in: screen)?.id == rectangle)
        click(point(550, 270))
        precondition(session.selectedMarkupAnnotation(in: screen) == nil)
        press(kVK_Delete, "\u{7f}")
        precondition(session.markupAnnotations(in: screen).map(\.id) == [arrow, rectangle])
        click(point(150, 125))
        precondition(session.selectedMarkupAnnotation(in: screen)?.id == arrow)
        drag(point(200, 150), point(200, 180))
        precondition(session.selectedMarkupAnnotation(in: screen)?.arrowGeometry.midpoint == CGPoint(x: 200, y: 180))
        press(kVK_Delete, "\u{7f}")
        precondition(session.markupAnnotations(in: screen).map(\.id) == [rectangle], "Delete must remove only the selected arrow")
        precondition(session.selectedMarkupAnnotation(in: screen) == nil)
        press(kVK_Delete, "\u{7f}")
        press(kVK_ANSI_Z, "z", .command)
        precondition(session.selectedMarkupAnnotation(in: screen)?.id == arrow, "Undo must restore the arrow and selection")
        press(kVK_ANSI_Z, "z", [.command, .shift])
        precondition(session.markupAnnotations(in: screen).map(\.id) == [rectangle])
        click(point(350, 150))
        press(kVK_ForwardDelete, "\u{f728}", .function)
        precondition(session.markupAnnotations(in: screen).isEmpty && session.isInMarkupMode)

        choose(.text)
        precondition(session.currentPropertyFontSize == 14)
        click(point(250, 150))
        let editor = window.firstResponder as! AnnotationInlineTextView
        editor.insertText("ab", replacementRange: NSRange(location: 0, length: 0))
        press(kVK_Delete, "\u{7f}")
        precondition(session.activeTextAnnotation(in: screen)?.text == "a", "Delete in a text field must edit the text")
        let sizes = QuickMarkupPropertyBarLayout.fontSizes
        let layout = QuickMarkupPropertyBarLayout(sizeCount: sizes.count)
        for (index, size) in sizes.enumerated() {
            let item = layout.itemRect(at: index, in: session.markupPropertyBarRect(in: screen)!)
            click(point(item.midX, item.midY))
            let edited = session.activeTextAnnotation(in: screen)!
            precondition(edited.fontSize == size && editor.font?.pointSize == size)
            precondition(edited.rect.size == AnnotationTextRenderer.boxSize(for: "a", fontSize: size))
        }
        let textFrame = editor.frame
        for filled in [false, true] {
            chooseTextStyle(filled: filled)
            precondition(editor.frame == textFrame)
            let edited = session.activeTextAnnotation(in: screen)!
            precondition((edited.textFillColor.alphaComponent > 0) == filled && edited.text == "a")
        }
        editor.onCommit?()
        press(kVK_Delete, "\u{7f}")
        precondition(session.markupAnnotations(in: screen).isEmpty, "Delete after committing must remove the text box")
        print("Quick markup passed: continuous drawing, selection, Delete, undo/redo, Forward Delete, inline editing.")
    }
}
