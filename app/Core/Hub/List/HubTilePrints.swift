import CoreGraphics

public struct HubTilePrints<Print> {
    private let limit: Int
    private let bytes: (Print) -> Int
    private var kept: [String: Print] = [:]
    private var held = 0

    public init(limit: Int, bytes: @escaping (Print) -> Int) {
        self.limit = limit
        self.bytes = bytes
    }

    public subscript(id: String) -> Print? {
        kept[id]
    }

    public mutating func keep(_ print: Print, of id: String, sparing near: [String]) {
        held += bytes(print) - (kept[id].map(bytes) ?? 0)
        kept[id] = print
        guard held > limit else { return }
        let spared = Set(near).union([id])
        for far in kept.keys.filter({ !spared.contains($0) }) where held > limit {
            held -= kept.removeValue(forKey: far).map(bytes) ?? 0
        }
    }

    public func holds(_ count: Int, of size: Int) -> Bool {
        count * size <= limit
    }

    public mutating func empty() {
        kept = [:]
        held = 0
    }
}
