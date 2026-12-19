import SwiftUI
import ServiceManagement
import UniformTypeIdentifiers

// Ամեն բաժին կարդում է լեզուն @AppStorage-ով, որ լեզուն փոխելիս անմիջապես թարմանա։

// MARK: - Ընդհանուր

struct GeneralSettings: View {
    @AppStorage(Preferences.languageKey) private var language = Language.en.rawValue
    @AppStorage(Preferences.themeKey) private var theme = Theme.standard.rawValue
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled

    var body: some View {
        Form {
            Picker(L("Լեզու", "Language"), selection: $language) {
                ForEach(Language.allCases) { Text($0.title).tag($0.rawValue) }
            }
            Picker(L("Թեմա", "Theme"), selection: $theme) {
                ForEach(Theme.allCases) { Text($0.title).tag($0.rawValue) }
            }
            Toggle(L("Բացել համակարգչի միացման ժամանակ", "Launch at login"), isOn: $launchAtLogin)
                .onChange(of: launchAtLogin) { _, on in
                    do {
                        on ? try SMAppService.mainApp.register() : try SMAppService.mainApp.unregister()
                    } catch {
                        launchAtLogin = SMAppService.mainApp.status == .enabled
                    }
                }
        }
        .formStyle(.grouped)
        .glassAware()
        .id(language)
    }
}

// MARK: - Պատմություն

struct HistorySettings: View {
    @ObservedObject var store: ClipboardStore
    let copy: (ClipItem) -> Void

    @AppStorage(Preferences.languageKey) private var language = Language.en.rawValue
    @State private var query = ""
    @State private var selection = Set<UUID>()
    @State private var confirmClear = false

    private var filtered: [ClipItem] {
        query.isEmpty ? store.items : store.items.filter { !$0.isImage && $0.text.localizedCaseInsensitiveContains(query) }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                TextField(L("Որոնել", "Search"), text: $query)
                    .textFieldStyle(.plain)
                if !query.isEmpty {
                    Button { query = "" } label: { Image(systemName: "xmark.circle.fill") }
                        .buttonStyle(.borderless)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(8)
            .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 8))
            .padding(12)

            if filtered.isEmpty {
                ContentUnavailableView(query.isEmpty ? L("Պատմությունը դատարկ է", "History is empty")
                                                     : L("Ոչինչ չգտնվեց", "No results"),
                                       systemImage: query.isEmpty ? "paperclip" : "magnifyingglass")
                    .frame(maxHeight: .infinity)
            } else {
                List(filtered, selection: $selection) { item in
                    HistoryRow(item: item, store: store, copy: { copy(item) }, delete: { delete([item.id]) })
                        .contextMenu {
                            Button(L("Պատճենել", "Copy")) { copy(item) }
                            if let info = item.image {
                                Button(L("Ցույց տալ Finder-ում", "Show in Finder")) {
                                    NSWorkspace.shared.activateFileViewerSelecting([store.imageURL(info)])
                                }
                            }
                            Button(L("Ջնջել", "Delete"), role: .destructive) {
                                delete(selection.contains(item.id) ? selection : [item.id])
                            }
                        }
                }
                .onDeleteCommand { delete(selection) }
                .glassAware()
            }

            Divider()
            HStack {
                Text(L("\(store.items.count) պատճեն", "\(store.items.count) clips"))
                    .foregroundStyle(.secondary)
                Spacer()
                if !selection.isEmpty {
                    Button(L("Ջնջել ընտրվածը (\(selection.count))", "Delete selected (\(selection.count))")) {
                        delete(selection)
                    }
                }
                Button(L("Մաքրել ամբողջը", "Clear all"), role: .destructive) { confirmClear = true }
                    .disabled(store.items.isEmpty)
            }
            .padding(12)
        }
        .clearHistoryAlert(isPresented: $confirmClear, count: store.items.count) {
            store.clear()
            selection.removeAll()
        }
        .id(language)
    }

    private func delete(_ ids: Set<UUID>) {
        guard !ids.isEmpty else { return }
        store.remove(ids: ids)
        selection.subtract(ids)
    }
}

