import Foundation

extension SpotsModel {
    public struct Target {
        public enum Place {
            case card
            case row(SpotItem)
            case chip(AttachmentChip)
            case files(Thing)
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

        init(entry: Entry, files: Thing) {
            self.entry = entry
            place = .files(files)
        }

        public var item: SpotItem? {
            if case .row(let item) = place { item } else { nil }
        }

        public var chip: AttachmentChip? {
            if case .chip(let chip) = place { chip } else { nil }
        }

        var files: Thing? {
            if case .files(let files) = place { files } else { nil }
        }

        public var thing: Thing? {
            chip?.value ?? files ?? item.flatMap(Thing.init(row:))
        }
    }
}
