import Foundation

extension SpotPlace {
    public var hasPreview: Bool {
        self != .float && self != .desktop
    }

    public var isPreviewInPane: Bool {
        hasPreview && self != .menuBar
    }
}
