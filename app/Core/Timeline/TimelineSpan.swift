import Foundation

struct TimelineSpan: Hashable, Sendable {
    enum Size: Hashable, Sendable {
        case part
        case day
        case week

        var unit: Calendar.Component {
            switch self {
            case .part, .day: .day
            case .week: .weekOfYear
            }
        }
    }

    enum Part: String, CaseIterable, Sendable {
        case night
        case morning
        case afternoon
        case evening
    }

    let size: Size
    let start: Date
    let parts: DayParts

    static var calendar: Calendar {
        var calendar = Calendar(identifier: .iso8601)
        calendar.timeZone = .current
        return calendar
    }

    init(size: Size, holding time: Date, parts: DayParts = DayParts()) {
        let calendar = Self.calendar
        self.size = size
        self.parts = parts
        guard size == .part else {
            start = calendar.dateInterval(of: size.unit, for: time)?.start ?? time
            return
        }
        let part = parts.part(at: calendar.component(.hour, from: time))
        start = calendar.date(byAdding: .hour, value: parts.start(of: part), to: calendar.startOfDay(for: time)) ?? time
    }

    var part: Part {
        parts.part(at: Self.calendar.component(.hour, from: start))
    }

    init?(text: String, parts: DayParts = DayParts()) {
        let calendar = Self.calendar
        let numbers = text.split(separator: "-", omittingEmptySubsequences: false)
        if numbers.count == 2, numbers[1].first == "W", let year = Int(numbers[0]), let week = Int(numbers[1].dropFirst()), (1...53).contains(week) {
            guard let start = calendar.date(from: DateComponents(weekOfYear: week, yearForWeekOfYear: year)) else { return nil }
            self.init(size: .week, holding: start, parts: parts)
            return
        }
        if numbers.count == 4, let part = Part(rawValue: String(numbers[3])), let day = TimelineSpan(text: numbers.prefix(3).joined(separator: "-")),
           let time = calendar.date(byAdding: .hour, value: parts.start(of: part), to: day.start) {
            self.init(size: .part, holding: time, parts: parts)
            return
        }
        let date = numbers.map { Int($0) }
        guard date.count == 3, let year = date[0], let month = date[1], let day = date[2], (1...12).contains(month), (1...31).contains(day) else { return nil }
        guard let start = calendar.date(from: DateComponents(year: year, month: month, day: day)), calendar.component(.day, from: start) == day else { return nil }
        self.init(size: .day, holding: start, parts: parts)
    }

    var interval: DateInterval? {
        let calendar = Self.calendar
        let end: Date? = if size == .part {
            Part.allCases.first { parts.start(of: $0) > parts.start(of: part) }.flatMap { calendar.date(byAdding: .hour, value: parts.start(of: $0), to: calendar.startOfDay(for: start)) }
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
        case .part: "\(day)-\(part.rawValue)"
        case .day: day
        case .week: "\(parts.yearForWeekOfYear ?? 0)-W\(two(parts.weekOfYear))"
        }
    }
}
