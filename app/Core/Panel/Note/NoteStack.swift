import Foundation

public struct NoteStack: Equatable, Sendable {
    public static let limit = 20
    static let rows = 2

    static var room: CGFloat {
        SpotTokens.height(rows: rows) + SpotTokens.rowGap
    }

    public private(set) var notes: [PanelNote] = []
    public private(set) var index = 0

    public var shown: PanelNote? {
        notes.indices.contains(index) ? notes[index] : nil
    }

    mutating func add(_ note: PanelNote) -> Bool {
        guard notes.count < Self.limit else { return false }
        notes.append(note)
        return true
    }

    mutating func step(by steps: Int) {
        index = max(0, min(notes.count - 1, index + steps))
    }

    mutating func show(_ id: PanelNote.ID) {
        index = notes.firstIndex { $0.id == id } ?? index
    }

    mutating func remove(_ ids: Set<PanelNote.ID>) {
        let before = notes.prefix(index).count { ids.contains($0.id) }
        notes.removeAll { ids.contains($0.id) }
        index = max(0, min(notes.count - 1, index - before))
    }
}
