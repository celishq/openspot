import Foundation

public struct Moment: Equatable, Sendable {
    public let date: Date
    public let hasTime: Bool
    public var seconds: Int?

    public func at(morning: Int, in calendar: Calendar) -> Date {
        hasTime ? date : calendar.date(byAdding: .minute, value: morning, to: calendar.startOfDay(for: date)) ?? date
    }

    public func block(in zone: TimeZone, choices: TimeChoices = TimeChoices()) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        let two = { (number: Int?) in String(format: "%02d", number ?? 0) }
        let day = String(format: "%04d", parts.year ?? 0) + "-\(two(parts.month))-\(two(parts.day))"
        let item = hasTime ? "\(day) \(two(parts.hour)):\(two(parts.minute))" : day
        let iso = ISO8601DateFormatter()
        iso.timeZone = zone
        return "item=\(item)\ntime=\(hasTime)\nat=\(iso.string(from: at(morning: choices.morning, in: calendar)))\n" + (seconds.map { "seconds=\($0)\n" } ?? "")
    }
}
