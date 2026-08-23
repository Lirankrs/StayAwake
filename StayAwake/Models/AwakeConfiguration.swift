import Foundation

enum AwakeMode: String, CaseIterable, Hashable {
    case display
    case system
}

enum AwakeDuration: String, CaseIterable, Hashable {
    case indefinite
    case thirtyMinutes
    case oneHour
    case twoHours
    case untilEndOfDay

    func expirationDate(
        from startDate: Date,
        calendar: Calendar = .autoupdatingCurrent
    ) -> Date? {
        switch self {
        case .indefinite:
            return nil
        case .thirtyMinutes:
            return startDate.addingTimeInterval(30 * 60)
        case .oneHour:
            return startDate.addingTimeInterval(60 * 60)
        case .twoHours:
            return startDate.addingTimeInterval(2 * 60 * 60)
        case .untilEndOfDay:
            let startOfToday = calendar.startOfDay(for: startDate)
            return calendar.date(byAdding: .day, value: 1, to: startOfToday)
        }
    }
}
