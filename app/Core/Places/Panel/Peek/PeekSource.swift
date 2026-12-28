enum PeekSource: Equatable, Sendable {
    case item(SpotItem)
    case field(String, title: String, blocks: [TextBlock])

    var run: String {
        switch self {
        case .item(let item): item.run
        case .field(let id, _, _): id
        }
    }
}
