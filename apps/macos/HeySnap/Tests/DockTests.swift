import AppKit
import Carbon

extension AppDelegate {
    func runDockTests() async {
        func check(_ condition: @autoclosure () -> Bool, _ step: String) async {
            let deadline = ContinuousClock.now + .seconds(8)
            while !condition() && ContinuousClock.now < deadline {
                try? await Task.sleep(for: .milliseconds(50))
            }
            guard condition() else {
                print("Failed: \(step), policy=\(NSApp.activationPolicy().rawValue), active=\(NSApp.isActive)")
                for window in NSApp.windows {
                    print(window.identifier as Any, window.title, window.isVisible, window.isMiniaturized, window.isKeyWindow)
                }
                exit(1)
            }
            print("Passed: \(step)")
        }
        var preferences: NSWindow? {
            NSApp.windows.first { $0.identifier?.rawValue == HeySnapWindowID.main && $0.isVisible }
        }
        var editors: [NSWindow] { NSApp.windows.filter { $0.title == "HeySnap Editor" && $0.isVisible } }

        func reopen() async {
            do {
                let reopened = try await NSWorkspace.shared.openApplication(at: Bundle.main.bundleURL, configuration: .init())
                await check(reopened.processIdentifier == getpid(), "reuse process")
            } catch {
                print(error)
                exit(1)
            }
            await check(preferences?.isKeyWindow == true && NSApp.activationPolicy() == .regular, "reopen from Finder")
        }

        await check(preferences != nil && NSApp.activationPolicy() == .regular, "launch")
        let initial = preferences!
        // Leave the installed app's shortcuts alone.
        let shortcut = HotKeyShortcut(keyCode: UInt32(kVK_F19), modifiers: UInt32(cmdKey | shiftKey | optionKey))
        do {
            try hotKeyService.register(shortcuts: [.area: shortcut])
        } catch {
            print(error)
            exit(1)
        }

        NSApp.activate(ignoringOtherApps: true)
        await check(initial.isKeyWindow, "activate")
        initial.miniaturize(nil)
        await check(initial.isMiniaturized && NSApp.activationPolicy() == .regular, "minimize")
        initial.deminiaturize(nil)
        await check(initial.isVisible && !initial.isMiniaturized, "restore")

        let image = CGContext(data: nil, width: 160, height: 100, bitsPerComponent: 8,
                              bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                              bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!.makeImage()!
        let pin = PinnedScreenshotWindowController(image: image, screenRect: CGRect(x: 40, y: 100, width: 160, height: 100))
        pin.present()
        initial.performClose(nil)
        await check(preferences == nil && pin.window?.isVisible == true && NSApp.activationPolicy() == .accessory, "close with pin")
        await check(hotKeyService.registeredShortcuts[.area] == shortcut, "keep screenshot shortcut registered")
        await reopen()
        pin.close()

        let capture = CapturedScreenshot(image: image, scaleFactor: 1)
        openEditor(with: capture)
        preferences?.performClose(nil)
        await check(preferences == nil && editors.count == 1 && NSApp.activationPolicy() == .regular, "keep editor")
        editors.first?.performClose(nil)
        await check(NSApp.activationPolicy() == .accessory, "close last editor")
        openEditor(with: capture)
        await check(editors.first?.isKeyWindow == true && NSApp.activationPolicy() == .regular, "editor from background")
        openEditor(with: capture)
        editors.first?.performClose(nil)
        await check(editors.count == 1 && NSApp.activationPolicy() == .regular, "multiple editors")
        showPreferencesWindow()
        await check(preferences?.isKeyWindow == true, "Settings command")
        editors.first?.performClose(nil)
        await check(editors.isEmpty && NSApp.activationPolicy() == .regular, "keep settings")
        preferences?.performClose(nil)
        await check(NSApp.activationPolicy() == .accessory, "return to background")
        await reopen()
        exit(0)
    }
}
