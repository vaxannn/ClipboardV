import Foundation

enum Theme: String, CaseIterable, Identifiable {
    case standard, glass
    var id: String { rawValue }
    var title: String { self == .standard ? L("Ստանդարտ", "Standard") : L("Ապակի (blur)", "Glass (blur)") }
}

enum Language: String, CaseIterable, Identifiable {
    case en, hy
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
    static let historyLimitKey = "historyLimit"
    static let menuLimitKey = "menuLimit"
    static let retentionKey = "retentionDays"
    static let languageKey = "language"
    static let themeKey = "theme"
    static let ignoredAppsKey = "ignoredApps"
    static let saveImagesKey = "saveImages"
    static let saveScreenshotsKey = "saveScreenshots"
    static let doubleCopyKey = "doubleCopy"
    static let historyLimitRange = 50...5000
    static let menuLimitRange = 10...500

    static func registerDefaults() {
        UserDefaults.standard.register(defaults: [
            historyLimitKey: 500,
            menuLimitKey: 100,
            retentionKey: Retention.twoDays.rawValue,
            languageKey: Language.en.rawValue,
            themeKey: Theme.standard.rawValue,
            saveImagesKey: true,
            saveScreenshotsKey: true,
            doubleCopyKey: true,
            ignoredAppsKey: [String](),
        ])
    }

    /// Որքան է պահվում պատմության մեջ
    static var historyLimit: Int {
        UserDefaults.standard.integer(forKey: historyLimitKey).clamped(to: historyLimitRange)
    }

    /// Որքան է երևում մենյու բարի ցուցակում
    static var menuLimit: Int {
        UserDefaults.standard.integer(forKey: menuLimitKey).clamped(to: menuLimitRange)
    }

    static var retention: Retention {
        Retention(rawValue: UserDefaults.standard.integer(forKey: retentionKey)) ?? .twoDays
    }

    static var saveImages: Bool { UserDefaults.standard.bool(forKey: saveImagesKey) }
    static var saveScreenshots: Bool { UserDefaults.standard.bool(forKey: saveScreenshotsKey) }
    static var doubleCopy: Bool { UserDefaults.standard.bool(forKey: doubleCopyKey) }

    static var theme: Theme {
        Theme(rawValue: UserDefaults.standard.string(forKey: themeKey) ?? "") ?? .standard
    }

    static var language: Language {
        Language(rawValue: UserDefaults.standard.string(forKey: languageKey) ?? "") ?? .en
    }

    static var ignoredApps: [String] {
        get { UserDefaults.standard.stringArray(forKey: ignoredAppsKey) ?? [] }
        set { UserDefaults.standard.set(newValue, forKey: ignoredAppsKey) }
    }
}

extension Int {
    func clamped(to range: ClosedRange<Int>) -> Int { Swift.min(Swift.max(self, range.lowerBound), range.upperBound) }
}
