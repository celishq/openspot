import Foundation

public struct MacWindow: Equatable, Sendable {
    public enum State: String, Sendable {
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

    var block: String {
        let fields = [("item", String(id)), ("app", app), ("title", title), ("state", state.rawValue)]
        return TextBlock(fields: fields.compactMap { key, value in value.map { TextBlock.Field(key: key, value: $0) } }).text + "\n"
    }
}
