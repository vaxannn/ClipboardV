import Foundation
import CoreServices

/// Հետևում է սքրինշոթների թղթապանակներին (macOS և CleanShot X) FSEvents-ով։
/// Համակարգն ինքն է տեղեկացնում նոր ֆայլերի մասին, այնպես որ պարապ ժամանակ ռեսուրս չի ծախսում։
final class ScreenshotWatcher: @unchecked Sendable {
    struct Shot {
        let url: URL
        let source: String
    }

    static let cleanShotID = "pl.maketheweb.cleanshotx"
    static let systemScreenshotID = "com.apple.screenshot.launcher"

    private var stream: FSEventStreamRef?
    private let queue = DispatchQueue(label: "ClipboardV.screenshots", qos: .utility)
    private let onShot: @Sendable (Shot) -> Void
    private var seen = Set<String>()
    private let cleanShotMedia: String
    private let startedAt = Date()

    init(onShot: @escaping @Sendable (Shot) -> Void) {
        self.onShot = onShot
        cleanShotMedia = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/CleanShot/media").path
    }

    /// macOS-ի սքրինշոթների թղթապանակը (կարգավորվում է ⇧⌘5 → Options-ում), լռելյայն՝ Desktop
    static func systemScreenshotFolder() -> String {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let d = UserDefaults(suiteName: "com.apple.screencapture")
        let raw = d?.string(forKey: "location") ?? "~/Desktop"
        return (raw as NSString).expandingTildeInPath.replacingOccurrences(of: "~", with: home)
    }

    func start() {
        stop()
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let paths = Set([cleanShotMedia, Self.systemScreenshotFolder(), home + "/Desktop"])
            .filter { FileManager.default.fileExists(atPath: $0) }
        guard !paths.isEmpty else { return }

        var ctx = FSEventStreamContext(version: 0, info: Unmanaged.passUnretained(self).toOpaque(),
                                       retain: nil, release: nil, copyDescription: nil)
        let callback: FSEventStreamCallback = { _, info, count, paths, flags, _ in
            guard let info else { return }
            let watcher = Unmanaged<ScreenshotWatcher>.fromOpaque(info).takeUnretainedValue()
            let list = Unmanaged<CFArray>.fromOpaque(paths).takeUnretainedValue() as! [String]
            for i in 0..<count {
                watcher.handle(path: list[i], flags: flags[i])
            }
        }
        let flags = UInt32(kFSEventStreamCreateFlagFileEvents | kFSEventStreamCreateFlagUseCFTypes | kFSEventStreamCreateFlagIgnoreSelf)
        guard let s = FSEventStreamCreate(nil, callback, &ctx, Array(paths) as CFArray,
                                          FSEventStreamEventId(kFSEventStreamEventIdSinceNow), 0.3, flags) else { return }
        FSEventStreamSetDispatchQueue(s, queue)
        FSEventStreamStart(s)
        stream = s
    }

    func stop() {
        guard let s = stream else { return }
        FSEventStreamStop(s)
        FSEventStreamInvalidate(s)
        FSEventStreamRelease(s)
        stream = nil
    }

    private func handle(path: String, flags: FSEventStreamEventFlags) {
        let isFile = flags & UInt32(kFSEventStreamEventFlagItemIsFile) != 0
        let created = flags & UInt32(kFSEventStreamEventFlagItemCreated | kFSEventStreamEventFlagItemRenamed) != 0
        guard isFile, created, !seen.contains(path) else { return }

        let url = URL(fileURLWithPath: path)
        let name = url.lastPathComponent
        guard !name.hasPrefix("."), ImageProcessing.isImageFile(url) else { return }

        let source: String
        if path.hasPrefix(cleanShotMedia) || name.hasPrefix("CleanShot ") {
            source = Self.cleanShotID
        } else if Self.isScreenCapture(path) {
            source = Self.systemScreenshotID
        } else {
            return
        }

        seen.insert(path)
        // Ֆայլը կարող է դեռ գրվել, մի պահ սպասում ենք
        queue.asyncAfter(deadline: .now() + 0.4) { [onShot] in
            guard let attrs = try? FileManager.default.attributesOfItem(atPath: path),
                  let size = attrs[.size] as? Int, size > 0, size <= ImageProcessing.maxBytes else { return }
            onShot(Shot(url: url, source: source))
        }
    }

    /// macOS-ը սքրինշոթներին կցում է kMDItemIsScreenCapture նշումը
    private static func isScreenCapture(_ path: String) -> Bool {
        getxattr(path, "com.apple.metadata:kMDItemIsScreenCapture", nil, 0, 0, 0) > 0
    }
}
