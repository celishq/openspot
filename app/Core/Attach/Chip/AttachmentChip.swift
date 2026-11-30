import Foundation

public struct AttachmentChip: Equatable, Sendable {
    public enum Look: Hashable, Sendable {
        case file(FileIcon)
        case symbol(String)
        case glyph(String)
        case color(String)

        public init(_ icon: Icon) {
            switch icon {
            case .symbol(let name): self = .symbol(name)
            case .image(let path): self = .file(.image(path))
            case .file(let path): self = .file(FileIcon(path: path))
            case .glyph(let text): self = .glyph(text)
            case .color(let hex): self = .color(hex)
            }
        }

        var isSymbol: Bool {
            if case .symbol = self { true } else { false }
        }
    }

    public enum State: Equatable, Sendable {
        case unread
        case loading
        case ready(Subject)
        case empty(String)
        case failed(Failure)
    }

    public static let loadingSymbol = "ellipsis"

    public let id: String
    public let source: String
    public let app: String?
    public let appName: String?
    public let look: Look
    public internal(set) var state: State {
        didSet { details = Self.details(of: self) }
    }
    public private(set) var details: AttachmentDetails?
    public internal(set) var showsKind = false

    public init(source: String, index: Int = 0, app: String?, appName: String? = nil, look: Look, state: State) {
        id = index == 0 ? source : "\(source)#\(index)"
        self.source = source
        self.app = app
        self.appName = appName
        self.look = look
        self.state = state
        details = Self.details(of: self)
    }

    private static func details(of chip: AttachmentChip) -> AttachmentDetails? {
        chip.value.map { AttachmentDetails($0) } ?? AttachmentDetails(state: chip)
    }

    public var value: Subject? {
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
