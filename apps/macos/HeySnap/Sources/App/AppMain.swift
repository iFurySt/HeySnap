import AppKit
import Carbon
import Darwin
import SwiftUI

@main
struct HeySnapApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @Environment(\.openWindow) private var openWindow

    var body: some Scene {
        Window("HeySnap", id: HeySnapWindowID.main) {
            PreferencesRootView(
                settings: appDelegate.settings,
                hotKeyService: appDelegate.hotKeyService,
                screenshotService: appDelegate.screenshotService,
                updateController: appDelegate.updateController
            )
            .frame(minWidth: 460, minHeight: 340)
            .onAppear { appDelegate.preferencesDidAppear(openWindow: openWindow) }
            .onDisappear { appDelegate.preferencesDidClose() }
        }
        .defaultSize(width: 780, height: 520)
        .defaultLaunchBehavior(.presented)
        .windowResizability(.contentMinSize)
        .commands {
            CommandGroup(replacing: .appSettings) {
                Button("Settings...") {
                    appDelegate.showPreferencesWindow()
                }
                .keyboardShortcut(",", modifiers: .command)
            }
        }
    }
}

enum HeySnapWindowID {
    static let main = "main"
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var singleInstanceLockFileDescriptor: CInt = -1
    let settings = AppSettings()
    let updateController = UpdateController()
    private(set) lazy var screenshotService = ScreenshotService(
        saveDirectoryProvider: { [settings] in settings.saveDirectoryURL },
        saveFormatPreferenceProvider: { [settings] in settings.saveFormatPreference },
        resizeRetinaScreenshotsProvider: { [settings] in settings.resizeRetinaScreenshots },
        windowBackgroundProvider: { [settings] in settings.windowScreenshotBackground },
        logInfo: AppLogger.info,
        logError: AppLogger.error
    )
    private let areaSelectionController = AreaSelectionController()
    private var openWindow: OpenWindowAction?
    private var preferencesOpen = false
    private var editorWindowControllers: [ScreenshotEditorWindowController] = []
    private var pinnedWindowControllers: [PinnedScreenshotWindowController] = []
    private var isScrollingCaptureInProgress = false
    private var isPreparingAreaSnapshot = false
    private lazy var scrollingCaptureWorkflow = ScrollingCaptureWorkflow(
        screenshotService: screenshotService,
        logInfo: AppLogger.info,
        logError: AppLogger.error
    )
    private(set) lazy var hotKeyService = HotKeyService { [weak self] action in
        self?.handleHotKey(action)
    }

    #if HEYSNAP_DOCK_TEST
    func applicationDidFinishLaunching(_ notification: Notification) {
        Task { await runDockTests() }
    }
    #else
    func applicationWillFinishLaunching(_ notification: Notification) {
        enforceSingleRunningInstance()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        AppLogger.info("Application did finish launching.")
        AppLogger.info("Running bundle path=\(Bundle.main.bundleURL.path), version=\(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "unknown").")
        updateController.start()
        settings.onShortcutsChange = { [weak self] in
            self?.registerHotKey()
        }
        registerHotKey()
    }
    #endif

    func applicationDidBecomeActive(_ notification: Notification) {
        screenshotService.refreshPermissionStatus()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        // A pin can be visible even when all regular windows have closed.
        guard sender.activationPolicy() == .accessory else { return true }
        showPreferencesWindow()
        return false
    }

    func preferencesDidAppear(openWindow: OpenWindowAction) {
        self.openWindow = openWindow
        preferencesOpen = true
        updateDockPresence()
    }

    func preferencesDidClose() {
        preferencesOpen = false
        updateDockPresence()
    }

    private func updateDockPresence() {
        let policy: NSApplication.ActivationPolicy = preferencesOpen || !editorWindowControllers.isEmpty
            ? .regular : .accessory
        if NSApp.activationPolicy() != policy {
            NSApp.setActivationPolicy(policy)
        }
    }

