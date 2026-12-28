import Foundation
import Observation

@MainActor
@Observable
public final class TextFile {
    public enum Phase: Equatable, Sendable {
        case loading, ready
        case failed(String)
    }

    enum Event: Equatable, Sendable {
        case saved, changed
        case conflict(copy: String)
        case failed(String)
    }

    private struct Seat {
        weak var surface: (any TextSurface)?
    }

    private static let readings = 5

    public private(set) var phase = Phase.loading
    public private(set) var isEmpty = true
    @ObservationIgnored public private(set) var isEdited = false
    @ObservationIgnored let place: TextFilePlace
    @ObservationIgnored private let clock: RunClock
    @ObservationIgnored private let onEvent: (Event) -> Void
    @ObservationIgnored private var base = StillText("")
    @ObservationIgnored private var held: NSString = ""
    @ObservationIgnored private var stamp: TextFilePlace.Stamp?
    @ObservationIgnored private var seats: [Seat] = []
    @ObservationIgnored private var work: Task<Void, Never>?
    @ObservationIgnored private var pause: Task<Void, Never>?
    @ObservationIgnored private var watch: FileWatch?
    @ObservationIgnored private var failure: String?

    init(_ place: TextFilePlace, clock: RunClock, onEvent: @escaping (Event) -> Void) {
        self.place = place
        self.clock = clock
        self.onEvent = onEvent
        inTurn { await $0.load() }
    }

    nonisolated deinit {}

    public var text: NSString {
        surfaces.first?.text ?? held
    }

    public func attach(_ surface: any TextSurface) {
        guard !surfaces.contains(where: { $0 === surface }) else { return }
        let text = text
        seats.append(Seat(surface: surface))
        if phase == .ready { surface.show(text) }
    }

    public func detach(_ surface: any TextSurface) {
        guard surfaces.contains(where: { $0 === surface }) else { return }
        if surfaces.count == 1 { held = StillText(surface.text).words }
        seats.removeAll { $0.surface == nil || $0.surface === surface }
    }

    public func edited(_ change: TextChange, in surface: any TextSurface) {
        guard phase == .ready else { return }
        surfaces.filter { $0 !== surface }.forEach { $0.apply(change) }
        isEdited = true
        noteEmpty(surface.text)
        pause?.cancel()
        pause = Task { [weak self, sleep = clock.sleep] in
            try? await sleep(SpotRun.textPause, SpotRun.textPause / 10)
            guard !Task.isCancelled else { return }
            self?.save()
        }
    }

    @discardableResult
    func save() -> Task<Void, Never> {
        pause?.cancel()
        return inTurn { await $0.settle(writes: true) }
    }

    func look() {
        inTurn { file in
            guard file.phase == .ready else { return await file.load() }
            let stamp = await Task.detached { [place = file.place] in place.readStamp() }.value
            file.watch?.arm()
            if stamp != file.stamp { await file.settle(writes: false) }
        }
    }

    func leave() async {
        await save().value
        watch?.stop()
        watch = nil
    }

    func saveAtQuit() {
        guard phase == .ready, isEdited else { return }
        if case .text(let disk, _) = place.read(), !take(disk) { return }
        let text = StillText(text)
        if !text.isSame(as: base) { _ = try? place.write(text) }
    }

    private var surfaces: [any TextSurface] {
        seats.compactMap(\.surface)
    }

    @discardableResult
    private func inTurn(_ step: @escaping @MainActor (TextFile) async -> Void) -> Task<Void, Never> {
        let before = work
        let task = Task { [weak self] in
            await before?.value
            guard let self else { return }
            await step(self)
        }
        work = task
        return task
    }

    private func load() async {
        switch await reading() {
        case .failed(let words):
            phase = .failed(words)
            return
        case .missing: break
        case .text(let text, let stamp):
            base = text
            self.stamp = stamp
        }
        held = base.words
        noteEmpty(held)
        phase = .ready
        surfaces.forEach { $0.show(held) }
        watch = FileWatch(place, clock: clock) { [weak self] in self?.look() }
    }

    private func settle(writes: Bool) async {
        guard phase == .ready else { return }
        guard await takeOutsideChange() else { return }
        guard writes else { return }
        let text = StillText(text)
        let base = base
        let place = place
        let result = await Task.detached { () -> Result<TextFilePlace.Stamp?, any Error>? in
            text.isSame(as: base) ? nil : Result { try place.write(text) }
        }.value
        switch result {
        case nil: return
        case .success(let stamp):
            self.base = text
            self.stamp = stamp
            failure = nil
            watch?.arm()
            onEvent(.saved)
        case .failure(let error): fail(SpotError.reason(of: error))
        }
    }

    private func takeOutsideChange() async -> Bool {
        var seen: StillText?
        for _ in 0..<Self.readings {
            switch await reading() {
            case .failed(let words):
                fail(words)
                return false
            case .missing: return true
            case .text(let disk, let stamp):
                self.stamp = stamp
                if disk.isSame(as: base) { return true }
                if seen?.isSame(as: disk) == true {
                    return take(disk)
                }
                seen = disk
            }
            try? await clock.sleep(FileWatch.settle, nil)
        }
        stamp = nil
        return false
    }

    @discardableResult
    private func take(_ disk: StillText) -> Bool {
        guard let theirs = TextChange(from: base.words, to: disk.words) else { return true }
        let mine = TextChange(from: base.words, to: text)
        guard let change = mine.map({ theirs.past($0) }) ?? theirs else {
            guard keepCopy(of: disk) else { return false }
            base = disk
            return true
        }
        base = disk
        if surfaces.isEmpty { held = change.applied(to: held) } else { surfaces.forEach { $0.apply(change) } }
        noteEmpty(text)
        onEvent(.changed)
        return true
    }

    private func keepCopy(of disk: StillText) -> Bool {
        do {
            onEvent(.conflict(copy: try place.keepCopy(of: disk, at: clock.now())))
            return true
        } catch {
            fail("Openspot can't keep the other version of \(place.name). \(error.localizedDescription)")
            return false
        }
    }

    private func reading() async -> TextFilePlace.Reading {
        await Task.detached { [place] in place.read() }.value
    }

    private func noteEmpty(_ text: NSString) {
        let next = text.length == 0
        if next != isEmpty { isEmpty = next }
    }

    private func fail(_ words: String) {
        guard words != failure else { return }
        failure = words
        onEvent(.failed(words))
    }
}
