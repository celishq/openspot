import Foundation

public struct TimeChoices: Equatable, Sendable {
    public var morning: Int
    public var evening: Int
    public var later: Int
    public var weekend: Int

    public init(morning: Int = 480, evening: Int = 1140, later: Int = 3, weekend: Int = 7) {
        self.morning = morning
        self.evening = evening
        self.later = later
        self.weekend = weekend
    }

    init?(morning: String?, evening: String?, later: String?, weekend: String?) {
        self.init()
        if let morning {
            guard let minutes = Self.minutes(of: morning) else { return nil }
            self.morning = minutes
        }
        if let evening {
            guard let minutes = Self.minutes(of: evening) else { return nil }
            self.evening = minutes
        }
        if let later {
            guard let hours = Int(later), hours > 0 else { return nil }
            self.later = hours
        }
        if let weekend {
            guard let day = Self.weekday(of: weekend) else { return nil }
            self.weekend = day
        }
    }

    private static func minutes(of clock: String) -> Int? {
        let parts = clock.split(separator: ":")
        guard parts.count == 2, let hour = Int(parts[0]), let minute = Int(parts[1]), (0..<24).contains(hour), (0..<60).contains(minute) else { return nil }
        return hour * 60 + minute
    }

    private static func weekday(of name: String) -> Int? {
        switch name.lowercased() {
        case "saturday": 7
        case "sunday": 1
        default: nil
        }
    }
}
