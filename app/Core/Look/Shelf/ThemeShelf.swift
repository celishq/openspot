import Foundation
import Observation

@MainActor @Observable
public final class ThemeShelf {
    public internal(set) var list = PictureLibrary.Shown()
    public internal(set) var skin: Skin?
    public internal(set) var panel: Skin?
    public internal(set) var own: Set<String> = []
    public internal(set) var isReading = false
    public internal(set) var fault: String?
    public internal(set) var target = LookTarget.panel
    public internal(set) var follows = false
    public internal(set) var isHeld = false

    @ObservationIgnored let themes: @MainActor () -> ThemeFolder
    @ObservationIgnored let library: PictureLibrary
    @ObservationIgnored let labels: @Sendable (URL) async -> [String: Double]
    @ObservationIgnored let wear: (Skin?) -> Void
    @ObservationIgnored let wearSpots: ([String: Skin]) -> Void
    @ObservationIgnored let lift: @Sendable (URL, URL) async -> Bool
    @ObservationIgnored let trash: @Sendable (URL) throws -> Void
    @ObservationIgnored public var show: (String, Skin) -> Void = { _, _ in }
    @ObservationIgnored var tookCopy: (_ name: String, _ source: String) async -> Void = { _, _ in }
    @ObservationIgnored let pause: Duration
    @ObservationIgnored var surfaces: ThemeSurfaces?
    @ObservationIgnored var refining: Task<Void, Never>?
    @ObservationIgnored var pending: Task<Void, Never>?
    @ObservationIgnored var writes: Task<Void, Never>?
    @ObservationIgnored var edits = 0
    @ObservationIgnored var heldFrom: Skin?
    @ObservationIgnored private var copied: (name: String, source: String)?

    public init(themes: @escaping @MainActor () -> ThemeFolder, library: PictureLibrary, pause: Duration = .milliseconds(250), labels: @escaping @Sendable (URL) async -> [String: Double], wear: @escaping (Skin?) -> Void, wearSpots: @escaping ([String: Skin]) -> Void = { _ in }, lift: @escaping @Sendable (URL, URL) async -> Bool = { _, _ in false }, trash: @escaping @Sendable (URL) throws -> Void = AppPlaces.systemTrash) {
        self.themes = themes
        self.library = library
        self.pause = pause
        self.labels = labels
        self.wear = wear
        self.wearSpots = wearSpots
        self.lift = lift
        self.trash = trash
    }

    public func read() async {
        let (themes, library, target, before) = (themes(), library, target, edits)
        let (found, shown) = await Task.detached { (themes.readSurfaces(), library.read()) }.value
        hold(shown)
        guard edits == before, pending == nil, !isHeld, target == self.target else { return }
        take(found)
    }

    func take(_ next: ThemeSurfaces) {
        surfaces = next
        let shown = next.skin(of: target)
        if skin != shown { skin = shown }
        let follows = target.id.map { !next.own.contains($0) } ?? false
        if self.follows != follows { self.follows = follows }
        tell(of: next)
    }

    private func tell(of next: ThemeSurfaces) {
        if panel != next.panel { panel = next.panel }
        if own != next.own { own = next.own }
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

    public func change(_ next: Skin) {
        guard next != skin || follows, var surfaces else { return }
        edits += 1
        let before = surfaces.panel
        surfaces.set(next, of: target)
        self.surfaces = surfaces
        skin = next
        if follows { follows = false }
        tell(of: surfaces)
        if let id = target.id {
            show(id, next)
        } else {
            wear(next)
            if before?.picture != next.picture, !surfaces.own.isEmpty { wearSpots(surfaces.cards) }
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

    public func save() async {
        guard let pending else { return await writes?.value ?? () }
        pending.cancel()
        self.pending = nil
        guard await takeOwnTheme(), let surfaces else { return }
        let (last, before, target) = (writes, edits, target)
        let write = Task.detached { () -> Bool in
            await last?.value
            return (try? surfaces.write(target)) != nil
        }
        writes = Task { _ = await write.value }
        if await !write.value { fault = "Openspot cannot write the theme in \(surfaces.folder.path)." }
        if edits == before { wearSpots(surfaces.cards) }
        guard let copied else { return }
        self.copied = nil
        await tookCopy(copied.name, copied.source)
    }

    func takeOwnTheme() async -> Bool {
        guard let surfaces else { return false }
        guard surfaces.isBuiltIn else { return true }
        let themes = themes()
        let made = await Task.detached { () -> (name: String, source: String, folder: URL)? in
            let source = themes.readInUse()
            guard let edited = try? themes.edit() else { return nil }
            let folder = edited.file.deletingLastPathComponent()
            return (folder.deletingPathExtension().lastPathComponent, source, folder)
        }.value
        guard let made else { return refuse("Openspot cannot copy the theme in use.") }
        copied = (made.name, made.source)
        let moved = (self.surfaces ?? surfaces).moved(to: made.folder)
        heldFrom = heldFrom?.moved(to: made.folder) { moved.pictures.appendingPathComponent($0.lastPathComponent) }
        edits += 1
        take(moved)
        return true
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
        }
    }

    public func leave() async {
        await save()
        guard !isReading, !isHeld, let surfaces else { return }
        let library = library
        await Task.detached { ThemeSurfaces(reading: surfaces.folder, isBuiltIn: surfaces.isBuiltIn).sweep { !library.holds($0) } }.value
    }

    func refuse(_ words: String) -> Bool {
        fault = words
        return false
    }

    func hold(_ next: PictureLibrary.Shown) {
        if list != next { list = next }
    }
}
