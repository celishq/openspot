import CoreGraphics
import OpenspotCore

enum SpotWindowChange: Sendable {
    case opened(CGWindowID, WindowKind, String, isNew: Bool)
    case closed(CGWindowID, WindowKind, String)
}
