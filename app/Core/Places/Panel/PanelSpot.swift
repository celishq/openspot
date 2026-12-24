import Foundation

public struct PanelSpot: Equatable, Sendable {
    public let size: SpotSize
    public let cell: PanelCell?

    public init(size: SpotSize, cell: PanelCell?) {
        self.size = size
        self.cell = cell
    }
}
