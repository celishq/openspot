import CoreGraphics
import Foundation

public enum LibraryZoom: String, Codable, Sendable, CaseIterable {
    case fit
    case half
    case threeQuarters
    case full

    public var scale: CGFloat? {
        switch self {
        case .fit: nil
        case .half: 0.5
        case .threeQuarters: 0.75
        case .full: 1
        }
    }

    public var name: String {
        switch self {
        case .fit: "Fit"
        case .half: "50%"
        case .threeQuarters: "75%"
        case .full: "100%"
        }
    }

    static func step(from scale: CGFloat, closer: Bool) -> LibraryZoom? {
        let steps = allCases.filter { $0.scale != nil }
        return closer ? steps.first { ($0.scale ?? 0) > scale + 0.001 } : steps.last { ($0.scale ?? 0) < scale - 0.001 }
    }
}
