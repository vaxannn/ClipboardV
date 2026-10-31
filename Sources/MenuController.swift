import AppKit

/// Մենյու բարի ցուցակը։ Կառուցվում է միայն բացելու պահին, ոչ թե ամեն պատճենից հետո։
@MainActor
final class MenuController: NSObject, NSMenuDelegate {
    let menu = NSMenu()
    private let store: ClipboardStore
    private let monitor: PasteboardMonitor
    private let openSettings: () -> Void

    private static let previewLength = 48

    init(store: ClipboardStore, monitor: PasteboardMonitor, openSettings: @escaping () -> Void) {
        self.store = store
        self.monitor = monitor
        self.openSettings = openSettings
        super.init()
        menu.delegate = self
        menu.autoenablesItems = false
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        store.prune()
        menu.removeAllItems()

        if store.items.isEmpty {
            let empty = NSMenuItem(title: L("Պատմությունը դատարկ է", "History is empty"), action: nil, keyEquivalent: "")
            empty.isEnabled = false
            menu.addItem(empty)
        } else {
            for (index, item) in store.items.enumerated() {
                makeItems(item, index: index).forEach(menu.addItem)
            }
        }

        menu.addItem(.separator())
        let settings = NSMenuItem(title: L("Կարգավորումներ…", "Settings…"), action: #selector(showSettings), keyEquivalent: ",")
        settings.target = self
        menu.addItem(settings)
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: L("Դուրս գալ Clipboard V-ից", "Quit Clipboard V"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
    }

    /// Հիմնական տարրը և նրա Option-տարբերակը (պետք է իրար հետևից լինեն)
    private func makeItems(_ item: ClipItem, index: Int) -> [NSMenuItem] {
        // Առաջին 9-ը՝ 1…9 ստեղներով, 10-րդը՝ 0-ով
        let key = index < 9 ? String(index + 1) : (index == 9 ? "0" : "")
        let mi = NSMenuItem(title: Self.preview(item.text), action: #selector(pick(_:)), keyEquivalent: key)
        mi.keyEquivalentModifierMask = []
        mi.target = self
        mi.representedObject = item.id
        mi.toolTip = String(item.text.prefix(1000))

        // Option սեղմած պահելով՝ նույն տեղում «Ջնջել»
        let del = NSMenuItem(title: L("Ջնջել՝ ", "Delete: ") + Self.preview(item.text), action: #selector(delete(_:)), keyEquivalent: key)
        del.keyEquivalentModifierMask = [.option]
        del.isAlternate = true
        del.target = self
        del.representedObject = item.id
        return [mi, del]
    }

    static func preview(_ text: String) -> String {
        let collapsed = text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        return collapsed.count > previewLength ? String(collapsed.prefix(previewLength)) + "…" : collapsed
    }

    private func item(for sender: NSMenuItem) -> ClipItem? {
        guard let id = sender.representedObject as? UUID else { return nil }
        return store.items.first { $0.id == id }
    }

    @objc private func pick(_ sender: NSMenuItem) {
        guard let item = item(for: sender) else { return }
        monitor.write(item.text)
        store.promote(item)
    }

    @objc private func delete(_ sender: NSMenuItem) {
        guard let item = item(for: sender) else { return }
        store.remove(item)
    }

    @objc private func showSettings() {
        openSettings()
    }
}
