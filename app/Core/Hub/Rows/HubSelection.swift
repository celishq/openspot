import Foundation
import Observation

@MainActor
@Observable
public final class HubSelection {
    public private(set) var picked: String?
    public private(set) var marked: [String] = []
    public private(set) var chosen: Set<String> = []
    public private(set) var choice = HubChoice()
    @ObservationIgnored private(set) var isCleared = false
    @ObservationIgnored private var anchor: String?

    func pick(_ id: String?) {
        if id != nil { isCleared = false }
        if id != picked { picked = id }
    }

    func start(at id: String?) {
        pick(id)
        anchor = id
        mark([])
    }

    func clear() {
        isCleared = true
        start(at: nil)
    }

    func mark(_ next: [String]) {
        let kept = next.count > 1 ? next : []
        if kept != marked { marked = kept }
    }

    func mark(_ next: [String], from id: String) {
        anchor = id
        mark(next)
    }

    func toggle(_ id: String) -> String? {
        var next = marked.isEmpty ? picked.map { [$0] } ?? [] : marked
        if let index = next.firstIndex(of: id) {
            next.remove(at: index)
        } else {
            next.append(id)
        }
        mark(next, from: id)
        return next.last
    }

    func extend(to id: String, in list: [String]) -> Bool {
        guard let end = list.firstIndex(of: id) else { return false }
        let start = (anchor ?? picked).flatMap { list.firstIndex(of: $0) } ?? end
        mark(Array(list[min(start, end)...max(start, end)]))
        return true
    }

    func items(in list: [HubListItem]) -> [HubListItem] {
        guard !marked.isEmpty else { return list.filter { $0.id == picked } }
        return marked.compactMap { id in list.first { $0.id == id } }
    }

    func settle(in list: [HubListItem]) {
        let nextChosen = marked.isEmpty ? Set(picked.map { [$0] } ?? []) : Set(marked)
        if nextChosen != chosen { chosen = nextChosen }
        let nextChoice = HubChoice(items(in: list))
        if nextChoice != choice { choice = nextChoice }
    }
}
