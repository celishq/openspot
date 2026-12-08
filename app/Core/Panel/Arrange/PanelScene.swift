import Foundation

public struct PanelScene: Equatable, Sendable {
    public let arranging: ArrangeMode?
    public let search: String?
    public let isLight: Bool

    public init(arranging: ArrangeMode? = nil, search: String? = nil, isLight: Bool = false) {
        self.arranging = arranging
        self.search = search
        self.isLight = isLight
    }
}