private struct HistoryRow: View {
    let item: ClipItem
    let store: ClipboardStore
    let copy: () -> Void
    let delete: () -> Void
    @State private var hovering = false

    private static let dateFormat: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "dd.MM.yyyy  HH:mm"
        return f
    }()

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            if let info = item.image {
                Group {
                    if let thumb = store.thumbnail(for: info) {
                        Image(nsImage: thumb).resizable().aspectRatio(contentMode: .fit)
                    } else {
                        Image(systemName: "photo").foregroundStyle(.secondary)
                    }
                }
                .frame(width: 72, height: 48)
                .background(.quaternary.opacity(0.4))
                .clipShape(RoundedRectangle(cornerRadius: 6))
                .onTapGesture(count: 2) { NSWorkspace.shared.open(store.imageURL(info)) }
                .help(L("Կրկնակի սեղմիր՝ բացելու համար", "Double-click to open"))
            }
            VStack(alignment: .leading, spacing: 4) {
                if item.isImage {
                    Text(MenuController.title(for: item))
                } else {
                    Text(item.text.trimmingCharacters(in: .whitespacesAndNewlines))
                        .lineLimit(3)
                        .textSelection(.enabled)
                }
                HStack(spacing: 6) {
                    if let app = AppInfo(bundleID: item.source) {
                        Image(nsImage: app.icon).resizable().frame(width: 14, height: 14)
                        Text(app.name)
                        Text("·")
                    }
                    Text(Self.dateFormat.string(from: item.date))
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            HStack(spacing: 4) {
                Button(action: copy) { Image(systemName: "doc.on.doc") }
                    .help(L("Պատճենել", "Copy"))
                Button(action: delete) { Image(systemName: "trash") }
                    .help(L("Ջնջել", "Delete"))
            }
            .buttonStyle(.borderless)
            .opacity(hovering ? 1 : 0)
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
        .onHover { hovering = $0 }
    }
}

// MARK: - Անտեսվող ծրագրեր

struct IgnoredAppsSettings: View {
    @AppStorage(Preferences.languageKey) private var language = Language.en.rawValue
    @State private var apps = Preferences.ignoredApps
    @State private var selection: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(L("Այս ծրագրերից պատճենված տեքստը չի պահվի պատմության մեջ։",
                   "Text copied from these apps won't be saved to history."))
                .foregroundStyle(.secondary)

            List(apps, id: \.self, selection: $selection) { id in
                HStack(spacing: 8) {
                    let app = AppInfo(bundleID: id)
                    if let app {
                        Image(nsImage: app.icon).resizable().frame(width: 20, height: 20)
                    } else {
                        Image(systemName: "app.dashed").frame(width: 20, height: 20)
                    }
                    Text(app?.name ?? id)
                    Spacer()
                    Text(id).font(.caption).foregroundStyle(.tertiary)
                }
                .padding(.vertical, 2)
            }
            .listStyle(.bordered)
            .glassAware()
            .onDeleteCommand(perform: removeSelected)

            HStack(spacing: 0) {
                Button(action: add) { Image(systemName: "plus").frame(width: 22, height: 18) }
                Button(action: removeSelected) { Image(systemName: "minus").frame(width: 22, height: 18) }
                    .disabled(selection == nil)
            }
            .buttonStyle(.bordered)
        }
        .padding(20)
        .onChange(of: apps) { _, new in Preferences.ignoredApps = new }
        .id(language)
    }

    private func add() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.application]
        panel.allowsMultipleSelection = true
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.prompt = L("Ավելացնել", "Add")
        let handle = { (response: NSApplication.ModalResponse) in
            guard response == .OK else { return }
            for url in panel.urls {
                if let id = Bundle(url: url)?.bundleIdentifier, !apps.contains(id) { apps.append(id) }
            }
        }
        if let window = NSApp.keyWindow {
            panel.beginSheetModal(for: window, completionHandler: handle)
        } else {
            handle(panel.runModal())
        }
    }

    private func removeSelected() {
        guard let selection else { return }
        apps.removeAll { $0 == selection }
        self.selection = nil
    }
}

