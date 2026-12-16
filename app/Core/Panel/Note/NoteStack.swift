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
        if notes.count == Self.limit {
            guard !note.isNews, let oldest = notes.first(where: \.isNews) else { return false }
            remove([oldest.id])
        }
        let place = note.isNews ? notes.count : notes.firstIndex(where: \.isNews) ?? notes.count
        if !notes.isEmpty, place <= index { index += 1 }
        notes.insert(note, at: place)
        return true
    }

    mutating func step(by steps: Int) {
        index = max(0, min(notes.count - 1, index + steps))
    }

    mutating func rewind() {
        index = 0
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
