import Foundation

struct DayParts: Hashable, Sendable {
    var morning = 5
    var afternoon = 12
    var evening = 17

    init() {}

    init?(text: String) {
        let hours = text.split(separator: ",").map { Int($0.trimmingCharacters(in: .whitespaces)) }
        guard hours.count == 3, let morning = hours[0], let afternoon = hours[1], let evening = hours[2], 0 < morning, morning < afternoon, afternoon < evening, evening < 24 else { return nil }
        self.morning = morning
        self.afternoon = afternoon
        self.evening = evening
    }

    func start(of part: TimelineSpan.Part) -> Int {
        switch part {
        case .night: 0
        case .morning: morning
        case .afternoon: afternoon
        case .evening: evening
        }
    }

    func part(at hour: Int) -> TimelineSpan.Part {
        TimelineSpan.Part.allCases.last { start(of: $0) <= hour } ?? .night
    }
}