// MARK: - Պահպանում

struct StorageSettings: View {
    @ObservedObject var store: ClipboardStore
    @AppStorage(Preferences.languageKey) private var language = Language.en.rawValue
    @AppStorage(Preferences.historyLimitKey) private var historyLimit = 500
    @AppStorage(Preferences.menuLimitKey) private var menuLimit = 100
    @AppStorage(Preferences.retentionKey) private var retentionDays = Retention.twoDays.rawValue
    @AppStorage(Preferences.saveImagesKey) private var saveImages = true
    @AppStorage(Preferences.saveScreenshotsKey) private var saveScreenshots = true
    @AppStorage(Preferences.doubleCopyKey) private var doubleCopy = true
    @State private var confirmClear = false

    var body: some View {
        Form {
            Section(L("Նկարներ", "Images")) {
                Toggle(L("Պահել պատճենված նկարները", "Save copied images"), isOn: $saveImages)
                Toggle(isOn: $saveScreenshots) {
                    Text(L("Պահել սքրինշոթները", "Save screenshots"))
                    Text(L("macOS և CleanShot X, ավտոմատ՝ առանց Copy սեղմելու։ Պահվում են նույն ժամկետով, ինչ տեքստերը։",
                           "macOS and CleanShot X, automatically without pressing Copy. Kept for the same period as text."))
                }
                .disabled(!saveImages)
                Toggle(isOn: $doubleCopy) {
                    Text(L("Կրկնակի ⌘C Finder-ում", "Double ⌘C in Finder"))
                    Text(L("Finder-ի ֆայլերը չեն պահվում։ Նկարը պահելու համար արագ երկու անգամ սեղմիր ⌘C։",
                           "Finder files are ignored. Press ⌘C twice quickly to save an image."))
                }
                .disabled(!saveImages)
            }

            Section(L("Սահմանափակումներ", "Limits")) {
                numberRow(L("Մենյուում ցույց տալ", "Show in menu"), value: $menuLimit, step: 10)
                numberRow(L("Պատմության մեջ պահել", "Keep in history"), value: $historyLimit, step: 50)
                Picker(L("Պահել վերջին", "Keep for"), selection: $retentionDays) {
                    ForEach(Retention.allCases) { Text($0.title).tag($0.rawValue) }
                }
                LabeledContent(L("Հիմա պահված է", "Currently stored"),
                               value: L("\(store.items.count) հատ", "\(store.items.count) clips"))
            }

            Section {
                HStack {
                    Text(L("Պատմությունը պահվում է միայն այս Mac-ում։ Գաղտնաբառերի մենեջերներից պատճենվածը չի պահվում։ 10 ՄԲ-ից մեծ նկարները չեն պահվում։",
                           "History is stored only on this Mac. Copies from password managers are never saved. Images over 10 MB are skipped."))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button(L("Մաքրել պատմությունը", "Clear history"), role: .destructive) { confirmClear = true }
                        .disabled(store.items.isEmpty)
                }
            }
        }
        .formStyle(.grouped)
        .glassAware()
        .onChange(of: historyLimit) { _, v in
            let clamped = v.clamped(to: Preferences.historyLimitRange)
            if clamped != v { historyLimit = clamped }
            store.prune()
        }
        .onChange(of: menuLimit) { _, v in
            let clamped = v.clamped(to: Preferences.menuLimitRange)
            if clamped != v { menuLimit = clamped }
        }
        .onChange(of: retentionDays) { _, _ in store.prune() }

        .clearHistoryAlert(isPresented: $confirmClear, count: store.items.count) { store.clear() }
        .id(language)
    }