    func showPreferencesWindow() {
        if NSApp.activationPolicy() == .accessory {
            NSApp.setActivationPolicy(.regular)
        }
        openWindow?(id: HeySnapWindowID.main)
        // Let AppKit finish switching policies before requesting keyboard focus.
        DispatchQueue.main.async {
            NSApp.activate(ignoringOtherApps: true)
            NSApp.windows.first { $0.identifier?.rawValue == HeySnapWindowID.main && $0.isVisible }?
                .makeKeyAndOrderFront(nil)
        }
    }

    private func enforceSingleRunningInstance() {
        guard acquireSingleInstanceLock() else {
            activateExistingInstance()
            NSApp.terminate(nil)
            return
        }
    }

    private func acquireSingleInstanceLock() -> Bool {
        let fileManager = FileManager.default
        let supportDirectory = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
        let lockDirectory = supportDirectory.appendingPathComponent("HeySnap", isDirectory: true)

        do {
            try fileManager.createDirectory(at: lockDirectory, withIntermediateDirectories: true)
        } catch {
            AppLogger.error("Could not create single-instance lock directory: \(error.localizedDescription)")
            return true
        }

        let lockURL = lockDirectory.appendingPathComponent("HeySnap.lock", isDirectory: false)
        let descriptor = open(lockURL.path, O_CREAT | O_RDWR, S_IRUSR | S_IWUSR)
        guard descriptor >= 0 else {
            AppLogger.error("Could not open single-instance lock file.")
            return true
        }

        guard flock(descriptor, LOCK_EX | LOCK_NB) == 0 else {
            close(descriptor)
            AppLogger.info("Another HeySnap instance is already running; lock acquisition failed.")
            return false
        }

        singleInstanceLockFileDescriptor = descriptor
        return true
    }

    private func activateExistingInstance() {
        let currentApplication = NSRunningApplication.current
        guard let bundleIdentifier = Bundle.main.bundleIdentifier else {
            return
        }

        let existingApplication = NSRunningApplication
            .runningApplications(withBundleIdentifier: bundleIdentifier)
            .first { $0.processIdentifier != currentApplication.processIdentifier }
        guard let existingApplication else {
            return
        }

        AppLogger.info("Another HeySnap instance is already running; activating existing instance.")
        existingApplication.activate(options: [.activateAllWindows])
    }

    private func registerHotKey() {
        var shortcuts: [HotKeyAction: HotKeyShortcut] = [:]
        shortcuts[.screen] = settings.screenShortcut
        shortcuts[.area] = settings.areaShortcut

        do {
            try hotKeyService.register(shortcuts: shortcuts)
            AppLogger.info("Registered screen hotkey \(settings.screenShortcut?.displayName ?? "disabled").")
            AppLogger.info("Registered area hotkey \(settings.areaShortcut?.displayName ?? "disabled").")
        } catch {
            AppLogger.error("Hotkey registration failed: \(error.localizedDescription)")
            screenshotService.publishStatus(.failure("Hotkey registration failed: \(error.localizedDescription)"))
        }
    }

    private func handleHotKey(_ action: HotKeyAction) {
        AppLogger.info("Hotkey fired for \(action.displayName).")
        if isScrollingCaptureInProgress {
            AppLogger.info("Ignored \(action.displayName) hotkey while scrolling capture is running.")
            NSSound.beep()
            return
        }
        switch action {
        case .screen:
            Task { @MainActor in
                await handleScreenCapture()
            }
        case .area:
            guard !isPreparingAreaSnapshot, !areaSelectionController.isSelecting else { return }
            if settings.postCaptureAction == .quickMarkup {
                isPreparingAreaSnapshot = true
                Task { @MainActor in
                    defer { isPreparingAreaSnapshot = false }
                    let desktopRect = NSScreen.screens.reduce(CGRect.null) { $0.union($1.frame) }
                    guard let snapshot = await screenshotService.captureForEditing(rect: desktopRect) else { return }
                    beginAreaSelection(quickMarkupEnabled: true, screenSnapshot: snapshot)
                }
            } else {
                beginAreaSelection(quickMarkupEnabled: false, screenSnapshot: nil)
            }
        }
    }

