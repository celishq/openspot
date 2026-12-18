import CoreGraphics
import Foundation
import ImageIO
import Observation

@MainActor @Observable
public final class SkinShelf {
    public nonisolated static let recentLimit = 12

    public internal(set) var list = SkinList()
    public internal(set) var skin: Skin? {
        didSet { remark() }
    }
    public internal(set) var panel: Skin? {
        didSet { remark() }
    }
    public internal(set) var isReading = false
    public internal(set) var fault: String?
    public internal(set) var isChanged = false
    @ObservationIgnored var baseSkin: Skin?
    @ObservationIgnored var basePanel: Skin?
    public internal(set) var target = LookTarget.panel
    public internal(set) var follows = false

    @ObservationIgnored let folder: URL
    @ObservationIgnored let looksFolder: URL
    @ObservationIgnored let config: ConfigFile
    @ObservationIgnored let labels: @Sendable (URL) async -> [String: Double]
    @ObservationIgnored let wear: (Skin?) -> Void
    @ObservationIgnored let wearSpots: ([String: Skin?]) -> Void
    @ObservationIgnored let lift: @Sendable (URL, URL) async -> Bool
    @ObservationIgnored public var show: (String, Skin) -> Void = { _, _ in }
    @ObservationIgnored let pause: Duration
    @ObservationIgnored var refining: Task<Void, Never>?
    @ObservationIgnored var pending: Task<Void, Never>?
    @ObservationIgnored var writes: Task<Void, Never>?
    @ObservationIgnored var edits = 0
    public internal(set) var isHeld = false
    @ObservationIgnored var heldFrom: Skin?

    public init(folder: URL, looks: URL, config: ConfigFile, pause: Duration = .milliseconds(250), labels: @escaping @Sendable (URL) async -> [String: Double], wear: @escaping (Skin?) -> Void, wearSpots: @escaping ([String: Skin?]) -> Void = { _ in }, lift: @escaping @Sendable (URL, URL) async -> Bool = { _, _ in false }) {
        self.folder = folder
        looksFolder = looks
        self.config = config
        self.pause = pause
        self.labels = labels
        self.wear = wear
        self.wearSpots = wearSpots
        self.lift = lift
    }

    public func read() async {
        let (config, folder, looks, target, before) = (config, folder, looksFolder, target, edits)
        let (panel, edited, follows, found) = await Task.detached { () -> (Skin?, Skin?, Bool, SkinList) in
            let panel = Skin.worn(in: config.read())
            var edited = panel, follows = false
            if let spot = target.id {
                let own = target == .everyCard ? nil : panel?.cardLooks[spot]
                follows = target != .everyCard && own == nil
                switch own ?? (target == .everyCard ? panel?.cardLook.map { CardLookChoice.worn($0) } : panel?.cardLook(of: spot)) {
                case .worn(let name)?: edited = Skin.look(named: name, in: looks)
                case .plain?, nil: edited = nil
                }
            }
            return (panel, edited, follows, Self.scan(folder, looks: looks, with: panel))
        }.value
        hold(found)
        guard edits == before, pending == nil, !isHeld, target == self.target else { return }
        self.panel = panel
        skin = edited
        self.follows = follows
    }

    public func markUnchanged() {
        baseSkin = skin
        basePanel = panel
        remark()
    }

    func remark() {
        let next = skin != baseSkin || panel != basePanel
        if next != isChanged { isChanged = next }
    }

    public func refresh() async {
        await save()
        await read()
    }

    public func aim(at next: LookTarget) async {
        guard next != target else { return }
        await carryingTry {
            await save()
            target = next
            fault = nil
            await read()
        }
    }

    public func carryingTry(_ work: () async -> Void) async {
        guard isHeld else { return await work() }
        let tried = skin?.picture != heldFrom?.picture ? skin?.picture : nil
        release(keeps: false)
        await work()
        await hold()
        if let tried { _ = await wear(picture: tried) }
    }

    public func newSkin() async {
        guard !isReading else { return }
        await save()
        let folder = folder
        guard let made = await Task.detached(operation: { try? Self.make(stickersNamed: "Skin", in: folder) }).value else {
            _ = refuse("Openspot cannot make a skin in \(folder.path).")
            return
        }
        target = .panel
        await put(on: made)
    }

    public func rename(to title: String) async -> Bool {
        let name = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let panel, Skin.holds(name), name != panel.name, canDelete else { return false }
        await save()
        let (config, from) = (config, panel.folder)
        let place = from.deletingLastPathComponent().appendingPathComponent("\(name).\(Skin.kind)", isDirectory: true)
        let moved = await Task.detached { () -> Bool in
            guard !FileManager.default.fileExists(atPath: place.path), (try? FileManager.default.moveItem(at: from, to: place)) != nil else { return false }
            _ = try? config.change { $0.set(skin: place.path) }
            return true
        }.value
        guard moved else { return refuse("A skin named \(name) is already there.") }
        edits += 1
        let next = panel.moved(to: place)
        self.panel = next
        if target == .panel { skin = next }
        wear(next)
        await read()
        return true
    }

    public func pick(_ folder: URL) async {
        await save()
        guard let picked = await Task.detached(operation: { try? Skin(folder: folder) }).value else {
            _ = refuse("The skin \(Skin.name(of: folder)) cannot be read.")
            return
        }
        fault = nil
        target = .panel
        await put(on: picked)
    }

    public func takeOff() async {
        await save()
        target = .panel
        await put(on: nil)
    }

