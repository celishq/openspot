import Foundation

struct TimelineSpan: Hashable, Sendable {
    enum Size: Hashable, Sendable {
        case hour
        case day
        case week
    }

    let size: Size
    let start: Date

    static var calendar: Calendar {
        var calendar = Calendar(identifier: .iso8601)
        calendar.timeZone = .current
        return calendar
    }

    init(size: Size, holding time: Date) {
        let calendar = Self.calendar
        self.size = size
        switch size {
        case .hour: start = calendar.dateInterval(of: .hour, for: time)?.start ?? time
        case .day: start = calendar.startOfDay(for: time)
        case .week: start = calendar.dateInterval(of: .weekOfYear, for: time)?.start ?? time
        }
    }

    init?(text: String) {
        let calendar = Self.calendar
        let numbers = text.split(separator: "-", omittingEmptySubsequences: false)
        if numbers.count == 2, numbers[1].first == "W", let year = Int(numbers[0]), let week = Int(numbers[1].dropFirst()), (1...53).contains(week) {
            guard let start = calendar.date(from: DateComponents(weekOfYear: week, yearForWeekOfYear: year)) else { return nil }
            self.init(size: .week, holding: start)
            return
        }
        let parts = text.split(separator: "T", omittingEmptySubsequences: false)
        guard parts.count <= 2, numbers.count == 3 else { return nil }
        let date = parts[0].split(separator: "-", omittingEmptySubsequences: false).map { Int($0) }
        guard date.count == 3, let year = date[0], let month = date[1], let day = date[2] else { return nil }
        let hour = parts.count == 2 ? Int(parts[1]) : 0
        guard let hour, (0..<24).contains(hour), (1...12).contains(month), (1...31).contains(day) else { return nil }
        let components = DateComponents(year: year, month: month, day: day, hour: hour)
        guard let start = calendar.date(from: components), calendar.component(.day, from: start) == day else { return nil }
        self.init(size: parts.count == 2 ? .hour : .day, holding: start)
    }

    var interval: DateInterval? {
        let unit: Calendar.Component = switch size {
        case .hour: .hour
        case .day: .day
        case .week: .weekOfYear
        }
        guard let end = Self.calendar.date(byAdding: unit, value: 1, to: start) else { return nil }
        return DateInterval(start: start, end: end)
    }

    var word: String {
        let parts = Self.calendar.dateComponents([.year, .month, .day, .hour, .weekOfYear, .yearForWeekOfYear], from: start)
        let two = { (number: Int?) in String(format: "%02d", number ?? 0) }
        let day = "\(parts.year ?? 0)-\(two(parts.month))-\(two(parts.day))"
        return switch size {
        case .hour: "\(day)T\(two(parts.hour))"
        case .day: day
        case .week: "\(parts.yearForWeekOfYear ?? 0)-W\(two(parts.weekOfYear))"
        }
    }
}
