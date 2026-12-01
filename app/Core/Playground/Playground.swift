import Foundation
import Observation

@MainActor
@Observable
public final class Playground {
    public private(set) var mine: [PlaygroundPage] = []
    public private(set) var blocks: [PlaygroundPage] = []
    public private(set) var examples: [PlaygroundPage] = []
    public private(set) var trail: PageTrail<String>
    public private(set) var query = ""
    public private(set) var found: [PlaygroundPage] = []
    public private(set) var text = ""
    public private(set) var output = Frame.empty
    public private(set) var faults: [String] = []
    public private(set) var page = PlaygroundPage(kind: .mine, title: "", text: "")
    @ObservationIgnored private var edits: [String: String] = [:]
    @ObservationIgnored private let frames: PlaygroundFrames
    @ObservationIgnored private let guide: URL?
    @ObservationIgnored private let shipped: PlaygroundFrames?

    public init(guide: URL?, examples: URL?, frames: PlaygroundFrames) {
        self.guide = guide
        shipped = examples.map(PlaygroundFrames.init)
        self.frames = frames
        trail = PageTrail("")
    }

    public var title: String {
        query.isEmpty ? page.title : "Search"
    }

    public func read() {
        let text = guide.flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? ""
        blocks = PlaygroundPage.blocks(in: Guide(text: text, pages: [:]))
        examples = shipped?.read(as: .example) ?? []
        mine = frames.read()
        if trail.back.isEmpty, trail.forward.isEmpty, let first = (blocks + examples).first { trail.land(first.place) }
        show()
    }

    public func open(at place: String?) -> Bool {
        guard let place else { return true }
        guard page(place) != nil else { return false }
        save()
        query = ""
        trail.land(place)
        show()
        return true
    }

    public func go(_ place: String) {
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
        mine.append(PlaygroundPage(kind: .mine, title: name, text: text))
        go(PlaygroundPage(kind: .mine, title: name, text: text).place)
    }

    public func remove(_ place: String) {
        guard let gone = mine.first(where: { $0.place == place }) else { return }
        frames.remove(named: gone.title)
        mine.removeAll { $0 == gone }
        edits[place] = nil
        trail.keep { $0 != place }
        if trail.now.value == place { trail.land(blocks.first?.place ?? examples.first?.place ?? "") }
        show()
    }

    public func save() {
        let place = trail.now.value
        guard let edit = edits[place], let index = mine.firstIndex(where: { $0.place == place }) else { return }
        frames.write(edit, named: mine[index].title)
        mine[index] = PlaygroundPage(kind: .mine, title: mine[index].title, text: edit)
        edits[place] = nil
    }

    private func page(_ place: String) -> PlaygroundPage? {
        (mine + blocks + examples).first { $0.place == place }
    }

    private func show() {
        if let shown = page(trail.now.value), shown != page { page = shown }
        let next = edits[trail.now.value] ?? page.text
        let check = FrameCheck(text: next)
        let nextFaults = next.isEmpty ? [] : check.sheetFaults
        if next != text { text = next }
        if check.output != output { output = check.output }
        if nextFaults != faults { faults = nextFaults }
    }
}
