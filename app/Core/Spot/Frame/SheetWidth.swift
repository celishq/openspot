import CoreGraphics

enum SheetWidth: Equatable, Sendable {
    static let key = RootKey.width.rawValue
    private static let whole = "full"
    private static let cells = 4...16

    case cells(Int)
    case full

    init?(text: String) {
        if text == Self.whole {
            self = .full
        } else if let count = Int(text), Self.cells.contains(count) {
            self = .cells(count)
        } else {
            return nil
        }
    }

    static func faults(in root: TextBlock?) -> [String] {
        guard let text = root?.value(key), SheetWidth(text: text) == nil else { return [] }
        return ["the frame has width=\(text). Use a count of cells from \(cells.lowerBound) to \(cells.upperBound), or \(whole)"]
    }

    func points(in room: CGFloat) -> CGFloat {
        switch self {
        case .cells(let count): min(SpotTokens.width(columns: count), room)
        case .full: room
        }
    }
}
