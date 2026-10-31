import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let store = ClipboardStore()
    private var monitor: PasteboardMonitor!
    private var menuController: MenuController!
    private var settings: SettingsWindowController?
    private var screenshots: ScreenshotWatcher!
    private var watchingScreenshots = Preferences.saveScreenshots
    private var settingsObserver: NSObjectProtocol?

    func applicationDidFinishLaunching(_ notification: Notification) {
        monitor = PasteboardMonitor { [weak self] captured, source in self?.handle(captured, source: source) }
        menuController = MenuController(store: store, monitor: monitor,
                                        copy: { [weak self] in self?.copy($0) },
                                        openSettings: { [weak self] in
                                            // Մենյուն ամբողջությամբ փակվելուց հետո
                                            DispatchQueue.main.async { self?.showSettings() }
                                        })
        screenshots = ScreenshotWatcher { [weak self] shot in
            DispatchQueue.main.async {
                MainActor.assumeIsolated { self?.importScreenshot(shot) }
            }
        }
        if Preferences.saveScreenshots { screenshots.start() }
        settingsObserver = NotificationCenter.default.addObserver(
            forName: UserDefaults.didChangeNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.syncScreenshotWatcher() }
        }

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

    // MARK: - Պատճենվածի մշակում

    private func handle(_ captured: PasteboardMonitor.Captured, source: String?) {
        switch captured {
        case .text(let text):
            store.add(text, source: source)
        case .image(let data, let name):
            store.addImage(data, source: source, name: name)
        case .doubleCopiedFiles(let urls):
            let images = urls.filter(ImageProcessing.isImageFile)
            guard !images.isEmpty else { return }
            for url in images {
                DispatchQueue.global(qos: .userInitiated).async { [weak self] in
                    guard let data = try? Data(contentsOf: url), data.count <= ImageProcessing.maxBytes else { return }
                    DispatchQueue.main.async {
                        MainActor.assumeIsolated {
                            self?.store.addImage(data, source: source, name: ImageInfo.displayName(from: url)) { ok in
                                if ok { self?.flashIcon() }
                            }
                        }
                    }
                }
            }
        }
    }

    private func importScreenshot(_ shot: ScreenshotWatcher.Shot) {
        guard Preferences.saveScreenshots else { return }
        DispatchQueue.global(qos: .utility).async { [weak self] in
            guard let data = try? Data(contentsOf: shot.url) else { return }
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    self?.store.addImage(data, source: shot.source, name: ImageInfo.displayName(from: shot.url))
                }
            }
        }
    }

    private func syncScreenshotWatcher() {
        let on = Preferences.saveScreenshots
        guard on != watchingScreenshots else { return }
        watchingScreenshots = on
        on ? screenshots.start() : screenshots.stop()
    }

    private func copy(_ item: ClipItem) {
        if let info = item.image {
            monitor.writeImage(at: store.imageURL(info))
        } else {
            monitor.write(item.text)
        }
        store.promote(item)
    }

    /// Սկրեպը երկու անգամ թարթում է՝ «պահվեց»
    private func flashIcon() {
        guard let button = statusItem.button else { return }
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.15
            button.animator().alphaValue = 0.2
        }, completionHandler: {
            NSAnimationContext.runAnimationGroup({ ctx in
                ctx.duration = 0.15
                button.animator().alphaValue = 1
            }, completionHandler: {
                NSAnimationContext.runAnimationGroup({ ctx in
                    ctx.duration = 0.15
                    button.animator().alphaValue = 0.2
                }, completionHandler: {
                    NSAnimationContext.runAnimationGroup { ctx in
                        ctx.duration = 0.2
                        button.animator().alphaValue = 1
                    }
                })
            })
        })
    }

    private func showSettings(tab: Int? = nil) {
        if settings == nil {
            settings = SettingsWindowController(store: store) { [weak self] item in self?.copy(item) }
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
