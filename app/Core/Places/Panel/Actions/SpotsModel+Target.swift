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
        public let home: SheetPlace

        public init(entry: Entry, item: SpotItem?, in home: SheetPlace = .panel) {
            self.entry = entry
            self.home = home
            place = item.map(Place.row) ?? .card
        }

        public init(entry: Entry, chip: AttachmentChip) {
            self.entry = entry
            home = .panel
            place = .chip(chip)
        }

        init(entry: Entry, files: Thing) {
            self.entry = entry
            home = .panel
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
