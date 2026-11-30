import Foundation

extension SpotsModel {
    public struct Target {
        public enum Place {
            case card
            case row(SpotItem)
            case chip(Subject)
            case waiting(AttachmentChip)
        }

        public let entry: Entry
        public let place: Place

        public init(entry: Entry, item: SpotItem?) {
            self.entry = entry
            place = item.map(Place.row) ?? .card
        }

        public init(entry: Entry, chip: Subject) {
            self.entry = entry
            place = .chip(chip)
        }

        init(entry: Entry, waiting chip: AttachmentChip) {
            self.entry = entry
            place = .waiting(chip)
        }

        public var isChip: Bool {
            switch place {
            case .chip, .waiting: true
            case .card, .row: false
            }
        }

        var waiting: AttachmentChip? {
            if case .waiting(let chip) = place { chip } else { nil }
        }

        func showsSameChip(as other: Target) -> Bool {
            entry.id == other.entry.id && chip == other.chip && waiting == other.waiting
        }

        public var item: SpotItem? {
            if case .row(let item) = place { item } else { nil }
        }

        public var chip: Subject? {
            if case .chip(let value) = place { value } else { nil }
        }
    }
}
