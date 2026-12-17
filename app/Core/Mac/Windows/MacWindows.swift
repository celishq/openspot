import Foundation

public protocol MacWindows: Sendable {
    func frame() async throws -> WindowFrame
    func move(_ move: WindowMove) async throws
    func list(of app: String?) async throws -> [MacWindow]
}

extension MacWindows {
    public func list(of app: String?) async throws -> [MacWindow] { [] }
}