    private func beginAreaSelection(quickMarkupEnabled: Bool, screenSnapshot: CapturedScreenshot?) {
        areaSelectionController.beginSelection(
            quickMarkupEnabled: quickMarkupEnabled,
            screenSnapshot: screenSnapshot,
            onScrollingCapture: { [weak self] rect, cancellation, completion in
                Task { @MainActor in
                    guard let self else {
                        completion(nil)
                        return
                    }
                    let capture = await self.captureScrollingRegion(rect: rect, cancellation: cancellation)
                    completion(capture)
                }
            }
        ) { [weak self] selection in
            guard let self else { return }
            switch selection {
            case .region(let rect):
                Task { @MainActor in
                    await self.handleRegionCapture(rect: rect)
                }
            case .copyRegion(let rect, let annotations, let preCapturedRegion):
                Task { @MainActor in
                    await self.copyRegionToClipboard(rect: rect, annotations: annotations, preCapturedRegion: preCapturedRegion)
                }
            case .saveRegion(let rect, let annotations, let preCapturedRegion):
                Task { @MainActor in
                    await self.saveRegion(rect: rect, annotations: annotations, preCapturedRegion: preCapturedRegion)
                }
            case .pinRegion(let rect, let annotations, let preCapturedRegion):
                Task { @MainActor in
                    await self.pinRegion(rect: rect, annotations: annotations, preCapturedRegion: preCapturedRegion)
                }
            case .editRegion(let rect, let preCapturedRegion):
                Task { @MainActor in
                    await self.openEditorForRegion(rect: rect, preCapturedRegion: preCapturedRegion)
                }
            case .scrollingCapture(let capture):
                self.openEditor(with: capture)
            case .window(let window):
                Task { @MainActor in
                    await self.handleWindowCapture(windowID: window.windowID)
                }
            case .textCopied:
                AppLogger.info("Quick markup OCR text copied to clipboard.")
            case .cancelled:
                AppLogger.info("Area capture cancelled.")
            }
        }
    }

    private func handleScreenCapture() async {
        switch settings.postCaptureAction {
        case .saveToLocation:
            await screenshotService.captureAndSave()
        case .quickMarkup:
            guard let capture = await screenshotService.captureForEditing() else { return }
            openEditor(with: capture)
        case .openEditor:
            guard let capture = await screenshotService.captureForEditing() else { return }
            openEditor(with: capture)
        }
    }

    private func handleRegionCapture(rect: CGRect) async {
        switch settings.postCaptureAction {
        case .saveToLocation:
            await screenshotService.captureAndSave(rect: rect)
        case .quickMarkup:
            await screenshotService.captureAndSave(rect: rect)
        case .openEditor:
            guard let capture = await screenshotService.captureForEditing(rect: rect) else { return }
            openEditor(with: capture)
        }
    }

    private func handleWindowCapture(windowID: CGWindowID) async {
        switch settings.postCaptureAction {
        case .saveToLocation:
            await screenshotService.captureAndSave(windowID: windowID)
        case .quickMarkup:
            guard let capture = await screenshotService.captureForEditing(windowID: windowID) else { return }
            openEditor(with: capture)
        case .openEditor:
            guard let capture = await screenshotService.captureForEditing(windowID: windowID) else { return }
            openEditor(with: capture)
        }
    }

    func openEditor(with capture: CapturedScreenshot) {
        let controller = ScreenshotEditorWindowController(
            image: capture.image,
            sourceScaleFactor: capture.scaleFactor,
            screenshotService: screenshotService
        )
        controller.onClose = { [weak self] closedController in
            self?.editorWindowControllers.removeAll { $0 === closedController }
            self?.updateDockPresence()
        }
        editorWindowControllers.append(controller)
        updateDockPresence()
        controller.showWindow(self)
        controller.window?.makeKeyAndOrderFront(self)
        NSApp.activate(ignoringOtherApps: true)
        AppLogger.info("Screenshot editor opened.")
    }

