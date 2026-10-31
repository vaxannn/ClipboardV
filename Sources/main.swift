import AppKit
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let store = ClipboardStore()
    private var monitor: PasteboardMonitor!
    private var menuController: MenuController!
    private var settingsWindow: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        monitor = PasteboardMonitor { [store] text in store.add(text) }
        menuController = MenuController(store: store, monitor: monitor) { [weak self] in self?.showSettings() }

        let image = NSImage(systemSymbolName: "paperclip", accessibilityDescription: "Clipboard V")
        image?.isTemplate = true
        statusItem.button?.image = image
        statusItem.menu = menuController.menu

        monitor.start()
    }

    func applicationWillTerminate(_ notification: Notification) {
        store.flush()
    }

    private func showSettings() {
        if settingsWindow == nil {
            let window = NSWindow(contentViewController: NSHostingController(rootView: SettingsView(store: store)))
            window.title = "Clipboard V — Կարգավորումներ"
            window.styleMask = [.titled, .closable]
            window.isReleasedWhenClosed = false
            window.center()
            settingsWindow = window
        } else {
            // Ամեն բացելիս թարմ տվյալներով
            settingsWindow?.contentViewController = NSHostingController(rootView: SettingsView(store: store))
        }
        NSApp.activate()
        settingsWindow?.makeKeyAndOrderFront(nil)
    }
}

Preferences.registerDefaults()
MainActor.assumeIsolated {
    let app = NSApplication.shared
    let delegate = AppDelegate()
    app.delegate = delegate
    app.setActivationPolicy(.accessory)
    app.run()
}
