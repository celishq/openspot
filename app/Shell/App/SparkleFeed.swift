import AppKit
@preconcurrency import Sparkle
import OpenspotCore

@MainActor
final class SparkleFeed: NSObject, UpdateFeed, SPUUpdaterDelegate, SPUStandardUserDriverDelegate {
    private static let keptKey = "FoundUpdate"

    private lazy var controller = SPUStandardUpdaterController(startingUpdater: false, updaterDelegate: self, userDriverDelegate: self)
    private weak var update: AppUpdate?
    private var downloadsOnce = false
    private var showsWindow = false

    static func update(onFound: @escaping @MainActor @Sendable (String) -> Void) -> AppUpdate? {
        guard let key = Bundle.main.object(forInfoDictionaryKey: "SUPublicEDKey") as? String, !key.isEmpty else { return nil }
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? ""
        let kept = FoundUpdate(record: UserDefaults.standard.dictionary(forKey: keptKey) as? [String: String], newerThan: build)
        let feed = SparkleFeed()
        let update = AppUpdate(feed: feed, kept: kept, onFound: onFound)
        feed.update = update
        return update
    }

    var isAutomatic: Bool {
        get { !downloadsOnce && controller.updater.automaticallyDownloadsUpdates }
        set {
            downloadsOnce = false
            controller.updater.automaticallyDownloadsUpdates = newValue
        }
    }

    var isBusy: Bool {
        controller.updater.sessionInProgress
    }

    func start() {
        controller.startUpdater()
    }

    func check() {
        NSApp.activate(ignoringOtherApps: true)
        start()
        controller.checkForUpdates(nil)
    }

    func download() {
        if !isAutomatic {
            controller.updater.automaticallyDownloadsUpdates = true
            downloadsOnce = true
        }
        controller.updater.checkForUpdatesInBackground()
    }

    func keep(_ found: FoundUpdate?) {
        UserDefaults.standard.set(found?.record, forKey: Self.keptKey)
    }

    private func endDownloadOnce() {
        if downloadsOnce { isAutomatic = false }
    }

    nonisolated func updater(_ updater: SPUUpdater, shouldProceedWithUpdate item: SUAppcastItem, updateCheck: SPUUpdateCheck) throws {
        guard updateCheck == .updatesInBackground else { return }
        let found = FoundUpdate(item)
        try MainActor.assumeIsolated {
            endDownloadOnce()
            if update?.downloads(found) == false { throw CancellationError() }
        }
    }

    nonisolated func updater(
        _ updater: SPUUpdater,
        willInstallUpdateOnQuit item: SUAppcastItem,
        immediateInstallationBlock immediateInstallHandler: @escaping () -> Void
    ) -> Bool {
        let found = FoundUpdate(item)
        nonisolated(unsafe) let install = immediateInstallHandler
        MainActor.assumeIsolated { update?.downloaded(found) { install() } }
        return true
    }

    nonisolated func updater(_ updater: SPUUpdater, didFinishUpdateCycleFor updateCheck: SPUUpdateCheck, error: (any Error)?) {
        let isUpToDate = (error as? NSError).map { $0.domain == SUSparkleErrorDomain && $0.code == Int(SUError.noUpdateError.rawValue) } ?? false
        MainActor.assumeIsolated {
            endDownloadOnce()
            update?.checkEnded(isUpToDate: isUpToDate)
        }
    }

    nonisolated var supportsGentleScheduledUpdateReminders: Bool {
        true
    }

    nonisolated func standardUserDriverWillHandleShowingUpdate(
        _ handleShowingUpdate: Bool,
        forUpdate update: SUAppcastItem,
        state: SPUUserUpdateState
    ) {
        guard handleShowingUpdate else { return }
        MainActor.assumeIsolated {
            guard !showsWindow else { return }
            showsWindow = true
            AppPresence.open()
        }
    }

    nonisolated func standardUserDriverWillFinishUpdateSession() {
        MainActor.assumeIsolated {
            guard showsWindow else { return }
            showsWindow = false
            AppPresence.close()
        }
    }
}

private extension FoundUpdate {
    init(_ item: SUAppcastItem) {
        self.init(version: item.displayVersionString, build: item.versionString)
    }
}
