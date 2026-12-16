import Foundation

@MainActor
public final class AppUpdate {
    public typealias Install = @MainActor @Sendable () -> Void

    private enum State {
        case none
        case found(FoundUpdate)
        case installing(FoundUpdate, CheckedContinuation<Void, any Error>)
        case downloaded(FoundUpdate, Install)

        var found: FoundUpdate? {
            switch self {
            case .none: nil
            case .found(let found), .installing(let found, _), .downloaded(let found, _): found
            }
        }
    }

    private let feed: any UpdateFeed
    private let onFound: @MainActor @Sendable (String) -> Void
    private var state: State

    public nonisolated init(feed: any UpdateFeed, kept: FoundUpdate? = nil, onFound: @escaping @MainActor @Sendable (String) -> Void) {
        self.feed = feed
        self.onFound = onFound
        state = kept.map(State.found) ?? .none
    }

    public var version: String? {
        state.found?.version
    }

    public var isAutomatic: Bool {
        feed.isAutomatic
    }

    public func setAutomatic(_ isOn: Bool) {
        guard isOn != feed.isAutomatic else { return }
        feed.isAutomatic = isOn
        if isOn, case .found = state, !feed.isBusy { feed.download() }
    }

    public func start() {
        feed.start()
    }

    public func check() {
        feed.check()
    }

    public func install() async throws {
        switch state {
        case .none:
            throw SpotError.failed(1, "No update is ready. Run `openspot update check` first.")
        case .downloaded(_, let install):
            install()
        case .found(let found) where !feed.isBusy:
            try await withCheckedThrowingContinuation { waiting in
                state = .installing(found, waiting)
                feed.download()
            }
        case .found, .installing:
            throw SpotError.failed(1, "Openspot is already checking for an update. Try again in a minute.")
        }
    }

    public func downloads(_ found: FoundUpdate) -> Bool {
        if case .installing = state { return true }
        if feed.isAutomatic { return true }
        feed.keep(found)
        let isNew = version != found.version
        state = .found(found)
        if isNew { onFound(found.version) }
        return false
    }

    public func downloaded(_ found: FoundUpdate, install: @escaping Install) {
        let last = state
        state = .downloaded(found, install)
        if case .installing(_, let waiting) = last {
            waiting.resume()
            install()
        } else {
            onFound(found.version)
        }
    }

    public func checkEnded(isUpToDate: Bool) {
        let last = state
        switch last {
        case .none, .downloaded: return
        case .found(let found), .installing(let found, _): state = isUpToDate ? .none : .found(found)
        }
        if isUpToDate { feed.keep(nil) }
        guard case .installing(let found, let waiting) = last else { return }
        waiting.resume(throwing: SpotError.failed(1, isUpToDate
            ? "Openspot \(found.version) isn't available anymore."
            : "Openspot couldn't download the update. Check your internet connection, then try again."))
    }
}
