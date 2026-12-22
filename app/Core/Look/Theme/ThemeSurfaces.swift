import Foundation

public struct ThemeSurfaces: Equatable, Sendable {
    static let picturesFolder = "pictures"
    static let spotsFolder = "spots"
    static let file = "theme.toml"

    public let folder: URL
    public let isBuiltIn: Bool
    public private(set) var panel: Skin?
    private(set) var levels: [String: ThemeLevel] = [:]
    public private(set) var faults: [String] = []

    public init(folder: URL, isBuiltIn: Bool = false) {
        self.folder = folder
        self.isBuiltIn = isBuiltIn
    }

    public init(reading folder: URL, isBuiltIn: Bool = false) {
        self.init(folder: folder, isBuiltIn: isBuiltIn)
        read()
    }

    public var pictures: URL {
        folder.appendingPathComponent(Self.picturesFolder, isDirectory: true)
    }

    public var own: Set<String> {
        Set(levels.keys)
    }

    public var cards: [String: Skin] {
        levels.reduce(into: [:]) { cards, level in cards[level.key] = level.value.over(inherited(by: level.key)) }
    }

    public func skin(of target: LookTarget) -> Skin {
        guard let id = target.id else { return panel ?? Skin(in: folder) }
        let base = inherited(by: id)
        return levels[id]?.over(base) ?? base
    }

    func inherited(by id: String) -> Skin {
        let spot = LookTarget(id).spot
        let above = spot.flatMap { $0 == id ? nil : levels[$0]?.over(inherited(by: $0)) }
        return (above ?? (panel ?? Skin(in: folder)).onCards).with(level: id)
    }

    public mutating func set(_ skin: Skin, of target: LookTarget) {
        guard let id = target.id else {
            panel = skin.isPlain ? nil : skin
            return
        }
        levels[id] = ThemeLevel(skin.onOneCard, over: inherited(by: id))
    }

    mutating func set(_ level: ThemeLevel?, of id: String) {
        levels[id] = level
    }

    func levels(of spot: String) -> [String: ThemeLevel] {
        levels.filter { LookTarget($0.key).spot == spot }
    }

    mutating func swapSticker(_ old: URL, for new: URL) {
        let swap = { (sticker: SkinSticker) in sticker.id == old.lastPathComponent ? sticker.with(picture: new) : sticker }
        if let stickers = panel?.stickers { panel?.stickers = stickers.map(swap) }
        levels = levels.mapValues { level in
            var level = level
            level.stickers = level.stickers?.map(swap)
            return level
        }
    }

    func moved(to folder: URL) -> ThemeSurfaces {
        var next = ThemeSurfaces(folder: folder)
        let place = { (picture: URL) in next.pictures.appendingPathComponent(picture.lastPathComponent) }
        next.panel = panel?.moved(to: folder, place: place)
        next.levels = levels.mapValues { level in
            var level = level
            level.picture = level.picture.map(place)
            level.stickers = level.stickers?.map { $0.with(picture: place($0.picture)) }
            return level
        }
        return next
    }

    func write(_ target: LookTarget) throws {
        guard let id = target.id else {
            var level = ThemeLevel(panel ?? Skin(in: folder), over: Skin(in: folder))
            level.isBare = false
            return try ThemeFile(url: folder.appendingPathComponent(Self.file)).change { level.write(theme: &$0) }
        }
        guard let file = Self.file(of: id, in: folder) else { throw SpotError.fault("Openspot has no spot \(id).") }
        guard let level = levels[id] else {
            if FileManager.default.fileExists(atPath: file.path) { try FileManager.default.removeItem(at: file) }
            return
        }
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try level.spotDocument.text.write(to: file, atomically: true, encoding: .utf8)
    }

    func sweep(sparing isLost: (URL) -> Bool) {
        guard faults.isEmpty, !isBuiltIn else { return }
        let files = FileManager.default
        let used = Set(([panel?.picture] + levels.values.map(\.picture)).compactMap { $0?.lastPathComponent }
            + ((panel?.stickers ?? []) + levels.values.flatMap { $0.stickers ?? [] }).map(\.picture.lastPathComponent))
        for name in (try? files.contentsOfDirectory(atPath: pictures.path)) ?? [] where !used.contains(name) && !name.hasPrefix(".") {
            let file = pictures.appendingPathComponent(name)
            if !isLost(file) { try? files.removeItem(at: file) }
        }
    }

    private mutating func read() {
        let pictures = pictures
        read(Self.file) { try ThemeLevel(theme: $0, in: pictures) } take: { surfaces, level in
            if !level.isEmpty { surfaces.set(level.over(Skin(in: surfaces.folder)), of: .panel) }
        }
        let spots = folder.appendingPathComponent(Self.spotsFolder, isDirectory: true)
        let found = ((try? FileManager.default.subpathsOfDirectory(atPath: spots.path)) ?? []).filter { $0.hasSuffix(".toml") }.sorted()
        for name in found {
            let id = String(name.dropLast(".toml".count))
            guard Self.file(of: id, in: folder) != nil else { continue }
            read("\(Self.spotsFolder)/\(name)") { try ThemeLevel(spot: $0, in: pictures) } take: { $0.levels[id] = $1 }
        }
    }

    private mutating func read(_ name: String, as level: (ConfigDocument) throws -> ThemeLevel, take: (inout ThemeSurfaces, ThemeLevel) -> Void) {
        guard let text = try? String(contentsOf: folder.appendingPathComponent(name), encoding: .utf8) else { return }
        do {
            take(&self, try level(try ConfigDocument(text: text)))
        } catch {
            faults.append("\(name): \((error as? SpotError)?.reason ?? String(describing: error))")
        }
    }

    private static func file(of id: String, in folder: URL) -> URL? {
        let parts = id.split(separator: "/", omittingEmptySubsequences: false)
        guard LookTarget.holds(id), parts.allSatisfy({ !$0.isEmpty && !$0.hasPrefix(".") }) else { return nil }
        return folder.appendingPathComponent(spotsFolder, isDirectory: true).appendingPathComponent("\(id).toml")
    }
}
