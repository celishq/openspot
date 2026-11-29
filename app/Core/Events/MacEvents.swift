import Foundation

public protocol MacEvents: AnyObject, Sendable {
    @MainActor func listen(_ heard: @escaping @MainActor (AppSignal) -> Void)
    @MainActor var clipboardCount: Int { get }
    @MainActor var frontApp: FrontApp? { get }
    @MainActor var idleSeconds: TimeInterval { get }
    @MainActor func measureLoad() -> LoadSample
}

extension MacEvents {
    @MainActor public var frontApp: FrontApp? { nil }
}
