import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let store = ClipboardStore()
    private var monitor: PasteboardMonitor!
    private var menuController: MenuController!
    private var settings: SettingsWindowController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        monitor = PasteboardMonitor { [store] text, source in store.add(text, source: source) }
        menuController = MenuController(store: store, monitor: monitor) { [weak self] in self?.showSettings() }

        statusItem.button?.image = menuBarIcon()
        statusItem.button?.setAccessibilityLabel("Clipboard V")
        statusItem.menu = menuController.menu

        monitor.start()

        // Մշակման համար՝ open "Clipboard V.app" --args --settings [բաժնի համար]
        let args = CommandLine.arguments
        if let i = args.firstIndex(of: "--settings") {
            showSettings(tab: args.count > i + 1 ? Int(args[i + 1]) : nil)
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        store.flush()
    }

    private func showSettings(tab: Int? = nil) {
        if settings == nil {
            settings = SettingsWindowController(store: store) { [weak self] item in
                self?.monitor.write(item.text)
                self?.store.promote(item)
            }
        }
        settings?.show(tab: tab)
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
