import Foundation

public struct OpenWindows: Equatable, Sendable {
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

    private var gone: Set<UInt32> = []

    public init() {}

    public mutating func take(_ change: WindowChange) -> AppSignal? {
        switch change {
        case .opened(let id, let kind, let app, let isNew):
            if kind == .other { gone.insert(id) } else { gone.remove(id) }
            return isNew && kind == .window ? .named(EventName.windowOpen, value: app) : nil
        case .closed(let id, let kind, let app):
            gone.insert(id)
            return kind == .window ? .named(EventName.windowClose, value: app) : nil
        }
    }

    public mutating func keep(only ids: Set<UInt32>) {
        gone.formIntersection(ids)
    }

    public func list(of app: String, isHidden: Bool, seen: [Seen], elsewhere: [UInt32]) -> [MacWindow] {
        let here = seen.filter { $0.kind != .other }.map { window in
            MacWindow(id: window.id, app: app, title: window.title.flatMap { $0.isEmpty ? nil : $0 }, state: window.isMinimized ? .minimized : isHidden ? .hidden : .shown)
        }
        let known = Set(seen.map(\.id))
        let away = elsewhere.filter { !known.contains($0) && !gone.contains($0) }.map { MacWindow(id: $0, app: app, state: .elsewhere) }
        return here + away
    }
}