    private func numberRow(_ title: String, value: Binding<Int>, step: Int) -> some View {
        LabeledContent(title) {
            HStack(spacing: 6) {
                TextField("", value: value, format: .number)
                    .multilineTextAlignment(.trailing)
                    .frame(width: 60)
                Stepper("", value: value, step: step).labelsHidden()
                Text(L("հատ", "clips")).foregroundStyle(.secondary)
            }
        }
    }
}

// MARK: - Մասին

struct AboutSettings: View {
    @AppStorage(Preferences.languageKey) private var language = Language.en.rawValue
    private let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"

    var body: some View {
        VStack(spacing: 14) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 112, height: 112)
            Text("Clipboard V").font(.title.bold())
            Text(L("Տարբերակ \(version)", "Version \(version)")).foregroundStyle(.secondary)
            Text(L("Թեթև clipboard-ի պատմություն մենյու բարում։", "A lightweight clipboard history in your menu bar."))

            VStack(alignment: .leading, spacing: 6) {
                tip("1 … 9, 0", L("ընտրել առաջին 10 պատճենները", "pick one of the first 10 clips"))
                tip("⌥ Option", L("պահած՝ տարրերը ջնջելու համար", "hold to delete items"))
                tip("⌘C ⌘C", L("Finder-ում՝ նկարը պահել պատմության մեջ", "in Finder: save an image to history"))
                tip("⌘ ,", L("կարգավորումներ", "settings"))
            }
            .padding(14)
            .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 10))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .id(language)
    }

    private func tip(_ key: String, _ text: String) -> some View {
        HStack {
            Text(key).font(.system(.body, design: .monospaced)).frame(width: 90, alignment: .leading)
            Text(text).foregroundStyle(.secondary)
        }
    }
}

// MARK: - Ընդհանուր օգնականներ

/// Ծրագրի անունն ու պատկերակը bundle identifier-ով, քեշով
struct AppInfo {
    let name: String
    let icon: NSImage

    @MainActor private static var cache: [String: AppInfo?] = [:]

    @MainActor init?(bundleID: String?) {
        guard let bundleID else { return nil }
        if let cached = Self.cache[bundleID] {
            guard let cached else { return nil }
            self = cached
            return
        }
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else {
            Self.cache[bundleID] = .some(nil)
            return nil
        }
        let name = FileManager.default.displayName(atPath: url.path).replacingOccurrences(of: ".app", with: "")
        let info = AppInfo(name: name, icon: NSWorkspace.shared.icon(forFile: url.path))
        Self.cache[bundleID] = info
        self = info
    }

    private init(name: String, icon: NSImage) {
        self.name = name
        self.icon = icon
    }
}

/// Ապակե թեմայում ֆորմաների ու ցուցակների անթափանց ֆոնը թաքցնում ենք, որ blur-ը երևա
private struct GlassAware: ViewModifier {
    @AppStorage(Preferences.themeKey) private var theme = Theme.standard.rawValue

    func body(content: Content) -> some View {
        content.scrollContentBackground(theme == Theme.glass.rawValue ? .hidden : .automatic)
    }
}

extension View {
    func glassAware() -> some View { modifier(GlassAware()) }

    func clearHistoryAlert(isPresented: Binding<Bool>, count: Int, onConfirm: @escaping () -> Void) -> some View {
        alert(L("Մաքրե՞լ ամբողջ պատմությունը", "Clear entire history?"), isPresented: isPresented) {
            Button(L("Մաքրել", "Clear"), role: .destructive, action: onConfirm)
            Button(L("Չեղարկել", "Cancel"), role: .cancel) {}
        } message: {
            Text(L("Բոլոր \(count) պատճենները կջնջվեն։ Այս գործողությունը հետ բերել հնարավոր չէ։",
                   "All \(count) clips will be deleted. This can't be undone."))
        }
    }
}
