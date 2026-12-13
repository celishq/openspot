import CoreGraphics
import Foundation

public final class LiveMediaShelf: @unchecked Sendable {
    public typealias Show = @Sendable (LiveFrame?) -> Void

    public struct Key: Hashable, Sendable {
        public let spot: String
        public let name: String

        public init(spot: String, name: String) {
            self.spot = spot
            self.name = name
        }
    }

    public static let frameLimit = 16 << 20
    static let playLimit = 8

    private let lock = NSLock()
    private var plays: [Key: LivePlay] = [:]
    private var watchers: [Key: [UUID: Show]] = [:]
    private var views: [String: String] = [:]

    public init() {}

    public static func isLive(_ source: String) -> Bool {
        !source.contains(".") && !source.contains("/")
    }

    public func spot(ofView source: String) -> String? {
        lock.withLock { views[source] }
    }

    func take(views spots: [Spot]) {
        let views = Dictionary(spots.flatMap { spot in spot.views.values.map { ($0, spot.id) } }) { first, _ in first }
        lock.withLock { self.views = views }
    }

    public func watch(_ key: Key, show: @escaping Show) -> UUID {
        let id = UUID()
        let add = { self.lock.withLock { self.watchers[key, default: [:]][id] = show } }
        guard let play = lock.withLock({ plays[key] }) else {
            add()
            return id
        }
        play.join(show, adding: add)
        play.wake()
        return id
    }

    public func unwatch(_ key: Key, _ id: UUID) {
        lock.withLock {
            watchers[key]?[id] = nil
            if watchers[key]?.isEmpty == true { watchers[key] = nil }
        }
    }

    func open(_ key: Key) -> LivePlay? {
        let play = LivePlay(key: key, limit: Self.frameLimit) { [weak self] in self?.shows(of: key) ?? [] }
        let (isOpen, older) = lock.withLock {
            let older = plays[key]
            guard older != nil || plays.keys.count(where: { $0.spot == key.spot }) < Self.playLimit else { return (false, older) }
            plays[key] = play
            return (true, older)
        }
        older?.end()
        return isOpen ? play : nil
    }

    func close(_ play: LivePlay) {
        let shows = lock.withLock {
            guard plays[play.key] === play else { return [Show]() }
            plays[play.key] = nil
            return watchers[play.key].map { Array($0.values) } ?? []
        }
        play.end()
        shows.forEach { $0(nil) }
    }

    private func shows(of key: Key) -> [Show] {
        lock.withLock { watchers[key].map { Array($0.values) } ?? [] }
    }
}
