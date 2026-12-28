import CoreGraphics
import Foundation

public struct FloatLook: Equatable, Sendable {
    public private(set) var size: CGSize
    public private(set) var widthWithPeek: CGFloat
    public private(set) var showsPeek: Bool

    init(size: CGSize, widthWithPeek: CGFloat = 0, showsPeek: Bool = false) {
        self.size = Self.fitted(size)
        self.widthWithPeek = max(widthWithPeek, SpotTokens.floatWidthWithPeek, self.size.width)
        self.showsPeek = showsPeek
    }

    init?(kept values: [Double]) {
        guard values.count == 4, values.allSatisfy(\.isFinite) else { return nil }
        self.init(size: CGSize(width: values[0], height: values[1]), widthWithPeek: values[2], showsPeek: values[3] == 1)
    }

    var kept: [Double] {
        [size.width, size.height, widthWithPeek, showsPeek ? 1 : 0]
    }

    public var window: CGSize {
        CGSize(width: showsPeek ? widthWithPeek : size.width, height: size.height)
    }

    func resized(to window: CGSize) -> FloatLook {
        showsPeek
            ? FloatLook(size: CGSize(width: min(size.width, window.width), height: window.height), widthWithPeek: window.width, showsPeek: true)
            : FloatLook(size: window, widthWithPeek: widthWithPeek)
    }

    func togglingPeek() -> FloatLook {
        FloatLook(size: size, widthWithPeek: widthWithPeek, showsPeek: !showsPeek)
    }

    private static func fitted(_ size: CGSize) -> CGSize {
        CGSize(width: max(size.width, SpotTokens.floatMinSize.width), height: max(size.height, SpotTokens.floatMinSize.height))
    }
}
