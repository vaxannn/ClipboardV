import Foundation

struct ImageInfo: Codable, Equatable {
    /// Ֆայլի անունը images/ թղթապանակում
    let file: String
    let width: Int
    let height: Int
    /// SHA-256՝ կրկնությունները ճանաչելու համար
    let hash: String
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
