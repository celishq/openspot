import Foundation

extension Clipboard {
    static func copy(before current: Subject, seen: Date, in timeline: Timeline, of spot: String, within limit: TimeInterval?, at time: Date) -> Subject? {
        var query = Timeline.Query()
        query.spots = [spot]
        query.isSession = false
        query.order = .newest
        query.limit = 3
        query.span = limit.map { DateInterval(start: time.addingTimeInterval(-$0), end: time.addingTimeInterval(1)) }
        let entries = timeline.list(query, at: time) ?? []
        guard let entry = entries.first(where: { $0.at < seen && texts(of: $0) != current.texts }) else { return nil }
        let payload: Subject.Payload = switch entry.kind {
        case .url: .url(entry.value)
        case .text: .text(entry.value)
        case .file: .files(FileKinds.Disk().read(texts(of: entry)))
        }
        return Subject(payload, title: entry.title, app: entry.app, rest: entry.textFile.map(Subject.Rest.file))
    }

    private static func texts(of entry: TimelineEntry) -> [String] {
        guard entry.kind == .file else { return [entry.value] }
        return entry.files.map { FileManager.default.fileExists(atPath: $0.original) ? $0.original : $0.path }
    }
}
