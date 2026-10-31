import Foundation

enum Language: String, CaseIterable, Identifiable {
    case hy, en
    var id: String { rawValue }
    var title: String { self == .hy ? "Հայերեն" : "English" }
}

/// Տեքստ ընթացիկ լեզվով՝ L("հայերեն", "English")
func L(_ hy: String, _ en: String) -> String {
    Preferences.language == .en ? en : hy
}

/// Որքան ժամանակ պահել պատճենները
enum Retention: Int, CaseIterable, Identifiable {
    case oneDay = 1, twoDays = 2, week = 7, month = 30, forever = 0

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .oneDay: L("1 օր", "1 day")
        case .twoDays: L("2 օր", "2 days")
        case .week: L("1 շաբաթ", "1 week")
        case .month: L("1 ամիս", "1 month")
        case .forever: L("Միշտ", "Forever")
        }
    }

    /// Ամենահին թույլատրելի ամսաթիվը, կամ nil, եթե սահմանափակում չկա
    func cutoff(from now: Date = Date()) -> Date? {
        rawValue == 0 ? nil : now.addingTimeInterval(-Double(rawValue) * 86_400)
    }
}

enum Preferences {
    static let maxItemsKey = "maxItems"
    static let retentionKey = "retentionDays"
    static let languageKey = "language"
    static let ignoredAppsKey = "ignoredApps"
    static let saveImagesKey = "saveImages"
    static let saveScreenshotsKey = "saveScreenshots"
    static let doubleCopyKey = "doubleCopy"
    static let maxImagesKey = "maxImages"
    static let maxItemsRange = 10...1000
    static let maxImagesRange = 5...200

    static func registerDefaults() {
        UserDefaults.standard.register(defaults: [
            maxItemsKey: 100,
            retentionKey: Retention.twoDays.rawValue,
            languageKey: Language.hy.rawValue,
            saveImagesKey: true,
            saveScreenshotsKey: true,
            doubleCopyKey: true,
            maxImagesKey: 30,
            // Գաղտնաբառեր պահող համակարգային ծրագրեր
            ignoredAppsKey: ["com.apple.keychainaccess", "com.apple.Passwords"],
        ])
    }

    static var maxItems: Int {
        let v = UserDefaults.standard.integer(forKey: maxItemsKey)
        return min(max(v, maxItemsRange.lowerBound), maxItemsRange.upperBound)
    }

    static var retention: Retention {
        Retention(rawValue: UserDefaults.standard.integer(forKey: retentionKey)) ?? .twoDays
    }

    static var maxImages: Int {
        let v = UserDefaults.standard.integer(forKey: maxImagesKey)
        return min(max(v, maxImagesRange.lowerBound), maxImagesRange.upperBound)
    }

    static var saveImages: Bool { UserDefaults.standard.bool(forKey: saveImagesKey) }
    static var saveScreenshots: Bool { UserDefaults.standard.bool(forKey: saveScreenshotsKey) }
    static var doubleCopy: Bool { UserDefaults.standard.bool(forKey: doubleCopyKey) }

    static var language: Language {
        Language(rawValue: UserDefaults.standard.string(forKey: languageKey) ?? "") ?? .hy
    }

    static var ignoredApps: [String] {
        get { UserDefaults.standard.stringArray(forKey: ignoredAppsKey) ?? [] }
        set { UserDefaults.standard.set(newValue, forKey: ignoredAppsKey) }
    }
}
