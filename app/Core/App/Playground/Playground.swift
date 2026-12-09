import Foundation
import Observation

@MainActor
@Observable
public final class Playground {
    public private(set) var mine: [PlaygroundPage] = []
    public private(set) var blocks: [PlaygroundPage] = []
    public private(set) var examples: [PlaygroundPage] = []
    public private(set) var trail = PageTrail(PlaygroundPlace(.block, ""))
    public private(set) var query = ""
    public private(set) var found: [PlaygroundPage] = []
    public private(set) var text = ""
    public private(set) var output = Frame.empty
    public private(set) var faults: [FrameFault] = []
    public private(set) var page = PlaygroundPage(PlaygroundPlace(.block, ""), text: "")
    @ObservationIgnored private var pages: [PlaygroundPlace: PlaygroundPage] = [:]
    @ObservationIgnored private var edits: [PlaygroundPlace: String] = [:]
    @ObservationIgnored private let frames: PlaygroundFrames
    @ObservationIgnored private let shipped: PlaygroundFrames?
    @ObservationIgnored private let guide: URL?

    public init(guide: URL?, examples: URL?, frames: PlaygroundFrames) {
        self.guide = guide
        shipped = examples.map(PlaygroundFrames.init)
        self.frames = frames
    }

    public var title: String {
        query.isEmpty ? page.title : "Search"
    }

    public func read() {
        let text = guide.flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? ""
        blocks = PlaygroundPage.blocks(in: Guide(text: text, pages: [:]))
        examples = shipped?.read(as: .example) ?? []
        mine = frames.read()
        index()
        if trail.back.isEmpty, trail.forward.isEmpty, let first = (blocks + examples).first { trail.land(first.place) }
        show()
    }

    public func open(at place: PlaygroundPlace?) -> Bool {
        guard let place else { return true }
        guard pages[place] != nil else { return false }
        save()
        query = ""
        trail.land(place)
        show()
        return true
    }

    public func go(_ place: PlaygroundPlace) {
        guard place != trail.now.value || !query.isEmpty else { return }
        save()
        let remembers = query.isEmpty
        query = ""
        trail.go(place, remembers: remembers)
        show()
    }

    public func goBack() {
        save()
        trail.goBack()
        show()
    }

    public func goForward() {
        save()
        trail.goForward()
        show()
    }

    public func search(_ words: String) {
        guard words != query else { return }
        query = words
        let folded = words.trimmingCharacters(in: .whitespaces).folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
        found = folded.isEmpty ? [] : (mine + blocks + examples).filter { $0.words.contains(folded) }
    }

    public func edit(_ next: String) {
        guard next != text else { return }
        edits[trail.now.value] = next
        show()
    }

    public func makeFrame() {
        save()
        let taken = Set(mine.map(\.title))
        let name = (1...).lazy.map { "Frame \($0)" }.first { !taken.contains($0) } ?? "Frame"
        frames.write(text, named: name)
        let made = PlaygroundPage(PlaygroundPlace(.mine, name), text: text)
        mine.append(made)
        index()
        go(made.place)
    }

    public func remove(_ place: PlaygroundPlace) {
        guard place.kind == .mine, pages[place] != nil else { return }
        frames.remove(named: place.name)
        mine.removeAll { $0.place == place }
        edits[place] = nil
        index()
        trail.keep { $0 != place }
        if trail.now.value == place, let first = (blocks + examples).first { trail.land(first.place) }
        show()
    }

    public func save() {
        let place = trail.now.value
        guard place.kind == .mine, let edit = edits[place], let index = mine.firstIndex(where: { $0.place == place }) else { return }
        frames.write(edit, named: place.name)
        mine[index] = PlaygroundPage(place, text: edit)
        edits[place] = nil
        self.index()
    }

    private func index() {
        pages = Dictionary((mine + blocks + examples).map { ($0.place, $0) }) { first, _ in first }
    }

    private func show() {
        if let shown = pages[trail.now.value], shown != page { page = shown }
        let next = edits[trail.now.value] ?? page.text
        let check = FrameCheck(text: next)
        let nextFaults = next.isEmpty ? [] : FrameFault.faults(check.lineFaults + check.sheetFaults, in: next).sorted { ($0.line ?? .max) < ($1.line ?? .max) }
        if next != text { text = next }
        if check.output != output { output = check.output }
        if nextFaults != faults { faults = nextFaults }
    }
}
