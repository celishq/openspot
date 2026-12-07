public struct ListShape: Equatable, Sendable {
    public let search: ItemSearch
    public let perLine: Int
    public let hotkeys: Bool
    public var opensPeek = false
}