    public func delete() async {
        guard let gone = panel?.folder, canDelete else { return }
        await delete(skin: gone)
    }

    public func delete(skin gone: URL) async {
        guard gone.deletingLastPathComponent().standardizedFileURL == folder.standardizedFileURL else { return }
        await save()
        if panel?.folder.standardizedFileURL == gone.standardizedFileURL {
            target = .panel
            await put(on: nil)
        }
        let (folder, looks, worn) = (folder, looksFolder, panel)
        hold(await Task.detached {
            try? FileManager.default.trashItem(at: gone, resultingItemURL: nil)
            return Self.scan(folder, looks: looks, with: worn)
        }.value)
    }

    public func keep(_ isKept: Bool) async {
        guard var next = panel, next.saved != isKept else { return }
        await save()
        next.saved = isKept
        panel = next
        if target == .panel { skin = next }
        let (folder, looks, written) = (folder, looksFolder, next)
        hold(await Task.detached {
            try? written.write()
            return Self.scan(folder, looks: looks, with: written)
        }.value)
    }

    public var canDelete: Bool {
        panel?.folder.deletingLastPathComponent().standardizedFileURL == folder.standardizedFileURL
    }

    public func change(_ next: Skin) {
        guard next != skin else { return }
        edits += 1
        skin = next
        if let spot = target.id {
            show(spot, next)
        } else {
            panel = next
            wear(next)
        }
        guard !isHeld else { return }
        saveSoon()
    }

    func saveSoon() {
        pending?.cancel()
        pending = Task { [weak self, pause] in
            try? await Task.sleep(for: pause, tolerance: pause / 4)
            if !Task.isCancelled { await self?.save() }
        }
    }

    public func hold() async {
        guard !isHeld else { return }
        await save()
        heldFrom = skin
        isHeld = true
    }

    public func release(keeps: Bool) {
        guard isHeld else { return }
        isHeld = false
        let before = heldFrom
        heldFrom = nil
        if keeps {
            saveSoon()
        } else if let before {
            change(before)
        } else {
            takeOffPicture()
        }
    }

    public func reset() async {
        guard let picture = skin?.picture, let guess = await guess(of: picture), var next = skin, next.picture == picture else { return }
        next.take(guess)
        change(next)
    }

    public func save() async {
        guard let pending else { return await writes?.value ?? () }
        pending.cancel()
        self.pending = nil
        guard let skin else { return }
        if follows, let spot = target.id, spot != target.spot { return await own(skin, for: spot) }
        let last = writes, before = edits
        writes = Task.detached {
            await last?.value
            try? skin.write()
        }
        await writes?.value
        let (config, looks) = (config, looksFolder)
        let (panel, spots) = await Task.detached { () -> (Skin?, [String: Skin?]) in
            let panel = Skin.worn(in: config.read())
            return (panel, Skin.readCardLooks(of: panel, in: looks))
        }.value
        guard edits == before else { return }
        if target == .panel { wear(panel) }
        wearSpots(spots)
    }

    func changePanel(_ work: @escaping (inout Skin) -> Void) async {
        if panel == nil {
            let folder = folder
            guard let made = await Task.detached(operation: { try? Self.make(stickersNamed: "Skin", in: folder) }).value else {
                _ = refuse("Openspot cannot make a skin in \(folder.path).")
                return
            }
            await wearPanel(made)
        }
        guard var next = panel else { return }
        work(&next)
        let (looks, written) = (looksFolder, next)
        let spots = await Task.detached { () -> [String: Skin?]? in
            guard (try? written.write()) != nil else { return nil }
            return Skin.readCardLooks(of: written, in: looks)
        }.value
        guard let spots else {
            _ = refuse("Openspot cannot write \(Skin.file) of \(written.name).")
            return
        }
        edits += 1
        panel = next
        if target == .panel { skin = next }
        wearSpots(spots)
    }

    func wearPanel(_ next: Skin) async {
        let config = config
        guard await Task.detached(operation: { try? config.change { $0.set(skin: next.folder.path) } }).value != nil else {
            _ = refuse("Openspot cannot change config.toml.")
            return
        }
        edits += 1
        panel = next
        wear(next)
    }

    func put(on next: Skin?) async {
        let (config, folder, looks) = (config, folder, looksFolder)
        let done = await Task.detached { () -> (SkinList, [String: Skin?])? in
            guard (try? config.change { $0.set(skin: next?.folder.path) }) != nil else { return nil }
            return (Self.scan(folder, looks: looks, with: next), Skin.readCardLooks(of: next, in: looks))
        }.value
        guard let (found, spots) = done else {
            _ = refuse("Openspot cannot change config.toml.")
            return
        }
        edits += 1
        panel = next
        skin = next
        follows = false
        hold(found)
        wear(next)
        wearSpots(spots)
    }

    func refuse(_ words: String) -> Bool {
        fault = words
        return false
    }

    nonisolated static func scan(_ folder: URL, looks: URL, with worn: Skin?) -> SkinList {
        SkinList.read(skins: folder, looks: looks, with: worn, limit: recentLimit, stock: StockPictures.read())
    }

    func hold(_ next: SkinList) {
        if list != next { list = next }
    }

    nonisolated static func room(named title: String, kind: String, in folder: URL, counts: Bool = false) -> URL {
        let trimmed = title.trimmingCharacters(in: CharacterSet(charactersIn: "."))
        return FreeName(trimmed.isEmpty ? "Skin" : trimmed, from: counts ? 1 : nil).first(in: folder, kind: kind, isFolder: true)
    }
}