    private func copyRegionToClipboard(rect: CGRect, annotations: [OverlayMarkupAnnotation], preCapturedRegion: CapturedScreenshot?) async {
        guard let capture = await captureRegionForQuickMarkup(rect: rect, preCapturedRegion: preCapturedRegion) else {
            NSSound.beep()
            return
        }
        let image = OverlayMarkupRenderer.render(annotations: annotations, over: capture.image, region: rect)
        guard let pngData = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) else {
            NSSound.beep()
            return
        }

        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        guard pasteboard.setData(pngData, forType: .png) else {
            screenshotService.publishStatus(.failure("Could not copy screenshot to clipboard"))
            AppLogger.error("Quick markup clipboard write failed.")
            NSSound.beep()
            return
        }
        screenshotService.publishStatus(.success("Copied screenshot to clipboard"))
        AppLogger.info("Quick markup region copied to clipboard.")
    }

    private func saveRegion(rect: CGRect, annotations: [OverlayMarkupAnnotation], preCapturedRegion: CapturedScreenshot?) async {
        guard let capture = await captureRegionForQuickMarkup(rect: rect, preCapturedRegion: preCapturedRegion) else {
            NSSound.beep()
            return
        }
        let image = OverlayMarkupRenderer.render(annotations: annotations, over: capture.image, region: rect)
        do {
            let url = try screenshotService.saveEditedImage(image, sourceScaleFactor: capture.scaleFactor)
            NSWorkspace.shared.activateFileViewerSelecting([url])
        } catch {
            screenshotService.publishStatus(.failure(error.localizedDescription))
            NSSound.beep()
        }
    }

    private func openEditorForRegion(rect: CGRect, preCapturedRegion: CapturedScreenshot?) async {
        guard let capture = await captureRegionForQuickMarkup(rect: rect, preCapturedRegion: preCapturedRegion) else {
            NSSound.beep()
            return
        }
        openEditor(with: capture)
    }

    private func captureScrollingRegion(rect: CGRect, cancellation: ScrollingCaptureCancellation) async -> CapturedScreenshot? {
        guard !isScrollingCaptureInProgress else {
            AppLogger.info("Ignored duplicate scrolling capture request.")
            return nil
        }
        isScrollingCaptureInProgress = true
        defer {
            isScrollingCaptureInProgress = false
        }
        return await scrollingCaptureWorkflow.capture(rect: rect, cancellation: cancellation)
    }

    private func pinRegion(rect: CGRect, annotations: [OverlayMarkupAnnotation], preCapturedRegion: CapturedScreenshot?) async {
        guard let capture = await captureRegionForQuickMarkup(rect: rect, preCapturedRegion: preCapturedRegion) else {
            NSSound.beep()
            return
        }
        let image = OverlayMarkupRenderer.render(annotations: annotations, over: capture.image, region: rect)
        let controller = PinnedScreenshotWindowController(image: image, screenRect: rect)
        controller.onClose = { [weak self] closedController in
            self?.pinnedWindowControllers.removeAll { $0 === closedController }
        }
        pinnedWindowControllers.append(controller)
        controller.present()
        AppLogger.info("Quick markup region pinned.")
    }

    private func captureRegionForQuickMarkup(rect: CGRect, preCapturedRegion: CapturedScreenshot?) async -> CapturedScreenshot? {
        if let preCapturedRegion {
            AppLogger.info("Quick markup region using pre-captured snapshot rect=\(rect).")
            return preCapturedRegion
        }
        AppLogger.info("Quick markup region pre-captured snapshot unavailable; falling back to live capture rect=\(rect).")
        return await screenshotService.captureForEditing(rect: rect)
    }
}

