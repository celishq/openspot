import Foundation

public struct TimelineRecord: Identifiable, Equatable, Sendable {
    public enum Kind: Equatable, Sendable {
        case text
        case image(URL)
        case files([URL])
        case secret
        case failure
    }

    public let id: String
    public let at: Date
    public let until: Date?
    public let title: String
    public let text: String
    public let app: String
    public let icon: String?
    public let spot: String
    public let hasPicture: Bool
    public let kind: Kind

    public var picture: String? {
        hasPicture ? "timeline:\(id)" : nil
    }

    public var files: [URL] {
        switch kind {
        case .image(let file): [file]
        case .files(let files): files
        default: []
        }
    }

    init(_ entry: TimelineEntry) {
        id = entry.id
        at = entry.at
        until = entry.until
        title = entry.title
        let files = entry.files.map { URL(fileURLWithPath: $0.path) }
        kind = if entry.marks.contains(Timeline.failureTag) {
            .failure
        } else if entry.isSecret == true {
            .secret
        } else if entry.kind == .file, entry.type == .image, let file = files.first {
            .image(file)
        } else if entry.kind == .file {
            .files(files)
        } else {
            .text
        }
        text = switch kind {
        case .failure: entry.title + "\n" + entry.value
        case .secret: SecretShape.mask(entry.value)
        case .image, .files: entry.files.map { URL(fileURLWithPath: $0.original).lastPathComponent }.joined(separator: ", ")
        case .text: entry.value
        }
        app = entry.icon.flatMap { $0.hasSuffix(".app") ? URL(fileURLWithPath: $0).deletingPathExtension().lastPathComponent : nil } ?? entry.app ?? entry.spot
        icon = entry.icon.flatMap { $0.hasPrefix("/") ? $0 : nil }
        spot = entry.spot
        hasPicture = entry.pictureFile != nil
    }
}
