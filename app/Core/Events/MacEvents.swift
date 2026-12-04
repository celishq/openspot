import Foundation

public protocol MacEvents: AnyObject, Sendable {
    @MainActor func listen(_ heard: @escaping @MainActor (AppSignal) -> Void)
    @MainActor func watch(_ watch: MacWatch)
    @MainActor var clipboardCount: Int { get }
    @MainActor var frontApp: FrontApp? { get }
    @MainActor var idleSeconds: TimeInterval { get }
    @MainActor func measureLoad() -> LoadSample
    @MainActor var inputIdleSeconds: TimeInterval { get }
    @MainActor func readDisplays() -> [MacDisplay]
    @MainActor func allowSleep()
}

extension MacEvents {
    @MainActor public var inputIdleSeconds: TimeInterval { idleSeconds }
    @MainActor public func readDisplays() -> [MacDisplay] { [] }
    @MainActor public func allowSleep() {}
    @MainActor public var frontApp: FrontApp? { nil }
    @MainActor public func watch(_ watch: MacWatch) {}
}
