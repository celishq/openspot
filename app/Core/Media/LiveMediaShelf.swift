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
    static let streamLimit = 8

    private let lock = NSLock()
    private var streams: [Key: LiveStream] = [:]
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
        guard let stream = lock.withLock({ streams[key] }) else {
            add()
            return id
        }
        stream.join(show, adding: add)
        stream.wake()
        return id
    }

    public func unwatch(_ key: Key, _ id: UUID) {
        lock.withLock {
            watchers[key]?[id] = nil
            if watchers[key]?.isEmpty == true { watchers[key] = nil }
        }
    }

    func open(_ key: Key) -> LiveStream? {
        let stream = LiveStream(key: key, limit: Self.frameLimit) { [weak self] in self?.shows(of: key) ?? [] }
        let (isOpen, older) = lock.withLock {
            let older = streams[key]
            guard older != nil || streams.keys.count(where: { $0.spot == key.spot }) < Self.streamLimit else { return (false, older) }
            streams[key] = stream
            return (true, older)
        }
        older?.end()
        return isOpen ? stream : nil
    }

    func close(_ stream: LiveStream) {
        let shows = lock.withLock {
            guard streams[stream.key] === stream else { return [Show]() }
            streams[stream.key] = nil
            return watchers[stream.key].map { Array($0.values) } ?? []
        }
        stream.end()
        shows.forEach { $0(nil) }
    }

    private func shows(of key: Key) -> [Show] {
        lock.withLock { watchers[key].map { Array($0.values) } ?? [] }
    }
}
