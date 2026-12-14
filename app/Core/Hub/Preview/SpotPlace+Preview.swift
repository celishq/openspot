import Foundation

extension SpotPlace {
    public var hasPreview: Bool {
        self != .float
    }

    public var isPreviewInPane: Bool {
        hasPreview && self != .menuBar
    }
}
