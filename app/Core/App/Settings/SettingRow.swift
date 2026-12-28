import Foundation

public struct SettingRow: PrintedRecord, Equatable, Identifiable, Sendable {
    public enum Kind: String, Encodable, Sendable {
        case key, field, toggle, choice, secret, text, file, files, list, form, items, channels, sound
    }

    private enum CodingKeys: String, CodingKey {
        case item, spot, name, key, title, value, kind, section, icon, detail, options, `default`, changeable, turns, takes, pictures
    }

    static let secretValue = "set"
    static let unreadValue = ""
    static let segmentedChoices = 3

    public let item: String
    public let spot: String
    public let name: String
    public let key: String
    public let title: String
    public let value: String?
    public let kind: Kind
    public let section: SettingsPage.Section?
    public let icon: String
    public let detail: String?
    public let options: [String]?
    public let `default`: String?
    public let changeable: Bool?
    public let turns: Bool?
    public let takes: [String]?
    public let pictures: String?
    public let group: Group
    let isReadOnly: Bool

    public var pick: FilePick {
        FilePick(takes: takes ?? [])
    }

    public var isSpotKey: Bool {
        kind == .key && spot != ReservedSetting.appSpot && !isPanelShortcut
    }

    public var isPanelShortcut: Bool {
        key == ReservedSetting.panelShortcut
    }

    var showsItsDefault: Bool {
        isPanelShortcut || group == .use || place != nil
    }

    public var defaultWord: String {
        "Default (\(`default`.map { kind == .sound ? Sound(text: $0)?.name ?? $0 : $0 } ?? ""))"
    }

    public var followsApp: Bool {
        group == .notifications
    }

    init(spot: String, name: String, key: String, title: String, value: String?, kind: Kind, section: SettingsPage.Section?, icon: String, detail: String? = nil, options: [String] = [], default: String? = nil, isChangeable: Bool = false, takesTurns: Bool = false, takes: [String] = [], pictures: String? = nil, group: Group = .own, isReadOnly: Bool = false) {
        item = Self.item(key, of: spot)
        self.spot = spot
        self.name = name
        self.key = key
        self.title = title
        self.value = value
        self.kind = kind
        self.section = section
        self.icon = icon
        self.detail = detail
        self.options = options.isEmpty ? nil : options
        self.default = `default`
        changeable = isChangeable ? true : nil
        turns = takesTurns ? true : nil
        self.takes = takes.isEmpty ? nil : takes
        self.pictures = pictures
        self.group = group
        self.isReadOnly = isReadOnly
    }

    static func item(_ key: String, of spot: String) -> String {
        "\(spot)/\(key)"
    }

    public func draft(_ typed: String) -> String? {
        typed == value ?? "" ? nil : typed
    }

    public var id: String {
        item
    }

    public var isChangeable: Bool {
        changeable == true
    }

    public var action: String? {
        if case .command(let id)? = GlobalKey.Act(setting: key) { id } else { nil }
    }

    public var isOfApp: Bool {
        spot == ReservedSetting.appSpot
    }

    public var choices: [String] {
        options ?? []
    }

    public var segments: [(title: String, value: String)] {
        (followsApp ? [(defaultWord, "")] : []) + choices.map { ($0, $0) }
    }

    public var isSegmented: Bool {
        (2...Self.segmentedChoices).contains(segments.count)
    }

    public func picture(of choice: String) -> URL? {
        pictures.map { Manifest.Parameter.picture(of: choice, in: URL(fileURLWithPath: $0, isDirectory: true)) }
    }

    var blocks: [[(String, String?)]] {
        [[("item", item), ("spot", spot), ("name", name), ("key", key), ("title", title), ("value", value), ("kind", kind.rawValue), ("section", section?.rawValue ?? "spot"), ("icon", icon), ("detail", detail), ("options", options?.joined(separator: ",")), ("default", `default`), ("changeable", changeable.map(String.init)), ("turns", turns.map(String.init)), ("takes", takes?.joined(separator: ",")), ("pictures", pictures)]]
    }
}
