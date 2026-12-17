import Foundation

public struct KeptAccess: Sendable {
    private let kept: @Sendable () -> AccessStatus
    private let fresh: @Sendable () async -> AccessStatus
    private let renew: @Sendable () async -> Void
    private let request: @Sendable () async -> Void
    private let openSettings: @Sendable () async -> Void

    public init(
        kept: @escaping @Sendable () -> AccessStatus,
        fresh: @escaping @Sendable () async -> AccessStatus,
        renew: @escaping @Sendable () async -> Void,
        request: @escaping @Sendable () async -> Void,
        openSettings: @escaping @Sendable () async -> Void
    ) {
        self.kept = kept
        self.fresh = fresh
        self.renew = renew
        self.request = request
        self.openSettings = openSettings
    }

    public func status() async -> AccessStatus {
        let answer = kept()
        guard answer == .unasked else { return answer }
        let real = await fresh()
        guard real == .allowed || real == .denied else { return .unasked }
        await renew()
        return real
    }

    public func ask() async -> AccessStatus? {
        var answer = await status()
        if answer == .unasked {
            await request()
            answer = await status()
            if answer == .denied { return .denied }
        }
        if answer == .allowed { return .allowed }
        await openSettings()
        return nil
    }
}
