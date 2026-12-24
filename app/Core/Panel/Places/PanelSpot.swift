import Foundation

public struct PanelSpot: Equatable, Sendable {
    public let size: SpotSize
    public let cell: PanelCell?
    public let rows: Int

    public init(size: SpotSize, cell: PanelCell?, rows: Int? = nil) {
        self.size = size
        self.cell = cell
        self.rows = rows ?? size.rows
    }
}
