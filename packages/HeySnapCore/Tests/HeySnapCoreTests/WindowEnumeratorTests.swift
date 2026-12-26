@testable import HeySnapCore
import AppKit
import CoreGraphics
import Testing

@Suite("Window enumerator")
struct WindowEnumeratorTests {
    @Test("Quartz top-left rect flips to AppKit bottom-left origin")
    func flipsTopLeftToBottomLeft() {
        // A 1000pt-tall primary display; a window at Quartz y=100 with height=200
        // occupies AppKit y = 1000 - 100 - 200 = 700.
        let quartz = CGRect(x: 50, y: 100, width: 300, height: 200)
        let appKit = WindowEnumerator.appKitFrame(fromQuartz: quartz, primaryHeight: 1000)

        #expect(appKit == CGRect(x: 50, y: 700, width: 300, height: 200))
    }

    @Test("A window flush to the top of the display maps to the top of AppKit space")
    func topWindowMapsToTopOfAppKitSpace() {
        let quartz = CGRect(x: 0, y: 0, width: 400, height: 50)
        let appKit = WindowEnumerator.appKitFrame(fromQuartz: quartz, primaryHeight: 900)

        #expect(appKit == CGRect(x: 0, y: 850, width: 400, height: 50))
    }

    @Test("A titleless Finder Quick Look panel wins over the Finder window behind it")
    func quickLook() {
        let preview = window(1, level: .floating, frame: CGRect(x: 200, y: 100, width: 500, height: 300))
        let finder = window(2, level: .normal)
        let windows = WindowEnumerator.selectableWindows(from: [preview, finder], primaryHeight: 900) { _ in "com.apple.finder" }

        #expect(windows.map(\.windowID) == [1, 2])
        #expect(windows.first { $0.frame.contains(CGPoint(x: 250, y: 600)) }?.windowID == 1)
        #expect(windows.first { $0.frame.contains(CGPoint(x: 100, y: 600)) }?.windowID == 2)
    }

    @Test("Only visible Finder panels can opt into floating-level hit testing")
    func excludesOtherPanels() {
        let rows = [
            window(1, level: .floating, pid: 2),
            window(2, level: .floating, pid: 3),
            window(3, level: .floating, alpha: 0.01),
            window(4, level: .floating, frame: CGRect(x: 0, y: 0, width: 12, height: 100)),
            window(5, level: .floating),
            window(6, level: .floating, pid: 4),
            window(7, level: .mainMenu),
            window(8, level: .statusBar),
            window(9, level: .normal, pid: 3)
        ]
        let windows = WindowEnumerator.selectableWindows(
            from: rows, primaryHeight: 900, excludedPIDs: [4], excludedWindowNumbers: [5]
        ) { pid in
            switch pid {
            case 2: "com.example.palette"
            case 3: nil
            default: "com.apple.finder"
            }
        }
        #expect(windows.map(\.windowID) == [9])
    }

    private func window(
        _ id: CGWindowID, level: NSWindow.Level, pid: pid_t = 1, alpha: Double = 1,
        frame: CGRect = CGRect(x: 0, y: 0, width: 800, height: 800)
    ) -> [String: Any] {
        [
            kCGWindowNumber as String: id,
            kCGWindowOwnerPID as String: pid,
            kCGWindowLayer as String: level.rawValue,
            kCGWindowAlpha as String: alpha,
            kCGWindowBounds as String: frame.dictionaryRepresentation
        ]
    }
}
