import Foundation

public struct SpotTimers: Equatable, Sendable {
    static let limit = 1000
    static let valueLimit = 4096

    public private(set) var list: [SpotTimer] = []
    let file: KeptFile<[SpotTimer]>

    init(file: URL?) {
        self.file = KeptFile(url: file)
    }

    mutating func read() {
        if let read = file.read(or: []) { list = read }
    }

    func write() {
        file.write(list)
    }

    func next(holding off: Set<String>) -> Date? {
        list.filter { !off.contains($0.spot) }.compactMap(\.at).min()
    }

    func of(_ spot: String) -> [SpotTimer] {
        list.filter { $0.spot == spot }.sorted { ($0.at ?? .distantFuture) < ($1.at ?? .distantFuture) }
    }

    mutating func add(_ timer: SpotTimer) -> String? {
        if timer.inputs.reduce(0, { $0 + $1.name.utf8.count + $1.value.utf8.count }) > Self.valueLimit {
            return "A timer's value holds at most 4 KB."
        }
        if let index = list.firstIndex(where: { $0.id == timer.id && $0.spot == timer.spot }) {
            list[index] = timer
            return nil
        }
        if of(timer.spot).count >= Self.limit { return "A spot holds at most \(Self.limit) timers. Remove one with `openspot timer remove <id>`, then add again." }
        list.append(timer)
        return nil
    }

    mutating func remove(_ id: String, of spot: String) -> Bool {
        guard let index = list.firstIndex(where: { $0.id == id && $0.spot == spot }) else { return false }
        list.remove(at: index)
        return true
    }

    mutating func takeDue(at time: Date, holding off: Set<String>) -> [SpotTimer] {
        let isDue: (SpotTimer) -> Bool = { timer in !off.contains(timer.spot) && timer.at.map { $0 <= time } == true }
        let due = list.filter(isDue)
        if !due.isEmpty { list.removeAll(where: isDue) }
        return due.sorted { ($0.at ?? .distantFuture) < ($1.at ?? .distantFuture) }
    }
}
