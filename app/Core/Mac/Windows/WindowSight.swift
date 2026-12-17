import Foundation

public struct WindowSight: Equatable, Sendable {
    public struct Seen: Equatable, Sendable {
        let id: UInt32
        let title: String?
        let isMinimized: Bool
        let kind: WindowKind

        public init(id: UInt32, title: String?, isMinimized: Bool, kind: WindowKind) {
            self.id = id
            self.title = title
            self.isMinimized = isMinimized
            self.kind = kind
        }
    }

    private let app: String
    private let isHidden: Bool
    private let seen: [Seen]
    private let elsewhere: [UInt32]

    public init(app: String, isHidden: Bool, seen: [Seen], elsewhere: [UInt32]) {
        self.app = app
        self.isHidden = isHidden
        self.seen = seen
        self.elsewhere = elsewhere
    }

    public func open(after past: WindowPast) -> [MacWindow] {
        let here = seen.filter { $0.kind != .other }.map { window in
            MacWindow(id: window.id, app: app, title: window.title.flatMap { $0.isEmpty ? nil : $0 }, state: window.isMinimized ? .minimized : isHidden ? .hidden : .shown)
        }
        let known = Set(seen.map(\.id))
        let away = elsewhere.filter { !known.contains($0) && !past.holds($0) }.map { MacWindow(id: $0, app: app, state: .elsewhere) }
        return here + away
    }
}
