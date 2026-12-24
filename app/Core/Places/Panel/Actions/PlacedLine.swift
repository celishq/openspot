import CoreGraphics

public struct PlacedLine: Identifiable, Equatable, Sendable {
    public let line: MenuLine
    public let rect: CGRect

    public var id: MenuLine { line }
}
