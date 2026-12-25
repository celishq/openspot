import Foundation

struct TimelineEntry: Codable, Equatable, Sendable {
    struct File: Codable, Equatable, Sendable {
        let path: String
        let original: String
        let isKept: Bool
    }

    let id: String
    let spot: String
    let at: Date
    let kind: Thing.Kind
    let value: String
    let textFile: String?
    let files: [File]
    let title: String
    let app: String?
    let icon: String?
    let detail: String?
    let key: String?
    var session: SessionPlace?
    let bytes: Int64
    var peekFile: String?
    var forgotten: Date?
    var tags: [String]?
    var until: Date?
    var isSecret: Bool?
    var pictureFile: String?

    func moved(to spot: String, path: (String) -> String) -> TimelineEntry {
        TimelineEntry(
            id: id, spot: spot, at: at, kind: kind, value: value, textFile: textFile.map(path), files: files.map { File(path: $0.isKept ? path($0.path) : $0.path, original: $0.original, isKept: $0.isKept) },
            title: title, app: app, icon: icon, detail: detail, key: key, session: session, bytes: bytes, peekFile: peekFile.map(path), forgotten: forgotten, tags: tags, until: until, isSecret: isSecret, pictureFile: pictureFile.map(path)
        )
    }

    var marks: [String] {
        (tags ?? []) + (session == nil ? [] : [Timeline.sessionTag])
    }

    func read() -> Pasted {
        switch kind {
        case .file: .files(files.map { URL(fileURLWithPath: $0.path) })
        case .text, .url: .text(textFile.flatMap { try? String(contentsOfFile: $0, encoding: .utf8) } ?? value)
        }
    }

    var block: String {
        var fields = [TextBlock.Field(key: "item", value: id), .init(key: "title", value: title), .init(key: "spot", value: spot), .init(key: "at", value: Self.format(at)), .init(key: "kind", value: kind.rawValue), .init(key: "type", value: type.rawValue)]
        fields += kind.fields(kind == .file ? files.map(\.path) : [isSecret == true ? SecretShape.mask(value) : value])
        if isSecret == true { fields.append(.init(key: "secret", value: "true")) }
        if pictureFile != nil { fields.append(.init(key: "picture", value: "true")) }
        if let textFile { fields.append(.init(key: "text.file", value: textFile)) }
        if let app { fields.append(.init(key: "app", value: app)) }
        if let icon { fields.append(.init(key: "icon", value: icon)) }
        if let detail { fields.append(.init(key: "detail", value: detail)) }
        fields += [.init(key: "what", value: what), .init(key: "look", value: look)]
        if let key { fields.append(.init(key: "key", value: key)) }
        fields += marks.map { .init(key: "tag", value: $0) }
        if let session {
            fields.append(.init(key: "session", value: id))
            if let page = session.flow.current { fields.append(.init(key: "session.spot", value: page.spot)) }
            if let route = session.flow.current?.route { fields.append(.init(key: "session.route", value: route)) }
            fields.append(.init(key: "session.steps", value: String(session.flow.pages.count)))
            if !session.query.isEmpty { fields.append(.init(key: "session.text", value: session.query)) }
        }
        return TextBlock(fields: fields).text
    }

    var what: String {
        switch kind {
        case .url:
            return value.replacing(/^[a-zA-Z]+:\/\//, with: "").replacing(/[\/?#].*/, with: "")
        case .file:
            if files.count > 1 { return "\(files.count) files" }
            return type == .image ? "Image" : type == .video ? "Video" : "File"
        case .text:
            if textFile != nil { return "Long text" }
            let lines = value.split(separator: "\n", omittingEmptySubsequences: false).count
            return lines > 1 ? "\(lines) lines" : "\(value.count) characters"
        }
    }

    var look: String {
        if kind == .text, value.wholeMatch(of: /#([0-9a-fA-F]{3}|[0-9a-fA-F]{6})/) != nil { return value.lowercased() }
        if kind == .file, files.count == 1, type == .image || type == .video { return files[0].path }
        return icon ?? (kind == .url ? "link" : kind == .file ? "doc" : "textformat")
    }

    var type: Thing.ContentType {
        switch kind {
        case .file: Thing(files: FileKinds(files.map(\.path))).type
        case .url: .link
        case .text: Thing(text: value).type
        }
    }

    nonisolated(unsafe) private static let formatter: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.timeZone = .autoupdatingCurrent
        return formatter
    }()

    static func format(_ date: Date) -> String {
        formatter.string(from: date)
    }
}
