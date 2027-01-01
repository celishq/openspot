public struct ListShape: Equatable, Sendable {
    public let search: SearchMode
    public let perLine: Int
    public let hotkeys: Bool
    public var opensPeek = false
    public var keepsRecent = true
    public var reorderAction: String?
    public var columns: ListColumns?
    public var picksMany = false
    public var mayGoOn = false
}
