import Foundation

public struct Thing: Equatable, Sendable {
    public enum Kind: String, CaseIterable, Sendable {
        case file
        case url
        case text
    }

    enum Rest: Equatable, Sendable {
        case clipboard(ClipboardCopy)
        case file(String)
    }

    public enum Payload: Equatable, Sendable {
        case files(FileKinds)
        case url(String)
        case text(String)
    }

    public let payload: Payload
    public let type: ContentType
    public let title: String?
    public let app: String?
    public let icon: Icon?
    let page: LinkPage
    let details: [TextBlock]
    let rest: Rest?

    public init(_ payload: Payload, type: ContentType? = nil, title: String? = nil, app: String? = nil, icon: Icon? = nil, page: LinkPage = LinkPage(), details: [TextBlock] = []) {
        self.init(payload, type: type, title: title, app: app, icon: icon, page: page, details: details, rest: nil)
    }

    init(_ payload: Payload, type: ContentType? = nil, title: String? = nil, app: String? = nil, icon: Icon? = nil, page: LinkPage = LinkPage(), details: [TextBlock] = [], rest: Rest? = nil) {
        self.payload = payload
        self.type = type.flatMap { $0.kind == Self.kind(of: payload) ? $0 : nil } ?? ContentType(of: payload)
        self.title = title
        self.app = app
        self.icon = icon
        self.page = page
        self.details = details
        self.rest = rest
    }

    public init(url: String, title: String? = nil, app: String? = nil, icon: Icon? = nil) {
        self.init(.url(url), title: title, app: app, icon: icon)
    }

    public init(text: String, title: String? = nil, app: String? = nil, icon: Icon? = nil) {
        self.init(.text(text), title: title, app: app, icon: icon)
    }

    public init(files: FileKinds, title: String? = nil, app: String? = nil, icon: Icon? = nil) {
        self.init(.files(files), title: title, app: app, icon: icon)
    }

    var isWhole: Bool {
        rest == nil
    }

    var copy: ClipboardCopy? {
        if case .clipboard(let copy) = rest { copy } else { nil }
    }

    func whole(from board: (any MacClipboard)?) throws -> Thing {
        switch rest {
        case nil:
            return self
        case .file(let file):
            guard let text = try? String(contentsOfFile: file, encoding: .utf8) else { throw SpotError.fault("Openspot cannot find the whole text. Copy it again.") }
            return Thing(.text(text), type: type, title: title, app: app, icon: icon, page: page, details: details)
        case .clipboard(let copy):
            guard let board else { throw SpotError.fault("This Mac has no clipboard.") }
            guard let whole = try Clipboard(board: board).whole(of: self, copy: copy) else { throw SpotError.fault(Clipboard.changed) }
            return whole
        }
    }

    var stream: any ByteStream {
        switch payload {
        case .files(let files): files.paths.first.map { FileStream($0) as any ByteStream } ?? DataStream()
        case .url(let text), .text(let text): DataStream(text)
        }
    }

    func stream(from board: (any MacClipboard)?) throws -> any ByteStream {
        guard let copy, copy.image != nil else { return try whole(from: board).stream }
        guard let board else { throw SpotError.fault("This Mac has no clipboard.") }
        guard let picture = try Clipboard(board: board).picture(of: copy) else { throw SpotError.fault(Clipboard.changed) }
        return DataStream(picture)
    }

    public var kind: Kind {
        Self.kind(of: payload)
    }

    private static func kind(of payload: Payload) -> Kind {
        switch payload {
        case .files: .file
        case .url: .url
        case .text: .text
        }
    }

    var texts: [String] {
        switch payload {
        case .files(let files): files.paths
        case .url(let url): [url]
        case .text(let text): [text]
        }
    }
}

extension Thing.Kind {
    public enum Badge: Hashable, Sendable {
        case symbol(String)
        case letter(String)
    }

    public var symbol: String {
        switch self {
        case .url: "arrow.up.right"
        case .text: "text.quote"
        case .file: "doc"
        }
    }

    public var badge: Badge {
        switch self {
        case .url: .symbol("arrow.up.right")
        case .text: .letter("T")
        case .file: .symbol("doc.fill")
        }
    }
}
