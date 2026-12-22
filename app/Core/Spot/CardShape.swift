import Foundation

public struct CardShape: Equatable, Sendable {
    public static let rowRange = 1...4
    static let keys: Set<String> = [RootKey.frame.rawValue, RootKey.rows.rawValue, RootKey.classes.rawValue]

    public var rows: Int?
    public var isEmpty = false

    public init(rows: Int? = nil, isEmpty: Bool = false) {
        self.rows = rows
        self.isEmpty = isEmpty
    }

    public func shaping(_ size: SpotSize) -> SpotSize {
        rows.map { SpotSize(columns: size.columns, rows: $0) } ?? size
    }

    func offeredSizes(of written: [SpotSize]) -> [SpotSize] {
        written.map(shaping).reduce(into: []) { sizes, size in if !sizes.contains(size) { sizes.append(size) } }
    }

    func keptSize(of pick: SpotSize, in written: [SpotSize]) -> SpotSize {
        rows == nil ? pick : written.first { $0.columns == pick.columns } ?? pick
    }

    static func isOffCard(_ block: TextBlock) -> Bool {
        block.value(ViewNode.parentKey) != nil || block.value(ViewNode.classKey)?.split(separator: " ").contains("card:hidden") == true
    }

    static func rows(in head: TextBlock?) -> Int? {
        head?.value(RootKey.rows.rawValue).flatMap(Int.init).flatMap { rowRange.contains($0) ? $0 : nil }
    }
}
