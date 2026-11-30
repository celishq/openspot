import Foundation

struct TimelineSpan: Hashable, Sendable {
    enum Size: Hashable, Sendable {
        case hour
        case part
        case day
        case week

        var unit: Calendar.Component {
            switch self {
            case .hour, .part: .hour
            case .day: .day
            case .week: .weekOfYear
            }
        }
    }

    enum Part: String, CaseIterable, Sendable {
        case night
        case morning
        case afternoon
        case evening

        var hour: Int {
            switch self {
            case .night: 0
            case .morning: 5
            case .afternoon: 12
            case .evening: 17
            }
        }

        static func holding(hour: Int) -> Part {
            allCases.last { $0.hour <= hour } ?? .night
        }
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
        guard size == .part else {
            start = calendar.dateInterval(of: size.unit, for: time)?.start ?? time
            return
        }
        let part = Part.holding(hour: calendar.component(.hour, from: time))
        start = calendar.date(byAdding: .hour, value: part.hour, to: calendar.startOfDay(for: time)) ?? time
    }

    var part: Part {
        Part.holding(hour: Self.calendar.component(.hour, from: start))
    }

    init?(text: String) {
        let calendar = Self.calendar
        let numbers = text.split(separator: "-", omittingEmptySubsequences: false)
        if numbers.count == 2, numbers[1].first == "W", let year = Int(numbers[0]), let week = Int(numbers[1].dropFirst()), (1...53).contains(week) {
            guard let start = calendar.date(from: DateComponents(weekOfYear: week, yearForWeekOfYear: year)) else { return nil }
            self.init(size: .week, holding: start)
            return
        }
        if numbers.count == 4, let part = Part(rawValue: String(numbers[3])), let day = TimelineSpan(text: numbers.prefix(3).joined(separator: "-")) {
            self.init(size: .part, holding: day.start.addingTimeInterval(TimeInterval(part.hour * 3_600)))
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
        let calendar = Self.calendar
        let end: Date? = if size == .part {
            Part.allCases.first { $0.hour > part.hour }.flatMap { calendar.date(byAdding: .hour, value: $0.hour, to: calendar.startOfDay(for: start)) }
                ?? calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: start))
        } else {
            calendar.date(byAdding: size.unit, value: 1, to: start)
        }
        return end.map { DateInterval(start: start, end: $0) }
    }

    var word: String {
        let parts = Self.calendar.dateComponents([.year, .month, .day, .hour, .weekOfYear, .yearForWeekOfYear], from: start)
        let two = { (number: Int?) in String(format: "%02d", number ?? 0) }
        let day = "\(parts.year ?? 0)-\(two(parts.month))-\(two(parts.day))"
        return switch size {
        case .hour: "\(day)T\(two(parts.hour))"
        case .part: "\(day)-\(part.rawValue)"
        case .day: day
        case .week: "\(parts.yearForWeekOfYear ?? 0)-W\(two(parts.weekOfYear))"
        }
    }
}
