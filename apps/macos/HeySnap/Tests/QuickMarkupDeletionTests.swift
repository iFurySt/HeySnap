import AppKit
import Carbon

@main
struct QuickMarkupDeletionTests {
    @MainActor static func main() {
        _ = NSApplication.shared
        NSApp.setActivationPolicy(.accessory)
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

        let drawingTools: [(QuickMarkupBarSlot.Kind, OverlayMarkupTool)] = [
            (.arrow, .arrow), (.line, .line), (.rectangle, .rectangle),
            (.oval, .oval), (.highlight, .highlighter), (.mosaic, .blur)
        ]
        for (slot, tool) in drawingTools {
            choose(slot)
            drag(point(100, 100), point(300, 200))
            drag(point(350, 100), point(500, 200))
            let pair = session.markupAnnotations(in: screen)
            precondition(pair.map(\.tool) == [tool, tool], "Two drags must draw two \(tool) annotations")
            precondition(session.selectedMarkupAnnotation(in: screen) == nil)
            session.undoMarkup()
            precondition(session.markupAnnotations(in: screen).map(\.id) == [pair[0].id])
            precondition(session.selectedMarkupAnnotation(in: screen) == nil)
            session.redoMarkup()
            precondition(session.markupAnnotations(in: screen).map(\.id) == pair.map(\.id))
            precondition(session.selectedMarkupAnnotation(in: screen) == nil)
            session.undoMarkup()
            session.undoMarkup()
        }

        choose(.arrow)
        drag(point(100, 100), point(300, 200))
        let arrow = session.markupAnnotations(in: screen).last!.id
        choose(.rectangle)
        drag(point(350, 100), point(500, 200))
        let rectangle = session.markupAnnotations(in: screen).last!.id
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
        click(point(250, 150))
        let editor = window.firstResponder as! AnnotationInlineTextView
        editor.insertText("ab", replacementRange: NSRange(location: 0, length: 0))
        press(kVK_Delete, "\u{7f}")
        precondition(session.activeTextAnnotation(in: screen)?.text == "a", "Delete in a text field must edit the text")
        editor.onCommit?()
        press(kVK_Delete, "\u{7f}")
        precondition(session.markupAnnotations(in: screen).isEmpty, "Delete after committing must remove the text box")
        print("Quick markup passed: continuous drawing, selection, Delete, undo/redo, Forward Delete, inline editing.")
    }
}
