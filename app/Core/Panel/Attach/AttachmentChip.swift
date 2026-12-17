import Foundation

public struct AttachmentChip: Equatable, Sendable {
    public enum State: Equatable, Sendable {
        case unread
        case loading
        case ready(Thing)
        case empty(String)
        case failed(Failure)
    }

    public static let loadingSymbol = "ellipsis"

    public let source: String

    public var spot: String {
        Self.spot(of: source)
    }

    static func id(of spot: String, key: String?) -> String {
        key.map { "\(spot)#\($0)" } ?? spot
    }

    static func spot(of id: String) -> String {
        id.split(separator: "#", maxSplits: 1).first.map(String.init) ?? id
    }
    public let app: String?
    public let appName: String?
    public let icon: Icon
    public internal(set) var state: State
    public internal(set) var showsKind = false
    public internal(set) var until: Date?

    public init(source: String, app: String?, appName: String? = nil, icon: Icon, state: State) {
        self.source = source
        self.app = app
        self.appName = appName
        self.icon = icon
        self.state = state
    }

    public var value: Thing? {
        guard case .ready(let value) = state else { return nil }
        return value
    }

    public var isLoading: Bool {
        state == .loading
    }

    var isRead: Bool {
        switch state {
        case .unread, .failed: false
        case .loading, .ready, .empty: true
        }
    }
}
