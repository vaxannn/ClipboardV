import AppKit

/// Մենյու բարի ցուցակը։ Կառուցվում է միայն բացելու պահին, ոչ թե ամեն պատճենից հետո։
@MainActor
final class MenuController: NSObject, NSMenuDelegate {
    let menu = NSMenu()
    private let store: ClipboardStore
    private let monitor: PasteboardMonitor
    private let openSettings: () -> Void
    let copy: (ClipItem) -> Void
    private let preview = ImagePreview()

    private static let previewLength = 48

    init(store: ClipboardStore, monitor: PasteboardMonitor, copy: @escaping (ClipItem) -> Void,
         openSettings: @escaping () -> Void) {
        self.store = store
        self.monitor = monitor
        self.copy = copy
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
            for (index, item) in store.items.prefix(Preferences.menuLimit).enumerated() {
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
        let title = Self.title(for: item)
        let mi = NSMenuItem(title: title, action: #selector(pick(_:)), keyEquivalent: key)
        mi.keyEquivalentModifierMask = []
        mi.target = self
        mi.representedObject = item.id
        if let info = item.image {
            let view = ImageMenuItemView(icon: store.thumbnail(for: info), title: title, key: key)
            view.frame.size = view.intrinsicContentSize
            mi.view = view
        } else {
            mi.toolTip = String(item.text.prefix(1000))
        }

        // Option սեղմած պահելով՝ նույն տեղում «Ջնջել»
        let del = NSMenuItem(title: L("Ջնջել՝ ", "Delete: ") + title, action: #selector(delete(_:)), keyEquivalent: key)
        del.keyEquivalentModifierMask = [.option]
        del.isAlternate = true
        del.target = self
        del.representedObject = item.id
        return [mi, del]
    }

    static func title(for item: ClipItem) -> String {
        if let img = item.image {
            if let name = img.name, !name.isEmpty { return preview(name) }
            let kind = item.source == ScreenshotWatcher.cleanShotID || item.source == ScreenshotWatcher.systemScreenshotID
                ? L("Սքրինշոթ", "Screenshot") : L("Նկար", "Image")
            return "\(kind)  \(img.width)×\(img.height)"
        }
        return preview(item.text)
    }

    static func preview(_ text: String) -> String {
        let collapsed = text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        return collapsed.count > previewLength ? String(collapsed.prefix(previewLength)) + "…" : collapsed
    }

    func menu(_ menu: NSMenu, willHighlight item: NSMenuItem?) {
        guard let item, let clip = self.item(for: item), let info = clip.image,
              let view = item.view, let window = view.window else {
            preview.hide()
            return
        }
        let row = window.convertToScreen(view.convert(view.bounds, to: nil))
        preview.show(info, url: store.imageURL(info), row: row)
    }

    func menuDidClose(_ menu: NSMenu) {
        preview.reset()
    }

    private func item(for sender: NSMenuItem) -> ClipItem? {
        guard let id = sender.representedObject as? UUID else { return nil }
        return store.items.first { $0.id == id }
    }

    @objc private func pick(_ sender: NSMenuItem) {
        guard let item = item(for: sender) else { return }
        copy(item)
    }

    @objc private func delete(_ sender: NSMenuItem) {
        guard let item = item(for: sender) else { return }
        store.remove(item)
    }

    @objc private func showSettings() {
        openSettings()
    }
}
