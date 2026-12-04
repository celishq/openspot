import Foundation

public protocol MacDisplays: Sendable {
    @MainActor func active() -> [MacDisplay]
    @MainActor func turn(_ id: UInt32, on: Bool) -> Bool
}
