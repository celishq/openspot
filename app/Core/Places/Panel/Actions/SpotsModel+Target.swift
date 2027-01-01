import Foundation

extension SpotsModel {
    public struct Target {
        public enum Place {
            case card
            case rows([SpotItem], arePicked: Bool)
            case chip(AttachmentChip)
            case files(Thing)
        }

        public let entry: Entry
        public let place: Place
        public let home: SheetPlace

        public init(entry: Entry, item: SpotItem?, in home: SheetPlace = .panel) {
            self.entry = entry
            self.home = home
            place = item.map { .rows([$0], arePicked: false) } ?? .card
        }

        @MainActor init(entry: Entry, item: SpotItem?, of run: SpotRun?, isAlone: Bool = false, in home: SheetPlace = .panel) {
            let rows = run?.selectedPart == nil ? run?.list.acted(on: item, isAlone: isAlone) ?? [] : []
            self.entry = entry
            self.home = home
            place = rows.isEmpty ? item.map { .rows([$0], arePicked: false) } ?? .card : .rows(rows, arePicked: true)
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
            rows.count == 1 ? rows[0] : nil
        }

        var rows: [SpotItem] {
            if case .rows(let rows, _) = place { rows } else { [] }
        }

        var picked: [SpotItem] {
            if case .rows(let rows, arePicked: true) = place { rows } else { [] }
        }

        var isSeveral: Bool {
            rows.count > 1
        }

        @MainActor var frameActions: [CommandAction] {
            entry.spot.frameActions(for: rows)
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
