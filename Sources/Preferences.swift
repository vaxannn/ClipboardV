import Foundation

/// Որքան ժամանակ պահել պատճենները
enum Retention: Int, CaseIterable, Identifiable {
    case oneDay = 1, twoDays = 2, week = 7, month = 30, forever = 0

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .oneDay: "1 օր"
        case .twoDays: "2 օր"
        case .week: "1 շաբաթ"
        case .month: "1 ամիս"
        case .forever: "Միշտ"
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
    static let maxItemsRange = 10...1000

    static func registerDefaults() {
        UserDefaults.standard.register(defaults: [
            maxItemsKey: 100,
            retentionKey: Retention.twoDays.rawValue,
        ])
    }

    static var maxItems: Int {
        let v = UserDefaults.standard.integer(forKey: maxItemsKey)
        return min(max(v, maxItemsRange.lowerBound), maxItemsRange.upperBound)
    }

    static var retention: Retention {
        Retention(rawValue: UserDefaults.standard.integer(forKey: retentionKey)) ?? .twoDays
    }
}
