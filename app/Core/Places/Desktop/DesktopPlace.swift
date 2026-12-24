public struct DesktopPlace: Equatable, Sendable {
    public let display: String
    public let cell: PanelCell

    public init(display: String, cell: PanelCell) {
        self.display = display
        self.cell = cell
    }

    public init?(text: String) {
        let parts = text.split(separator: " ", maxSplits: 1)
        guard parts.count == 2, let cell = PanelCell(text: String(parts[1])) else { return nil }
        self.init(display: String(parts[0]), cell: cell)
    }

    public var text: String {
        "\(display) \(cell.row) \(cell.column)"
    }
}
