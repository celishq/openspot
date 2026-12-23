import CoreGraphics
import Foundation

public struct SheetTop: Equatable, Sendable {
    public let header: CGFloat
    public let hasField: Bool

    public static let plain = SheetTop(header: 0, hasField: true)
    public static let bare = SheetTop(header: 0, hasField: false)

    public init(header: CGFloat, hasField: Bool) {
        self.header = header
        self.hasField = hasField
    }

    public init(showsRows: Bool, search: SearchMode, header: CGFloat) {
        self.init(header: header, hasField: showsRows && search != .off)
    }

    public var fieldY: CGFloat {
        SpotTokens.sheetFieldDrop + header
    }

    public var contentTop: CGFloat {
        fieldY + (hasField ? SpotTokens.partFieldRoom : 0)
    }

    public var partsRoom: CGFloat {
        SpotTokens.partsMaxHeight - header - (hasField ? SpotTokens.partFieldRoom : 0)
    }

    public var listRoom: CGFloat {
        SpotTokens.listRoom - header
    }
}
