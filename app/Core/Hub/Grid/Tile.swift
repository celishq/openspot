import Foundation

public struct Tile: Identifiable, Equatable, Sendable {
    public let id: String
    public let spot: Spot
    public let isInStore: Bool
    public let title: String
    public let line: String
    public let note: String?
    public let mark: HubMark?
    public let standing: CardStanding?
    public let size: SpotSize
    public let card: SampleCard?
    public let level: SpotLevel?

    init?(_ item: HubListItem, card: SampleCard?) {
        guard let spot = item.spot else { return nil }
        id = item.id
        self.spot = spot
        isInStore = !item.isYours
        title = item.title
        line = item.line
        note = item.note
        mark = item.mark
        standing = item.cardStanding
        size = item.cardSize(with: card) ?? spot.size
        self.card = card
        let level = isInStore ? SpotReach(spot: spot).level : nil
        self.level = level?.isMarked == true ? level : nil
    }

    public var caption: String? {
        isInStore && !line.isEmpty ? line : nil
    }

    public var hasFoot: Bool {
        isInStore
    }

    public var spoken: String {
        [line, mark?.title, level?.title, standing?.title].compactMap(\.self).filter { !$0.isEmpty }.joined(separator: ", ")
    }

    public var hint: String? {
        let words = switch mark {
        case .needsYou, .update, .changed, .running, .off: [mark?.title]
        case .installed: [mark?.title, note]
        case .get, nil: [note]
        }
        let told = isInStore ? [] : [line.isEmpty ? nil : line]
        let lines = (told + [level?.title] + words + [standing?.title]).compactMap(\.self)
        return lines.isEmpty ? nil : lines.joined(separator: "\n")
    }
}
