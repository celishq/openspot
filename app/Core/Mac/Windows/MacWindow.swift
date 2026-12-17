import Foundation

public struct MacWindow: Equatable, Sendable, PrintedRecord {
    public enum State: String, Encodable, Sendable {
        case shown, minimized, hidden, elsewhere
    }

    public let id: UInt32
    public let app: String
    public let title: String?
    public let state: State

    public init(id: UInt32, app: String, title: String? = nil, state: State) {
        self.id = id
        self.app = app
        self.title = title
        self.state = state
    }

    var blocks: [[(String, String?)]] {
        [[("item", String(id)), ("app", app), ("title", title), ("state", state.rawValue)]]
    }
}
