import AppKit
import Combine

/// Պատմության պահոց՝ հիշողության մեջ, սկավառակին գրվում է ուշացումով ու ատոմար
@MainActor
final class ClipboardStore: ObservableObject {
    @Published private(set) var items: [ClipItem] = []

    /// Չափազանց մեծ տեքստերը (օր.՝ ամբողջ log ֆայլ) չենք պահում
    static let maxTextLength = 200_000

    private let fileURL: URL
    let imagesDir: URL
    /// Մանրապատկերները թաքնված ենթաթղթապանակում են, որ Finder-ում չխանգարեն
    private let thumbsDir: URL
    private let thumbnails = NSCache<NSString, NSImage>()
    private let ioQueue = DispatchQueue(label: "ClipboardV.io", qos: .utility)
    private var pendingSave: DispatchWorkItem?

    init() {
        let dir: URL
        if let i = CommandLine.arguments.firstIndex(of: "--data-dir"), CommandLine.arguments.count > i + 1 {
            dir = URL(fileURLWithPath: CommandLine.arguments[i + 1], isDirectory: true)
        } else {
            dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
                .appendingPathComponent("ClipboardV", isDirectory: true)
        }
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true,
                                                 attributes: [.posixPermissions: 0o700])
        fileURL = dir.appendingPathComponent("history.json")
        imagesDir = dir.appendingPathComponent("images", isDirectory: true)
        thumbsDir = imagesDir.appendingPathComponent(".thumbs", isDirectory: true)
        try? FileManager.default.createDirectory(at: thumbsDir, withIntermediateDirectories: true,
                                                 attributes: [.posixPermissions: 0o700])
        Self.migrateThumbnails(from: imagesDir, to: thumbsDir)
        load()
        prune()
        removeOrphanFiles()
    }

    func add(_ text: String, source: String? = nil) {
        guard text.utf16.count <= Self.maxTextLength else { return }
        if let first = items.first, first.text == text { return }
        items.removeAll { $0.text == text }
        items.insert(ClipItem(id: UUID(), text: text, date: Date(), source: source), at: 0)
        prune(notify: false)
        changed()
    }

    /// Նկարը պատրաստվում ու գրվում է ֆոնում, հետո ավելանում ցուցակին
    func addImage(_ raw: Data, source: String?, name: String? = nil, completion: ((Bool) -> Void)? = nil) {
        guard Preferences.saveImages else { completion?(false); return }
        let dir = imagesDir
        let thumbs = thumbsDir
        ioQueue.async {
            guard let p = ImageProcessing.prepare(raw) else {
                DispatchQueue.main.async { completion?(false) }
                return
            }
            // Կարդացվող անուն՝ «CleanShot 2026-10-31 at 22.30.12 4F2A9C1E.png»
            let base = "\(Self.safeFileName(name ?? "Image")) \(UUID().uuidString.prefix(8))"
            let file = "\(base).\(p.ext)"
            let url = dir.appendingPathComponent(file)
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    // Նույն նկարն արդեն կա → միայն վերև ենք բարձրացնում
                    if let existing = self.items.first(where: { $0.image?.hash == p.hash }) {
                        if existing.image?.name == nil, let name, let i = self.items.firstIndex(of: existing) {
                            self.items[i].image?.name = name
                        }
                        self.promote(self.items.first { $0.id == existing.id } ?? existing)
                        completion?(true)
                        return
                    }
                    // Նույն սքրինշոթը կարող է գալ և՛ ֆայլից, և՛ clipboard-ից՝ տարբեր կոդավորմամբ
                    if self.items.contains(where: {
                        guard let img = $0.image else { return false }
                        return img.width == p.width && img.height == p.height && Date().timeIntervalSince($0.date) < 8
                    }) {
                        completion?(true)
                        return
                    }
                    self.ioQueue.async {
                        do {
                            try p.data.write(to: url, options: .atomic)
                            try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
                            if let thumb = ImageProcessing.thumbnail(of: url) {
                                try? thumb.write(to: thumbs.appendingPathComponent("\(base).png"))
                            }
                        } catch {
                            DispatchQueue.main.async { completion?(false) }
                            return
                        }
                        DispatchQueue.main.async {
                            MainActor.assumeIsolated {
                                let info = ImageInfo(file: file, width: p.width, height: p.height, hash: p.hash, name: name)
                                self.items.insert(ClipItem(id: UUID(), text: "", date: Date(), source: source, image: info), at: 0)
                                self.prune(notify: false)
                                self.changed()
                                completion?(true)
                            }
                        }
                    }
                }
            }
        }
    }

    func imageURL(_ info: ImageInfo) -> URL { imagesDir.appendingPathComponent(info.file) }

    private func thumbURL(_ file: String) -> URL {
        thumbsDir.appendingPathComponent((file as NSString).deletingPathExtension + ".png")
    }

    private static func safeFileName(_ name: String) -> String {
        let cleaned = name.components(separatedBy: CharacterSet(charactersIn: "/:\\")).joined(separator: "-")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return String((cleaned.isEmpty ? "Image" : cleaned).prefix(80))
    }

    /// Նախկին տարբերակը մանրապատկերները պահում էր «X.thumb.png» անունով նույն թղթապանակում
    private static func migrateThumbnails(from dir: URL, to thumbs: URL) {
        let fm = FileManager.default
        for f in (try? fm.contentsOfDirectory(atPath: dir.path)) ?? [] where f.hasSuffix(".thumb.png") {
            let target = thumbs.appendingPathComponent(String(f.dropLast(".thumb.png".count)) + ".png")
            try? fm.moveItem(at: dir.appendingPathComponent(f), to: target)
        }
    }

    func thumbnail(for info: ImageInfo) -> NSImage? {
        let key = info.file as NSString
        if let cached = thumbnails.object(forKey: key) { return cached }
        guard let img = NSImage(contentsOf: thumbURL(info.file)) else { return nil }
        thumbnails.setObject(img, forKey: key)
        return img
    }

    /// Արդեն եղած տարրը բարձրացնում է վերև (երբ օգտատերը ընտրում է այն)
    func promote(_ item: ClipItem) {
        guard let idx = items.firstIndex(where: { $0.id == item.id }) else { return }
        var moved = items.remove(at: idx)
        moved.date = Date()
        items.insert(moved, at: 0)
        changed()
    }

    func remove(_ item: ClipItem) {
        remove(ids: [item.id])
    }

    func remove(ids: Set<UUID>) {
        deleteFiles(items.filter { ids.contains($0.id) })
        items.removeAll { ids.contains($0.id) }
        changed()
    }

    func clear() {
        deleteFiles(items)
        items.removeAll()
        changed()
    }

    /// Կիրառում է քանակի ու ժամկետի սահմանափակումները
    func prune(notify: Bool = true) {
        var kept = items
        if let cutoff = Preferences.retention.cutoff() {
            kept.removeAll { $0.date < cutoff }
        }
        let limit = Preferences.historyLimit
        if kept.count > limit { kept.removeLast(kept.count - limit) }
        guard kept.count != items.count else { return }
        let keptIDs = Set(kept.map(\.id))
        deleteFiles(items.filter { !keptIDs.contains($0.id) })
        items = kept
        if notify { changed() }
    }

    func flush() {
        pendingSave?.cancel()
        let data = encode()
        ioQueue.sync { Self.write(data, to: fileURL) }
    }

    // MARK: - Private

    private func deleteFiles(_ removed: [ClipItem]) {
        let files = removed.compactMap(\.image?.file)
        guard !files.isEmpty else { return }
        let urls = files.flatMap { [imagesDir.appendingPathComponent($0), thumbURL($0)] }
        for f in files { thumbnails.removeObject(forKey: f as NSString) }
        ioQueue.async {
            for url in urls { try? FileManager.default.removeItem(at: url) }
        }
    }

    /// Ֆայլեր, որոնց այլևս ոչ մի տարր չի հղվում (օր.՝ ծրագիրը փակվել է պահելու պահին)
    private func removeOrphanFiles() {
        let files = items.compactMap(\.image?.file)
        let keep = Set(files)
        let keepThumbs = Set(files.map { ($0 as NSString).deletingPathExtension + ".png" })
        let dir = imagesDir, thumbs = thumbsDir
        ioQueue.async {
            let fm = FileManager.default
            for f in (try? fm.contentsOfDirectory(atPath: dir.path)) ?? [] where !f.hasPrefix(".") && !keep.contains(f) {
                try? fm.removeItem(at: dir.appendingPathComponent(f))
            }
            for f in (try? fm.contentsOfDirectory(atPath: thumbs.path)) ?? [] where !keepThumbs.contains(f) {
                try? fm.removeItem(at: thumbs.appendingPathComponent(f))
            }
        }
    }

    private func changed() {
        scheduleSave()
    }

    private func scheduleSave() {
        pendingSave?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            let data = self.encode()
            let url = self.fileURL
            self.ioQueue.async { Self.write(data, to: url) }
        }
        pendingSave = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 1, execute: work)
    }

    private func encode() -> Data? {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .secondsSince1970
        return try? encoder.encode(items)
    }

    private nonisolated static func write(_ data: Data?, to url: URL) {
        guard let data else { return }
        do {
            try data.write(to: url, options: [.atomic])
            try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
        } catch {
            NSLog("ClipboardV: save failed: \(error)")
        }
    }

    private func load() {
        guard let data = try? Data(contentsOf: fileURL) else { return }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        items = (try? decoder.decode([ClipItem].self, from: data)) ?? []
    }
}
