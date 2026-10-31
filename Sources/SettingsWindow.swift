import AppKit
import SwiftUI

/// Կարգավորումների պատուհան՝ վերևում բաժինների պատկերակներով (toolbar tabs)
@MainActor
final class SettingsWindowController {
    private let window: NSPanel
    private let tabs = NSTabViewController()
    private var languageObserver: NSObjectProtocol?
    /// Ապակե թեմայի ֆոնը՝ պատուհանի ամբողջ բովանդակության տակ
    private let glass: NSView
    private var appliedTheme: Theme?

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

        // Non-activating panel՝ ինչպես Spotlight-ը։ macOS 14+-ը Dock-ի պատկերակ չունեցող ծրագրերին հաճախ
        // թույլ չի տալիս ակտիվանալ, ու սովորական պատուհանը բացվում էր առանց ֆոկուսի (պետք էր երկու անգամ սեղմել)։
        // Այս պանելը ֆոկուսն ու սեղմումները ստանում է անմիջապես՝ առանց ծրագիրն ակտիվացնելու։
        window = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 640, height: 520),
                         styleMask: [.titled, .closable, .fullSizeContentView, .nonactivatingPanel],
                         backing: .buffered, defer: false)
        window.contentViewController = tabs
        window.toolbarStyle = .preference
        window.isReleasedWhenClosed = false
        window.hidesOnDeactivate = false
        window.isFloatingPanel = false
        window.becomesKeyOnlyIfNeeded = false
        window.level = .normal

        glass = Self.makeGlassBackground()
        glass.frame = tabs.view.bounds
        glass.autoresizingMask = [.width, .height]
        tabs.view.addSubview(glass, positioned: .below, relativeTo: nil)

        let relabel = { [tabs, list, window] in
            for (item, tab) in zip(tabs.tabViewItems, list) {
                item.label = L(tab.hy, tab.en)
                item.viewController?.title = item.label
            }
            window.title = tabs.tabViewItems[tabs.selectedTabViewItemIndex].label
        }
        relabel()
        applyTheme()
        languageObserver = NotificationCenter.default.addObserver(
            forName: UserDefaults.didChangeNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                relabel()
                self?.applyTheme()
            }
        }
        window.center()
    }

    func show(tab index: Int? = nil) {
        if let index {
            tabs.selectedTabViewItemIndex = index
            window.title = tabs.tabViewItems[index].label
        }
        window.orderFrontRegardless()
        window.makeKey()
        NSApp.activate()
    }

    // MARK: - Թեմա

    private func applyTheme() {
        let theme = Preferences.theme
        guard theme != appliedTheme else { return }
        appliedTheme = theme
        let isGlass = theme == .glass
        glass.isHidden = !isGlass
        window.isOpaque = !isGlass
        window.backgroundColor = isGlass ? .clear : .windowBackgroundColor
        window.titlebarAppearsTransparent = isGlass
        // Մուգ տեսք՝ որ տառերը թափանցիկ ֆոնի վրա միշտ ընթեռնելի լինեն
        window.appearance = isGlass ? NSAppearance(named: .darkAqua) : nil
        window.invalidateShadow()
    }

    /// Ապակե ֆոն. ուժեղ blur (HUD նյութ) + մուգ շերտ։
    /// Liquid Glass-ի (NSGlassEffectView) փոխարեն, քանի որ այն ֆոկուսը կորցնելիս ինքն իրեն բացացնում է
    /// ու blur-ի ուժգնությունը չի կարգավորվում։ Այստեղ state = .active, այսինքն տեսքը միշտ նույնն է։
    private static func makeGlassBackground() -> NSView {
        let blur = NSVisualEffectView()
        blur.material = .hudWindow
        blur.blendingMode = .behindWindow
        blur.state = .active
        let dim = NSView()
        dim.wantsLayer = true
        dim.layer?.backgroundColor = NSColor.black.withAlphaComponent(glassDim).cgColor
        dim.autoresizingMask = [.width, .height]
        blur.addSubview(dim)
        return blur
    }

    private static let glassDim: CGFloat = 0.25

}
