import Foundation

public struct PlaceDemo: Equatable {
    public let query: String
    public let rows: [SpotsModel.Entry]
    public let placements: [SpotPlacement]
    public let chip: AttachmentChip.Look?

    var covers: CGRect {
        placements.isEmpty ? .null : .infinite
    }
}
