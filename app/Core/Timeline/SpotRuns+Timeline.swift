import Foundation

extension SpotRuns {
    static let timelineHold: TimeInterval = 60

    func copy(before current: Subject, of spot: String, within limit: TimeInterval?) -> Subject? {
        let time = now()
        guard let age = copyAge() else { return nil }
        let seen = time.addingTimeInterval(-age)
        timelineUsed()
        var query = Timeline.Query()
        query.spots = [spot]
        query.isSession = false
        query.order = .newest
        query.limit = 3
        query.span = limit.map { DateInterval(start: time.addingTimeInterval(-$0), end: time.addingTimeInterval(1)) }
        let entries = timeline.list(query, at: time) ?? []
        guard let entry = entries.first(where: { $0.at < seen && Self.texts(of: $0) != current.texts }) else { return nil }
        let payload: Subject.Payload = switch entry.kind {
        case .url: .url(entry.value)
        case .text: .text(entry.value)
        case .file: .files(FileKinds.Disk().read(Self.texts(of: entry)))
        }
        return Subject(payload, title: entry.title, app: entry.app, rest: entry.textFile.map(Subject.Rest.file))
    }

    private static func texts(of entry: TimelineEntry) -> [String] {
        guard entry.kind == .file else { return [entry.value] }
        return entry.files.map { FileManager.default.fileExists(atPath: $0.original) ? $0.original : $0.path }
    }

    func timelineUsed() {
        timelineUse = now()
        guard let rest = timelineRest, (timelineWatch.due ?? .distantFuture) > rest else { return }
        waitTimeline(until: nil)
    }

    private var timelineRest: Date? {
        timelineUse.map { $0.addingTimeInterval(Self.timelineHold) }.flatMap { $0 > now() ? $0 : nil }
    }

    private func tendTimeline() {
        let time = now()
        let isIdle = timelineRest == nil
        let timeline = timeline
        Task.detached { [weak self] in
            let due = timeline.cut(at: time)
            if isIdle { timeline.unload() }
            await self?.waitTimeline(until: due)
        }
    }

    private func waitTimeline(until due: Date?) {
        guard !hasQuit else { return }
        timelineWatch.wait(until: [due, timelineRest].compactMap { $0 }.min(), from: now()) { [weak self] in self?.tendTimeline() }
    }

    func timelineChanged(_ spot: String, by changer: String?) {
        for reader in timeline.readers(of: spot) where reader != changer {
            guard let sheet = sheets[reader], sheet.isOpen else { continue }
            sheet.show(need: .change)
        }
    }
}