private enum OverlayMarkupRenderer {
    static func render(annotations: [OverlayMarkupAnnotation], over image: CGImage, region: CGRect) -> CGImage {
        guard !annotations.isEmpty else { return image }
        let scaleX = CGFloat(image.width) / max(region.width, 1)
        let scaleY = CGFloat(image.height) / max(region.height, 1)
        let bitmap = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: image.width,
            pixelsHigh: image.height,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        )
        guard let bitmap else { return image }

        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
        NSColor.clear.setFill()
        NSRect(x: 0, y: 0, width: image.width, height: image.height).fill(using: .copy)
        NSGraphicsContext.current?.cgContext.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))

        let imageSize = CGSize(width: image.width, height: image.height)
        for annotation in annotations {
            draw(annotation, baseImage: image, region: region, imageSize: imageSize, scaleX: scaleX, scaleY: scaleY)
        }

        NSGraphicsContext.restoreGraphicsState()
        return bitmap.cgImage ?? image
    }

    private static func draw(_ annotation: OverlayMarkupAnnotation, baseImage: CGImage, region: CGRect, imageSize: CGSize, scaleX: CGFloat, scaleY: CGFloat) {
        let start = convert(annotation.start, region: region, scaleX: scaleX, scaleY: scaleY)
        let end = convert(annotation.end, region: region, scaleX: scaleX, scaleY: scaleY)
        let rect = CGRect(
            x: min(start.x, end.x),
            y: min(start.y, end.y),
            width: abs(end.x - start.x),
            height: abs(end.y - start.y)
        )
        let lineWidth = max(annotation.lineWidth * max(scaleX, scaleY), 2)

        switch annotation.tool {
        case .rectangle:
            AnnotationShapeGeometry.draw(.rectangle, in: rect, color: annotation.color, width: lineWidth)
        case .oval:
            AnnotationShapeGeometry.draw(.oval, in: rect, color: annotation.color, width: lineWidth)
        case .line:
            let control = annotation.control.map { convert($0, region: region, scaleX: scaleX, scaleY: scaleY) } ?? defaultControl(start: start, end: end)
            AnnotationLineRenderer.draw(start: start, control: control, end: end, color: annotation.color, width: lineWidth)
        case .arrow:
            let control = annotation.control.map { convert($0, region: region, scaleX: scaleX, scaleY: scaleY) }
                ?? defaultControl(start: start, end: end)
            AnnotationArrowRenderer.draw(start: start, control: control, end: end, color: annotation.color, width: lineWidth, metricsScale: max(scaleX, scaleY))
        case .highlighter:
            drawSpotlight(annotation, rect: rect, imageSize: imageSize)
        case .text:
            AnnotationTextRenderer.draw(annotation.text, in: rect, color: annotation.color, fontSize: annotation.fontSize, fillColor: annotation.textFillColor, scale: max(scaleX, scaleY))
        case .blur:
            drawMosaic(in: rect, from: baseImage, intensity: annotation.mosaicIntensity)
        case .select:
            break
        }
    }

    private static func convert(_ point: CGPoint, region: CGRect, scaleX: CGFloat, scaleY: CGFloat) -> CGPoint {
        CGPoint(
            x: (point.x - region.minX) * scaleX,
            y: (point.y - region.minY) * scaleY
        )
    }

    private static func stroke(_ path: NSBezierPath, width: CGFloat, color: NSColor = .systemRed) {
        path.lineWidth = width
        color.setStroke()
        path.stroke()
    }

    private static func drawSpotlight(_ annotation: OverlayMarkupAnnotation, rect: CGRect, imageSize: CGSize) {
        let path = NSBezierPath(rect: CGRect(origin: .zero, size: imageSize))
        path.append(annotation.highlightPath(in: rect))
        path.windingRule = .evenOdd
        NSColor.black.withAlphaComponent(annotation.highlightOpacity).setFill()
        path.fill()
    }

    private static func drawMosaic(in rect: CGRect, from baseImage: CGImage, intensity: CGFloat) {
        let clipped = rect.integral
        guard clipped.width > 2, clipped.height > 2,
              let crop = baseImage.cropping(to: clipped) else {
            NSColor.black.withAlphaComponent(0.28).setFill()
            rect.fill()
            return
        }

        let divisor = max(4, min(28, 4 + intensity * 24))
        let smallSize = CGSize(width: max(1, clipped.width / divisor), height: max(1, clipped.height / divisor))
        let small = NSImage(size: smallSize)
        small.lockFocus()
        NSGraphicsContext.current?.imageInterpolation = .none
        NSImage(cgImage: crop, size: smallSize).draw(in: CGRect(origin: .zero, size: smallSize))
        small.unlockFocus()

        NSGraphicsContext.current?.imageInterpolation = .none
        small.draw(in: clipped)
        NSGraphicsContext.current?.imageInterpolation = .default
    }

    private static func defaultControl(start: CGPoint, end: CGPoint) -> CGPoint {
        CGPoint(x: (start.x + end.x) / 2, y: (start.y + end.y) / 2)
    }
}
