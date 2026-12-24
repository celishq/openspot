import Foundation

public struct CardStack: Equatable, Sendable {
    public static let limit = 20

    public struct Shown: Equatable, Sendable {
        let page: String
        let index: Int
    }

    public let id: String
    public let pages: [String]

    init?(order: [String], nodes: [String: ViewNode]) {
        guard let stack = order.lazy.compactMap({ nodes[$0] }).first(where: { $0.kind == .box && BoxRole(of: $0.block) == .stack }) else { return nil }
        id = stack.id
        pages = Array(stack.children.filter { nodes[$0]?.kind == .box }.prefix(Self.limit))
    }

    public var hasPages: Bool {
        pages.count > 1
    }

    public func index(of shown: Shown?) -> Int {
        guard let shown, !pages.isEmpty else { return 0 }
        return pages.firstIndex(of: shown.page) ?? min(shown.index, pages.count - 1)
    }

    func shown(at index: Int) -> Shown? {
        pages.indices.contains(index) ? Shown(page: pages[index], index: index) : nil
    }
}
