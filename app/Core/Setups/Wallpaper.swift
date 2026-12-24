public struct Wallpaper: Equatable, Sendable {
    static let table = "wallpapers"
    static let setting = "wallpaper"

    public let display: String
    public let picture: String?

    public init(display: String, picture: String?) {
        self.display = display
        self.picture = picture
    }

    init?(_ table: ConfigDocument.Table) {
        guard case .string(let display)? = table["display"], case .string(let picture)? = table["picture"] else { return nil }
        self.init(display: display, picture: picture)
    }

    var table: ConfigDocument.Table {
        ConfigDocument.Table(Self.table, [("display", .string(display)), ("picture", picture.map(ConfigDocument.Value.string))])
    }
}
