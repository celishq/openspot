import Foundation

public struct LookStash: Sendable {
    public struct Pending: Equatable, Sendable {
        public var words: [String] = []
        public var title: String?
    }

    struct Item: Codable, Equatable {
        let path: String
        var isSaved: Bool
        var isEdited = false
    }

    struct Record: Codable {
        var items: [Item] = []
        var savedSkin: String?
        var editedSkin: String?
        var words: [String] = []
        var title: String?
    }

    let folder: URL
    let config: ConfigFile
    let looks: URL

    public init(theme: URL, config: ConfigFile, looks: URL) {
        folder = theme.appendingPathComponent("stash", isDirectory: true)
        self.config = config
        self.looks = looks
    }

    public func readIsEdited() -> Bool {
        guard let record = readRecord() else { return false }
        return exists(edited) || !record.words.isEmpty || record.title != nil
    }

    public func keep() throws -> Pending {
        guard var record = readRecord() else {
            let skin = config.read().skin
            var record = Record(savedSkin: skin)
            try FileManager.default.createDirectory(at: saved, withIntermediateDirectories: true)
            for (index, path) in paths(of: skin).enumerated() {
                let live = URL(fileURLWithPath: path)
                let isSaved = exists(live)
                if isSaved { try FileManager.default.copyItem(at: live, to: slot(saved, index)) }
                record.items.append(Item(path: path, isSaved: isSaved))
            }
            try write(record)
            return Pending()
        }
        let pending = Pending(words: record.words, title: record.title)
        if exists(edited) {
            for (index, item) in record.items.enumerated() {
                let live = URL(fileURLWithPath: item.path)
                try move(live, to: slot(saved, index))
                if item.isEdited { try move(slot(edited, index), to: live) }
                record.items[index].isEdited = false
            }
            try FileManager.default.removeItem(at: edited)
            try wear(record.editedSkin)
            record.editedSkin = nil
        }
        record.words = []
        record.title = nil
        try write(record)
        return pending
    }

    @discardableResult
    public func setAside(_ pending: Pending) throws -> Bool {
        guard var record = readRecord() else { return false }
        let skin = config.read().skin
        add(paths(of: skin), to: &record)
        let isSame = skin == record.savedSkin && record.items.indices.allSatisfy { same(URL(fileURLWithPath: record.items[$0].path), slot(saved, $0)) }
        guard !isSame || !pending.words.isEmpty || pending.title != nil else {
            try drop()
            return false
        }
        if !isSame {
            try FileManager.default.createDirectory(at: edited, withIntermediateDirectories: true)
            for (index, item) in record.items.enumerated() {
                let live = URL(fileURLWithPath: item.path)
                record.items[index].isEdited = exists(live)
                try move(live, to: slot(edited, index))
                if item.isSaved { try move(slot(saved, index), to: live) }
            }
            record.editedSkin = skin
            try wear(record.savedSkin)
        }
        record.words = pending.words
        record.title = pending.title
        try write(record)
        return !isSame
    }

    public func restore() throws {
        guard var record = readRecord() else { return }
        add(paths(of: config.read().skin), to: &record)
        for (index, item) in record.items.enumerated() {
            let live = URL(fileURLWithPath: item.path)
            if exists(live) { try FileManager.default.removeItem(at: live) }
            if item.isSaved { try FileManager.default.copyItem(at: slot(saved, index), to: live) }
        }
        try wear(record.savedSkin)
        record.words = []
        record.title = nil
        try write(record)
    }

    public func drop() throws {
        if exists(folder) { try FileManager.default.removeItem(at: folder) }
    }

    private var saved: URL {
        folder.appendingPathComponent("saved", isDirectory: true)
    }

    private var edited: URL {
        folder.appendingPathComponent("edited", isDirectory: true)
    }

    private var recordFile: URL {
        folder.appendingPathComponent("stash.json")
    }

    private func slot(_ place: URL, _ index: Int) -> URL {
        place.appendingPathComponent(String(index), isDirectory: true)
    }

    private func paths(of skin: String?) -> [String] {
        guard let skin, let panel = try? Skin(worn: skin) else { return [] }
        let names = panel.cardLooks.values.compactMap { look -> String? in
            guard case .worn(let name) = look else { return nil }
            return name
        }
        return [panel.folder.path] + Set(names).sorted().map { looks.appendingPathComponent("\($0).\(Skin.lookKind)", isDirectory: true).path }
    }

    private func add(_ paths: [String], to record: inout Record) {
        for path in paths where !record.items.contains(where: { $0.path == path }) {
            record.items.append(Item(path: path, isSaved: false))
        }
    }

    private func wear(_ skin: String?) throws {
        try config.change { $0.set(skin: skin) }
    }

    private func move(_ from: URL, to place: URL) throws {
        guard exists(from) else { return }
        if exists(place) { try FileManager.default.removeItem(at: place) }
        try FileManager.default.moveItem(at: from, to: place)
    }

    private func exists(_ place: URL) -> Bool {
        FileManager.default.fileExists(atPath: place.path)
    }

    private func same(_ one: URL, _ other: URL) -> Bool {
        let (oneFiles, otherFiles) = (files(in: one), files(in: other))
        guard oneFiles.keys.sorted() == otherFiles.keys.sorted() else { return false }
        return oneFiles.allSatisfy { name, file in
            (try? Data(contentsOf: file)) == otherFiles[name].flatMap { try? Data(contentsOf: $0) }
        }
    }

    private func files(in place: URL) -> [String: URL] {
        let base = place.resolvingSymlinksInPath().path
        guard let walk = FileManager.default.enumerator(at: place, includingPropertiesForKeys: [.isRegularFileKey]) else { return [:] }
        var found: [String: URL] = [:]
        for case let file as URL in walk where (try? file.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true {
            found[String(file.resolvingSymlinksInPath().path.dropFirst(base.count))] = file
        }
        return found
    }

    private func readRecord() -> Record? {
        guard let data = try? Data(contentsOf: recordFile) else { return nil }
        return try? JSONDecoder().decode(Record.self, from: data)
    }

    private func write(_ record: Record) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try JSONEncoder().encode(record).write(to: recordFile, options: .atomic)
    }
}
