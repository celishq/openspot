import Foundation
import Synchronization

final class Timeline: Sendable {
    static let keptDays = 30
    static let byteLimit: Int64 = 2 << 30
    static let entryLimit: Int64 = 25 << 20
    static let heldText = 16 << 10
    static let rowText = 2000
    static let peekLimit = 8 << 10
    static let forgottenAge: TimeInterval = 600
    static let failureTag = "failure"
    static let sessionTag = "session"
    static let pinTag = "pinned"
    static let hiddenTags: Set = [failureTag, sessionTag]
    private static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        return calendar
    }()

    struct Draft: Equatable, Sendable {
        let kind: Thing.Kind
        let values: [String]
        var title: String?
        var app: String?
        var icon: String?
        var detail: String?
        var key: String?
        var at: Date?
        var peek: [TextBlock]
        var session: SessionPlace?
        var tags: [String]

        init(kind: Thing.Kind, values: [String], title: String? = nil, app: String? = nil, icon: String? = nil, detail: String? = nil, key: String? = nil, at: Date? = nil, peek: [TextBlock] = [], tags: [String] = []) {
            self.kind = kind
            self.values = values
            self.title = title
            self.app = app
            self.icon = icon
            self.detail = detail
            self.key = key
            self.at = at
            self.peek = peek
            self.tags = tags
        }
    }

    struct Query: Equatable, Sendable {
        var spots: Set<String>?
        var text: String?
        var after: String?
        var limit: Int?
        var about: TimelineName?
        var order: Order?
        var span: DateInterval?
        var tags: [TimelineName] = []
        var untags: Set<String> = []
        var parts = DayParts()

        var folds: Bool {
            text == nil && order == nil && span == nil
        }

        mutating func narrow(to window: DateInterval) {
            span = span.map { $0.intersection(with: window) ?? DateInterval(start: window.start, duration: 0) } ?? window
        }
    }

    enum Order: String, CaseIterable, Sendable {
        case newest
        case oldest
    }

    struct Choices: Codable, Equatable, Sendable {
        var keptDays = Timeline.keptDays
        var pausedUntil: Date?
    }

    private struct Kept {
        var entries: [TimelineEntry] = []
        var search: SearchList<TimelineEntry>?
        var isRead = false
        var choices = Choices()
        var readers: [String: Set<String>?] = [:]
    }

    private let folder: URL
    private let byteLimit: Int64
    private let kept = Mutex(Kept())
    private let writes = DispatchQueue(label: "openspot.timeline")

    init(folder: URL, byteLimit: Int64 = Timeline.byteLimit) {
        self.folder = folder
        self.byteLimit = byteLimit
    }

    func keep(days: Int, at now: Date) {
        change(at: now) { $0.keptDays = days }
    }

    func pause(until time: Date?, at now: Date) {
        writes.sync { change(at: now) { $0.pausedUntil = time } }
    }

    func cut(at now: Date) -> Date? {
        kept.withLock { kept in
            read(&kept)
            cut(&kept, at: now)
            let forgotten = kept.entries.compactMap(\.forgotten).min().map { $0.addingTimeInterval(Self.forgottenAge + 1) }
            let oldest = kept.entries.filter { $0.forgotten == nil && !$0.isPinned }.map(\.at).min().map { Self.end(of: $0, days: kept.choices.keptDays) }
            return [forgotten, oldest].compactMap { $0 }.min()
        }
    }

    func unload() {
        kept.withLock { kept in
            kept.entries = []
            kept.search = nil
            kept.isRead = false
        }
    }

    var holdsEntries: Bool {
        kept.withLock { $0.isRead }
    }

    func choices() -> Choices {
        kept.withLock { kept in
            read(&kept)
            return kept.choices
        }
    }

    private func change(at now: Date, _ body: (inout Choices) -> Void) {
        kept.withLock { kept in
            read(&kept)
            let before = kept.choices
            body(&kept.choices)
            guard kept.choices != before else { return }
            KeptFile<Choices>(url: folder.appendingPathComponent("choices.json")).write(kept.choices)
            cut(&kept, at: now)
        }
    }

    func add(_ draft: Draft, of spot: String, at now: Date) throws -> TimelineEntry? {
        try kept.withLock { kept in
            read(&kept)
            if let until = kept.choices.pausedUntil, now < until { return nil }
            var id = Self.newID()
            while kept.entries.contains(where: { $0.id == id }) { id = Self.newID() }
            let at = draft.at ?? now
            var draft = draft
            let old = draft.key.flatMap { key in kept.entries.first { $0.spot == spot && $0.key == key && $0.forgotten == nil } }
            if let old, draft.app == nil {
                draft.app = old.app
                draft.icon = draft.icon ?? old.icon
            }
            if let old { draft.tags = Array(Set(draft.tags + (old.tags ?? []))).sorted() }
            let entry = try make(draft, id: id, spot: spot, at: at)
            if let old { remove([old.id], from: &kept) }
            kept.entries.append(entry)
            kept.search = nil
            append(entry)
            cut(&kept, at: now)
            return entry
        }
    }

    func add(_ draft: Draft, of spot: String, at now: Date, then done: @escaping @Sendable (TimelineEntry) -> Void) {
        writes.async { [self] in
            if let entry = try? add(draft, of: spot, at: now) { done(entry) }
        }
    }

    func list(_ query: Query, at now: Date) -> [TimelineEntry]? {
        kept.withLock { kept in
            read(&kept)
            cut(&kept, at: now)
            let found = kept.entries.filter { entry in
                entry.forgotten == nil
                    && query.spots.map { $0.contains(entry.spot) } != false
                    && query.about.map { about in about.matches(entry.spot) || entry.session?.flow.pages.contains { about.matches($0.spot) } == true } != false
                    && query.span.map { entry.at >= $0.start && entry.at < $0.end } != false
                    && query.tags.allSatisfy { tag in entry.marks.contains(where: tag.matches) }
                    && query.untags.isDisjoint(with: entry.marks)
                    && (query.about?.matches(entry.spot) == true || Self.hiddenTags.intersection(entry.marks).allSatisfy { tag in query.tags.contains { $0.matches(tag) } })
            }
            var sorted = found.sorted { query.order == .oldest ? $0.at < $1.at : $0.at > $1.at }
            let text = SearchQuery(text: query.text ?? "")
            if !text.text.isEmpty {
                let search = kept.search ?? SearchList(kept.entries.sorted { $0.at > $1.at }) {
                    SearchText(title: $0.title, subtitle: $0.value, keywords: [$0.app].compactMap { $0 } + $0.files.map { ($0.original as NSString).lastPathComponent })
                }
                kept.search = search
                let byID = Dictionary(uniqueKeysWithValues: sorted.map { ($0.id, $0) })
                let matched = search.matching(text).compactMap { byID[$0.id] }
                if query.order != nil {
                    let ids = Set(matched.map(\.id))
                    sorted = sorted.filter { ids.contains($0.id) }
                } else {
                    sorted = matched.enumerated().map { (Self.shownDay(of: $0.element.at), $0.offset, $0.element) }
                        .sorted { $0.0 != $1.0 ? $0.0 > $1.0 : $0.1 < $1.1 }
                        .map(\.2)
                }
            }
            if let after = query.after {
                guard let at = sorted.firstIndex(where: { $0.id == after }) else { return nil }
                sorted = Array(sorted[sorted.index(after: at)...])
            }
            return query.limit.map { Array(sorted.prefix($0)) } ?? sorted
        }
    }

    func entry(_ id: String) -> TimelineEntry? {
        kept.withLock { kept in
            read(&kept)
            return kept.entries.first { $0.id == id }
        }
    }

    func sessions(of spot: String, before: Date?, limit: Int) -> [TimelineEntry] {
        let place = folder.appendingPathComponent(Self.folderName(of: spot), isDirectory: true)
        let files = ((try? FileManager.default.contentsOfDirectory(at: place, includingPropertiesForKeys: nil)) ?? [])
            .filter { $0.pathExtension == "jsonl" }
            .sorted { $0.lastPathComponent > $1.lastPathComponent }
        let last = before.map { fileDay(of: $0) }
        let decoder = JSONDecoder()
        var found: [TimelineEntry] = []
        for file in files where last.map({ file.deletingPathExtension().lastPathComponent <= $0 }) ?? true {
            guard let data = try? Data(contentsOf: file) else { continue }
            let entries = data.split(separator: UInt8(ascii: "\n")).compactMap { try? decoder.decode(TimelineEntry.self, from: $0) }
            found += entries.filter { entry in entry.session != nil && entry.forgotten == nil && (before.map { entry.at < $0 } ?? true) }.sorted { $0.at > $1.at }
            if found.count >= limit { break }
        }
        return Array(found.prefix(limit))
    }

    func forget(_ id: String, at now: Date) -> TimelineEntry? {
        mark(id, forgotten: now)
    }

    func restore(_ id: String) -> TimelineEntry? {
        mark(id, forgotten: nil)
    }

    func tag(_ id: String, _ tag: String, isOn: Bool) -> TimelineEntry? {
        kept.withLock { kept in
            read(&kept)
            guard let index = kept.entries.firstIndex(where: { $0.id == id && $0.forgotten == nil }) else { return nil }
            var tags = (kept.entries[index].tags ?? []).filter { $0 != tag }
            if isOn { tags.append(tag) }
            kept.entries[index].tags = tags.isEmpty ? nil : tags
            kept.search = nil
            let entry = kept.entries[index]
            write(day: fileDay(of: entry.at), of: entry.spot, kept.entries)
            return entry
        }
    }

    func note(reader: String, of spots: Set<String>?) {
        kept.withLock { _ = $0.readers.updateValue(spots, forKey: reader) }
    }

    func drop(reader: String) {
        kept.withLock { _ = $0.readers.removeValue(forKey: reader) }
    }

    func readers(of spot: String) -> [String] {
        kept.withLock { kept in kept.readers.filter { $0.value.map { $0.contains(spot) } ?? true }.map(\.key).sorted() }
    }

    private func mark(_ id: String, forgotten: Date?) -> TimelineEntry? {
        kept.withLock { kept in
            read(&kept)
            guard let index = kept.entries.firstIndex(where: { $0.id == id }), (kept.entries[index].forgotten == nil) == (forgotten != nil) else { return nil }
            kept.entries[index].forgotten = forgotten
            let entry = kept.entries[index]
            write(day: fileDay(of: entry.at), of: entry.spot, kept.entries)
            return entry
        }
    }

    private func make(_ draft: Draft, id: String, spot: String, at: Date) throws -> TimelineEntry {
        let place = blobs(of: spot, day: fileDay(of: at)).appendingPathComponent(id, isDirectory: true)
        var value = ""
        var textFile: String?
        var files: [TimelineEntry.File] = []
        var bytes: Int64 = 0
        switch draft.kind {
        case .text, .url:
            let text = draft.values.first ?? ""
            bytes = Int64(text.utf8.count)
            if text.utf8.count > Self.rowText {
                let file = place.appendingPathComponent("text.txt")
                try FileManager.default.createDirectory(at: place, withIntermediateDirectories: true)
                try Data(text.utf8).write(to: file, options: .atomic)
                textFile = file.path
            }
            value = text.utf8.count > Self.heldText ? String(decoding: Data(text.utf8).prefix(Self.heldText), as: UTF8.self) : text
        case .file:
            for path in draft.values {
                let file = keep(path, in: place)
                if file.isKept { bytes += Self.size(of: URL(fileURLWithPath: file.path)) }
                files.append(file)
            }
        }
        var peekFile: String?
        if !draft.peek.isEmpty {
            let text = keep(draft.peek, of: id, in: place)
            let file = place.appendingPathComponent("peek.frame")
            try FileManager.default.createDirectory(at: place, withIntermediateDirectories: true)
            try Data(text.utf8).write(to: file, options: .atomic)
            peekFile = file.path
            bytes += Int64(text.utf8.count)
        }
        return TimelineEntry(
            id: id, spot: spot, at: at, kind: draft.kind, value: value, textFile: textFile, files: files, title: draft.title ?? Self.title(of: draft),
            app: draft.app, icon: draft.icon, detail: draft.detail, key: draft.key, session: draft.session, bytes: bytes, peekFile: peekFile, forgotten: nil, tags: draft.tags.isEmpty ? nil : draft.tags
        )
    }

    private static func holdsGroup(_ button: TextBlock, in peek: [TextBlock]) -> Bool {
        guard let name = button.fields.first?.value else { return false }
        return peek.contains { $0.fields.first?.key == BlockKind.button.word && $0.fields.first?.value.hasPrefix(name + ".") == true }
    }

    private func keep(_ peek: [TextBlock], of id: String, in place: URL) -> String {
        let old = peek.first?.value(BlockKind.peek.word)
        let new = "peek-\(id)"
        let head = TextBlock(fields: [.init(key: BlockKind.peek.word, value: new), .init(key: BlockKind.roleKey, value: "peek"), .init(key: ViewNode.parentKey, value: id)] + (peek.first?.fields.dropFirst().filter { $0.key != ViewNode.parentKey && $0.key != BlockKind.roleKey } ?? []))
        let parts = peek.dropFirst().filter { $0.fields.first?.key != BlockKind.button.word || !$0.values(PeekAct.key).isEmpty || Self.holdsGroup($0, in: peek) }.map { block in
            TextBlock(fields: block.fields.map { field in
                if field.key == ViewNode.parentKey, field.value == old { return .init(key: field.key, value: new) }
                if field.key == "value", block.fields.first?.key == BlockKind.picture.word, field.value.hasPrefix("/") { return .init(key: field.key, value: keep(field.value, in: place).path) }
                return field
            })
        }
        return ([head] + parts).map(\.text).joined(separator: "\n")
    }

    private func keep(_ path: String, in place: URL) -> TimelineEntry.File {
        let source = URL(fileURLWithPath: path)
        let link = TimelineEntry.File(path: path, original: path, isKept: false)
        guard (try? source.resourceValues(forKeys: [.isRegularFileKey]))?.isRegularFile == true, Self.size(of: source) <= Self.entryLimit else { return link }
        guard let volume = Self.volume(of: source), volume == Self.volume(of: folder) else { return link }
        try? FileManager.default.createDirectory(at: place, withIntermediateDirectories: true)
        var target = place.appendingPathComponent(source.lastPathComponent)
        var number = 2
        while FileManager.default.fileExists(atPath: target.path) {
            target = place.appendingPathComponent("\(number) \(source.lastPathComponent)")
            number += 1
        }
        do {
            try FileManager.default.copyItem(at: source, to: target)
            return TimelineEntry.File(path: target.path, original: path, isKept: true)
        } catch {
            return link
        }
    }

    private func read(_ kept: inout Kept) {
        guard !kept.isRead else { return }
        kept.isRead = true
        if let choices = KeptFile<Choices>(url: folder.appendingPathComponent("choices.json")).read(or: Choices()) { kept.choices = choices }
        let decoder = JSONDecoder()
        var found: [String: TimelineEntry] = [:]
        for spotFolder in (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? [] {
            for file in (try? FileManager.default.contentsOfDirectory(at: spotFolder, includingPropertiesForKeys: nil)) ?? [] where file.pathExtension == "jsonl" {
                guard let data = try? Data(contentsOf: file) else { continue }
                for line in data.split(separator: UInt8(ascii: "\n")) {
                    guard let entry = try? decoder.decode(TimelineEntry.self, from: line) else { continue }
                    found[entry.id] = entry
                }
            }
        }
        kept.entries = found.values.sorted { $0.at < $1.at }
        kept.search = nil
    }

    private func cut(_ kept: inout Kept, at now: Date) {
        let days = kept.choices.keptDays
        let old = kept.entries.filter { Self.end(of: $0.at, days: days) <= now && !$0.isPinned || $0.forgotten.map { now.timeIntervalSince($0) > Self.forgottenAge } == true }
        var gone = Set(old.map(\.id))
        var bytes = kept.entries.reduce(Int64(0)) { $0 + (gone.contains($1.id) ? 0 : $1.bytes) }
        if bytes > byteLimit {
            for entry in kept.entries.sorted(by: { $0.at < $1.at }) where bytes > byteLimit && !gone.contains(entry.id) && !entry.isPinned {
                gone.insert(entry.id)
                bytes -= entry.bytes
            }
        }
        if !gone.isEmpty { remove(gone, from: &kept) }
    }

    private func remove(_ ids: some Collection<String>, from kept: inout Kept) {
        let ids = Set(ids)
        let gone = kept.entries.filter { ids.contains($0.id) }
        kept.entries.removeAll { ids.contains($0.id) }
        kept.search = nil
        for entry in gone {
            try? FileManager.default.removeItem(at: blobs(of: entry.spot, day: fileDay(of: entry.at)).appendingPathComponent(entry.id, isDirectory: true))
        }
        var days: Set<[String]> = []
        for entry in gone where days.insert([entry.spot, fileDay(of: entry.at)]).inserted {
            write(day: fileDay(of: entry.at), of: entry.spot, kept.entries)
        }
    }

    private func append(_ entry: TimelineEntry) {
        let file = file(of: entry.spot, day: fileDay(of: entry.at))
        guard let line = try? JSONEncoder().encode(entry) else { return }
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        guard let handle = FileHandle(forWritingAtPath: file.path) else {
            try? (line + Data("\n".utf8)).write(to: file, options: .atomic)
            return
        }
        defer { try? handle.close() }
        _ = try? handle.seekToEnd()
        try? handle.write(contentsOf: line + Data("\n".utf8))
    }

    private func write(day: String, of spot: String, _ entries: [TimelineEntry]) {
        let file = file(of: spot, day: day)
        let lines = entries.filter { $0.spot == spot && self.fileDay(of: $0.at) == day }.compactMap { try? JSONEncoder().encode($0) }
        guard !lines.isEmpty else {
            try? FileManager.default.removeItem(at: file)
            try? FileManager.default.removeItem(at: blobs(of: spot, day: day))
            return
        }
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? lines.map { $0 + Data("\n".utf8) }.reduce(Data(), +).write(to: file, options: .atomic)
    }

    private func file(of spot: String, day: String) -> URL {
        folder.appendingPathComponent(Self.folderName(of: spot), isDirectory: true).appendingPathComponent("\(day).jsonl")
    }

    private func blobs(of spot: String, day: String) -> URL {
        folder.appendingPathComponent(Self.folderName(of: spot), isDirectory: true).appendingPathComponent(day, isDirectory: true)
    }

    private func fileDay(of date: Date) -> String {
        let parts = Self.calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    private static func shownDay(of date: Date) -> Date {
        Calendar.current.startOfDay(for: date)
    }

    private static func end(of date: Date, days: Int) -> Date {
        calendar.startOfDay(for: date).addingTimeInterval(Double(days) * 86_400)
    }

    private static func newID() -> String {
        String(UUID().uuidString.replacingOccurrences(of: "-", with: "").prefix(16)).lowercased()
    }

    private static func folderName(of spot: String) -> String {
        spot.replacingOccurrences(of: "/", with: "%2F")
    }

    private static func title(of draft: Draft) -> String {
        switch draft.kind {
        case .text:
            let line = (draft.values.first ?? "").split(whereSeparator: \.isNewline).first { !$0.allSatisfy(\.isWhitespace) } ?? ""
            return String(line.trimmingCharacters(in: .whitespaces).prefix(200))
        case .url:
            return draft.values.first ?? ""
        case .file:
            let name = draft.values.first.map { ($0 as NSString).lastPathComponent } ?? ""
            return draft.values.count > 1 ? "\(name) and \(draft.values.count - 1) more" : name
        }
    }

    private static func size(of url: URL) -> Int64 {
        Int64((try? url.resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? 0)
    }

    private static func volume(of url: URL) -> NSObject? {
        if let volume = (try? url.resourceValues(forKeys: [.volumeIdentifierKey]))?.volumeIdentifier as? NSObject { return volume }
        let parent = url.deletingLastPathComponent()
        return parent.path == url.path ? nil : volume(of: parent)
    }
}
