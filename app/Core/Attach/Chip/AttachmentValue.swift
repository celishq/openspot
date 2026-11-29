import Foundation

public struct AttachmentValue: Equatable, Sendable {
    public enum Kind: String, CaseIterable, Sendable {
        case file
        case url
        case text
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
    let details: [TextBlock]
    let wholeCopy: ClipboardCopy?
    let textFile: String?

    public init(_ payload: Payload, type: ContentType? = nil, title: String? = nil, app: String? = nil, icon: Icon? = nil, details: [TextBlock] = []) {
        self.init(payload, type: type, title: title, app: app, icon: icon, details: details, wholeCopy: nil)
    }

    init(_ payload: Payload, type: ContentType? = nil, title: String? = nil, app: String? = nil, icon: Icon? = nil, details: [TextBlock] = [], wholeCopy: ClipboardCopy? = nil, textFile: String? = nil) {
        self.payload = payload
        self.type = type.flatMap { $0.kind == Self.kind(of: payload) ? $0 : nil } ?? ContentType(of: payload)
        self.title = title
        self.app = app
        self.icon = icon
        self.details = details
        self.wholeCopy = wholeCopy
        self.textFile = textFile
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
        wholeCopy == nil && textFile == nil
    }

    func whole(from board: (any MacClipboard)?) throws -> AttachmentValue {
        if let textFile {
            guard let text = try? String(contentsOfFile: textFile, encoding: .utf8) else { throw SpotError.fault("Openspot cannot find the whole text. Copy it again.") }
            return AttachmentValue(.text(text), type: type, title: title, app: app, icon: icon, details: details)
        }
        guard let wholeCopy else { return self }
        guard let board else { throw SpotError.fault("This Mac has no clipboard.") }
        guard let whole = try Clipboard(board: board).whole(of: self, copy: wholeCopy) else { throw SpotError.fault(Clipboard.changed) }
        return whole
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

extension AttachmentValue.Kind {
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

    public var captionSymbol: String {
        self == .text ? "textformat" : symbol
    }

    public var badge: Badge {
        switch self {
        case .url: .symbol("arrow.up.right")
        case .text: .letter("T")
        case .file: .symbol("doc.fill")
        }
    }
}
