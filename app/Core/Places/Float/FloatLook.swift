import CoreGraphics
import Foundation

struct FloatLook: Equatable, Sendable {
    var size: CGSize?
    var showsPeek = false
    var isPinned = false

    init(size: CGSize? = nil, showsPeek: Bool = false, isPinned: Bool = false) {
        self.size = size
        self.showsPeek = showsPeek
        self.isPinned = isPinned
    }

    init?(kept values: [Double]) {
        guard [1, 3].contains(values.count), values.allSatisfy(\.isFinite), let marks = Int(exactly: values[0]) else { return nil }
        self.init(size: values.count == 3 ? CGSize(width: values[1], height: values[2]) : nil, showsPeek: marks & 1 != 0, isPinned: marks & 2 != 0)
    }

    var kept: [Double] {
        [(showsPeek ? 1 : 0) + (isPinned ? 2 : 0)] + (size.map { [$0.width, $0.height] } ?? [])
    }
}
