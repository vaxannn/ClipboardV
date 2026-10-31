import AppKit
import SwiftUI

/// Կարգավորումների պատուհան՝ վերևում բաժինների պատկերակներով (toolbar tabs)
@MainActor
final class SettingsWindowController {
    private let window: NSWindow
    private let tabs = NSTabViewController()
    private var languageObserver: NSObjectProtocol?

    private struct Tab {
        let symbol: String
        let hy: String
        let en: String
        let view: AnyView
    }

    init(store: ClipboardStore, copy: @escaping (ClipItem) -> Void) {
        let list: [Tab] = [
            Tab(symbol: "gearshape", hy: "Ընդհանուր", en: "General", view: AnyView(GeneralSettings())),
            Tab(symbol: "clock.arrow.circlepath", hy: "Պատմություն", en: "History",
                view: AnyView(HistorySettings(store: store, copy: copy))),
            Tab(symbol: "eye.slash", hy: "Անտեսվող ծրագրեր", en: "Ignored Apps", view: AnyView(IgnoredAppsSettings())),
            Tab(symbol: "archivebox", hy: "Պահպանում", en: "Storage", view: AnyView(StorageSettings(store: store))),
            Tab(symbol: "info.circle", hy: "Մասին", en: "About", view: AnyView(AboutSettings())),
        ]

        tabs.tabStyle = .toolbar
        for tab in list {
            let host = NSHostingController(rootView: tab.view.frame(width: 640, height: 460))
            host.sizingOptions = [.preferredContentSize]
            let item = NSTabViewItem(viewController: host)
            item.image = NSImage(systemSymbolName: tab.symbol, accessibilityDescription: nil)
            tabs.addTabViewItem(item)
        }

        window = NSWindow(contentViewController: tabs)
        window.styleMask = [.titled, .closable]
        window.toolbarStyle = .preference
        window.isReleasedWhenClosed = false

        let relabel = { [tabs, list, window] in
            for (item, tab) in zip(tabs.tabViewItems, list) {
                item.label = L(tab.hy, tab.en)
                item.viewController?.title = item.label
            }
            window.title = tabs.tabViewItems[tabs.selectedTabViewItemIndex].label
        }
        relabel()
        languageObserver = NotificationCenter.default.addObserver(
            forName: UserDefaults.didChangeNotification, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { relabel() }
        }
        window.center()
    }

    func show(tab index: Int? = nil) {
        if let index {
            tabs.selectedTabViewItemIndex = index
            window.title = tabs.tabViewItems[index].label
        }
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
    }
}
