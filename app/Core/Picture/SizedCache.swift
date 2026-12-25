import CoreGraphics

public struct SizedCache<Key: Hashable, Picture> {
    private let limit: Int
    private let bytes: (Picture) -> Int
    private var kept: [Key: Picture] = [:]
    private var held = 0

    public init(limit: Int, bytes: @escaping (Picture) -> Int) {
        self.limit = limit
        self.bytes = bytes
    }

    public subscript(id: Key) -> Picture? {
        kept[id]
    }

    public mutating func keep(_ picture: Picture, of id: Key, sparing near: [Key]) {
        held += bytes(picture) - (kept[id].map(bytes) ?? 0)
        kept[id] = picture
        guard held > limit else { return }
        let spared = Set(near).union([id])
        for far in kept.keys.filter({ !spared.contains($0) }) where held > limit {
            held -= kept.removeValue(forKey: far).map(bytes) ?? 0
        }
    }

    public var isEmpty: Bool {
        kept.isEmpty
    }

    public mutating func empty() {
        kept = [:]
        held = 0
    }
}
