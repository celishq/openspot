import Foundation

public struct RequestStack: Equatable, Sendable {
    public static let limit = 20
    static let rows = 2

    static var room: CGFloat {
        SpotTokens.height(rows: rows) + SpotTokens.rowGap
    }

    public private(set) var requests: [PanelRequest] = []
    public private(set) var index = 0

    public var shown: PanelRequest? {
        requests.indices.contains(index) ? requests[index] : nil
    }

    mutating func add(_ request: PanelRequest) -> Bool {
        guard requests.count < Self.limit else { return false }
        requests.append(request)
        return true
    }

    mutating func step(by steps: Int) {
        index = max(0, min(requests.count - 1, index + steps))
    }

    mutating func show(_ id: PanelRequest.ID) {
        index = requests.firstIndex { $0.id == id } ?? index
    }

    mutating func remove(_ ids: Set<PanelRequest.ID>) {
        let before = requests.prefix(index).count { ids.contains($0.id) }
        requests.removeAll { ids.contains($0.id) }
        index = max(0, min(requests.count - 1, index - before))
    }
}
