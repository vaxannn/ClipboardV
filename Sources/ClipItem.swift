import Foundation

struct ImageInfo: Codable, Equatable {
    /// Ֆայլի անունը images/ թղթապանակում
    let file: String
    let width: Int
    let height: Int
    /// SHA-256՝ կրկնությունները ճանաչելու համար
    let hash: String
    /// Ֆայլի անունը (օր.՝ «CleanShot 2026-10-31 at 22.30.12»), եթե հայտնի է
    var name: String?

    /// «…@2x.png» → «…»
    static func displayName(from url: URL) -> String {
        var name = url.deletingPathExtension().lastPathComponent
        for suffix in ["@2x", "@3x"] where name.hasSuffix(suffix) { name.removeLast(suffix.count) }
        return name
    }
}

struct ClipItem: Codable, Identifiable, Equatable {
    let id: UUID
    /// Նկարի դեպքում դատարկ է
    let text: String
    var date: Date
    /// Ծրագիրը, որից պատճենվել է (bundle identifier)
    var source: String?
    var image: ImageInfo?

    var isImage: Bool { image != nil }
}
