@testable import HeySnapCore
import AppKit
import Testing

struct ScreenshotServiceTests {
    @Test("Region capture retains native window borders and shadows",
          .enabled(if: ProcessInfo.processInfo.environment["HEYSNAP_TEST_LIVE_CAPTURE"] == "1"))
    @MainActor
    func regionWindowShadow() async throws {
        _ = NSApplication.shared
        try #require(CGPreflightScreenCaptureAccess(), "Screen Recording permission required")
        let screen = try #require(NSScreen.screens.first)
        let region = CGRect(x: screen.frame.midX.rounded() - 180, y: screen.frame.midY.rounded() - 120,
                            width: 360, height: 240)
        // White on white leaves only the system frame and shadow visible.
        let background = NSPanel(contentRect: region.insetBy(dx: -10, dy: -10),
                                 styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        let frame = region.insetBy(dx: 60, dy: 60)
        let panel = NSPanel(contentRect: frame, styleMask: [.titled, .fullSizeContentView, .nonactivatingPanel],
                            backing: .buffered, defer: false)
        panel.titlebarAppearsTransparent = true
        panel.setFrame(frame, display: false)
        defer {
            panel.orderOut(nil)
            background.orderOut(nil)
        }
        for window in [background, panel] {
            window.animationBehavior = .none
            window.level = .floating
            window.backgroundColor = .white
            window.hasShadow = window === panel
            window.orderFrontRegardless()
            window.display()
        }
        try await Task.sleep(for: .milliseconds(300))

        let service = ScreenshotService(saveDirectoryProvider: { FileManager.default.temporaryDirectory })
        let result = await service.captureForEditing(rect: region)
        let capture = try #require(result)
        let bitmap = NSBitmapImageRep(cgImage: capture.image)
        let scale = capture.scaleFactor
        let bottom = region.maxY - frame.minY
        func brightness(belowEdge offset: CGFloat) throws -> CGFloat {
            let sample = bitmap.colorAt(x: bitmap.pixelsWide / 2, y: Int((bottom + offset) * scale))
            return try #require(sample?.usingColorSpace(.deviceRGB)).brightnessComponent
        }

        let border = try brightness(belowEdge: 0)
        let shadow = try brightness(belowEdge: 6)
        let white = try brightness(belowEdge: 50)
        #expect(white > 0.95)
        #expect(border < shadow)
        #expect(shadow < white - 0.02)
    }
}
