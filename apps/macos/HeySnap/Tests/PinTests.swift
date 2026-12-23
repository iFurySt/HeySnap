import AppKit
import Carbon

@main
@MainActor
struct PinTests {
    static func main() {
        let app = NSApplication.shared
        app.setActivationPolicy(.regular)
        app.finishLaunching()
        let preferences = NSWindow(contentRect: CGRect(x: 40, y: 40, width: 200, height: 100),
                                   styleMask: [.titled], backing: .buffered, defer: false)
        preferences.orderFrontRegardless()
        let image = CGContext(data: nil, width: 160, height: 100, bitsPerComponent: 8,
                              bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                              bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!.makeImage()!
        var controllers: [PinnedScreenshotWindowController] = []
        var closed = 0
        func pin(_ x: CGFloat) -> NSWindow {
            let controller = PinnedScreenshotWindowController(
                image: image, screenRect: CGRect(x: x, y: 200, width: 160, height: 100))
            controller.onClose = { pin in
                controllers.removeAll { $0 === pin }
                closed += 1
            }
            controllers.append(controller)
            controller.present()
            let window = controller.window!
            precondition(window.isVisible && window.canBecomeKey && !window.canBecomeMain)
            precondition(window.styleMask.contains(.nonactivatingPanel) && !window.hidesOnDeactivate)
            return window
        }
        func clickClose(_ window: NSWindow) {
            let point = CGPoint(x: window.frame.width - 22, y: window.frame.height - 22)
            window.sendEvent(NSEvent.mouseEvent(with: .leftMouseDown, location: point,
                                               modifierFlags: [], timestamp: 0, windowNumber: window.windowNumber,
                                               context: nil, eventNumber: 1, clickCount: 1, pressure: 1)!)
            precondition(!window.isVisible)
        }
        func checkFocus() {
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.1))
            precondition(controllers.isEmpty && !preferences.isKeyWindow && !app.isActive)
        }

        let first = pin(100)
        clickClose(pin(320))
        precondition(closed == 1 && first.isVisible)
        clickClose(first)
        checkFocus()
        for (key, flags, text) in [(kVK_Escape, NSEvent.ModifierFlags(), "\u{1b}"),
                                   (kVK_ANSI_W, .command, "w")] {
            let window = pin(320)
            window.sendEvent(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: flags,
                                             timestamp: 0, windowNumber: window.windowNumber, context: nil,
                                             characters: text, charactersIgnoringModifiers: text,
                                             isARepeat: false, keyCode: UInt16(key))!)
            precondition(!window.isVisible)
            checkFocus()
        }
        precondition(closed == 4)
        print("Pin close checks passed")
    }
}
