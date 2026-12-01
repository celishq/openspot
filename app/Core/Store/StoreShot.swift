import Foundation

public enum StoreShot: Hashable, Sendable {
    case card(SpotSize)
    case sheet

    public var label: String {
        switch self {
        case .card(let size): "\(size.columns)×\(size.rows)"
        case .sheet: "Sheet"
        }
    }

    public var name: String {
        switch self {
        case .card(let size): size.name
        case .sheet: "sheet"
        }
    }

    public init?(name: String) {
        if name == "sheet" {
            self = .sheet
        } else if let size = SpotSize(name: name) {
            self = .card(size)
        } else {
            return nil
        }
    }

    static func main(of shots: [StoreShot], size: SpotSize) -> StoreShot? {
        shots.contains(.card(size)) ? .card(size) : shots.first
    }

    static func all(of samples: [SpotSample]) -> [StoreShot] {
        let cards = SpotSize.all.filter { size in samples.contains { $0.frame.face.draws(on: size) } }
        let sheet = samples.contains { !$0.frame.items.isEmpty || !SheetParts(output: $0.frame).parts.isEmpty }
        return cards.map(Self.card) + (sheet ? [.sheet] : [])
    }
}
