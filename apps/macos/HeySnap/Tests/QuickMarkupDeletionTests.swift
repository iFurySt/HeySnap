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

        drag(point(0, 0), point(640, 360))
        choose(.arrow)
        drag(point(100, 100), point(300, 200))
        let arrow = session.selectedMarkupAnnotation(in: screen)!.id
        choose(.rectangle)
        drag(point(350, 100), point(500, 200))
        let rectangle = session.selectedMarkupAnnotation(in: screen)!.id
        click(point(150, 125))
        precondition(session.selectedMarkupAnnotation(in: screen)?.id == arrow)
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
        print("Quick markup deletion passed: reselect, Delete, undo/redo, Forward Delete, inline editing.")
    }
}
