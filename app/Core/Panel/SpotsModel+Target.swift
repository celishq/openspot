import Foundation

extension SpotsModel {
    public struct Target {
        public enum Place {
            case card
            case row(SpotItem)
            case chip(AttachmentChip)
        }

        public let entry: Entry
        public let place: Place

        public init(entry: Entry, item: SpotItem?) {
            self.entry = entry
            place = item.map(Place.row) ?? .card
        }

        public init(entry: Entry, chip: AttachmentChip) {
            self.entry = entry
            place = .chip(chip)
        }

        public var item: SpotItem? {
            if case .row(let item) = place { item } else { nil }
        }

        public var chip: AttachmentChip? {
            if case .chip(let chip) = place { chip } else { nil }
        }

        public var thing: Subject? {
            chip?.value ?? item.flatMap(Subject.init(row:))
        }
    }
}
