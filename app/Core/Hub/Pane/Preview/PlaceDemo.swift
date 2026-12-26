import Foundation

public struct PlaceDemo: Equatable {
    public let query: String
    public var isPlaceholder = false
    public let rows: [SpotsModel.Entry]
    public let placements: [SpotPlacement]
    public let chip: Icon?

    var covers: CGRect {
        placements.isEmpty ? .null : .infinite
    }
}
