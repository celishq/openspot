import CoreGraphics
import Foundation

struct FloatLook: Equatable, Sendable {
    var size: CGSize?
    var showsPeek = false

    init(size: CGSize? = nil, showsPeek: Bool = false) {
        self.size = size
        self.showsPeek = showsPeek
    }

    init?(kept values: [Double]) {
        guard [1, 3].contains(values.count), values.allSatisfy(\.isFinite) else { return nil }
        self.init(size: values.count == 3 ? CGSize(width: values[1], height: values[2]) : nil, showsPeek: values[0] == 1)
    }

    var kept: [Double] {
        [showsPeek ? 1 : 0] + (size.map { [$0.width, $0.height] } ?? [])
    }
}
