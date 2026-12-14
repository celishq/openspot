import Foundation

struct SleepWatch: Equatable {
    enum Event: Equatable {
        case sleep(isHeld: Bool)
        case wake
        case dark(String)
        case lit(String)
    }

    static let settle: TimeInterval = 2
    static let cutShort: TimeInterval = 35
    static let finishLead: TimeInterval = 27
    static let poll: TimeInterval = 0.5
    static let looks: [TimeInterval] = [0.1, 0.5, 1, 2.5]
    static let hold: TimeInterval = 6

    private(set) var isFullyAwake = true
    private(set) var sleptAt: Date?
    private(set) var cutAt: Date?
    private var sawDark = false
    private var lookTimes: [Date] = []
    private var lit: [UInt32: String]

    init(lit: [MacDisplay]) {
        self.lit = Self.names(of: lit)
    }

    var finishesAt: Date? {
        cutAt?.addingTimeInterval(Self.finishLead)
    }

    mutating func lookSoon(at time: Date) {
        lookTimes = Self.looks.map(time.addingTimeInterval)
    }

    func nextLook(at time: Date) -> Date? {
        let poll = sleptAt == nil ? nil : time.addingTimeInterval(Self.poll)
        return ([poll, finishesAt, lookTimes.first] as [Date?]).compactMap { $0 }.min()
    }

    mutating func sleeps(at time: Date) -> [Event] {
        lookTimes = []
        guard isFullyAwake else { return [] }
        start(at: time)
        return [.sleep(isHeld: true)]
    }

    mutating func wakes(at time: Date, lit shown: [MacDisplay]) -> [Event] {
        isFullyAwake = true
        sleptAt = nil
        cutAt = nil
        return [.wake] + changes(to: shown)
    }

    mutating func looks(at time: Date, lit shown: [MacDisplay], idle: TimeInterval) -> [Event] {
        lookTimes.removeAll { $0 <= time }
        if let cut = cutAt, time >= cut.addingTimeInterval(Self.finishLead) {
            cutAt = nil
            if !Self.hadInput(elapsed: time.timeIntervalSince(cut), idle: idle) {
                start(at: time)
                return [.sleep(isHeld: false)]
            }
        }
        if let slept = sleptAt {
            let elapsed = time.timeIntervalSince(slept)
            guard isBack(elapsed: elapsed, isLit: !shown.isEmpty, idle: idle) else { return [] }
            sleptAt = nil
            cutAt = elapsed < Self.finishLead ? slept : nil
            isFullyAwake = true
        }
        return changes(to: shown)
    }

    static func hadInput(elapsed: TimeInterval, idle: TimeInterval) -> Bool {
        idle < elapsed - settle
    }

    private mutating func start(at time: Date) {
        isFullyAwake = false
        sleptAt = time
        cutAt = nil
        sawDark = false
        lit = [:]
    }

    private mutating func isBack(elapsed: TimeInterval, isLit: Bool, idle: TimeInterval) -> Bool {
        if !isLit { sawDark = true }
        guard elapsed >= Self.settle else { return false }
        if elapsed <= Self.cutShort, isLit, sawDark { return true }
        return Self.hadInput(elapsed: elapsed, idle: idle)
    }

    private mutating func changes(to shown: [MacDisplay]) -> [Event] {
        let next = Self.names(of: shown)
        let gone = lit.filter { next[$0.key] == nil }.sorted { $0.key < $1.key }.map { Event.dark($0.value) }
        let come = next.filter { lit[$0.key] == nil }.sorted { $0.key < $1.key }.map { Event.lit($0.value) }
        lit = next
        return gone + come
    }

    private static func names(of displays: [MacDisplay]) -> [UInt32: String] {
        Dictionary(displays.filter { !$0.isAsleep }.map { ($0.id, $0.name) }) { first, _ in first }
    }
}
