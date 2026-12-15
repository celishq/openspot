import AppKit
@preconcurrency import Sparkle
import OpenspotCore

@MainActor
final class AppUpdate: NSObject, SPUUpdaterDelegate, SPUStandardUserDriverDelegate {
    private static let foundKey = "FoundUpdate"
    private static let busy = "Openspot is already checking for an update. Try again in a minute."
    private static let failed = "Openspot couldn't download the update. Check your internet connection, then try again."

    private(set) var readyVersion: String?
    private var controller: SPUStandardUpdaterController?
    private var install: (() -> Void)?
    private var showsWindow = false
    private var waiting: CheckedContinuation<Bool, any Error>?
    private var downloadsOnce = false
    private let onReady: @MainActor (String) -> Void

    init?(onReady: @escaping @MainActor (String) -> Void) {
        guard let key = Bundle.main.object(forInfoDictionaryKey: "SUPublicEDKey") as? String, !key.isEmpty else { return nil }
        self.onReady = onReady
        super.init()
        controller = SPUStandardUpdaterController(startingUpdater: false, updaterDelegate: self, userDriverDelegate: self)
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? ""
        readyVersion = FoundUpdate(record: UserDefaults.standard.dictionary(forKey: Self.foundKey) as? [String: String], newerThan: build)?.version
    }

    func start() {
        controller?.startUpdater()
    }

    func isAutomatic(_ isOn: Bool?) -> Bool? {
        guard let updater = controller?.updater else { return nil }
        guard let isOn, isOn != updater.automaticallyDownloadsUpdates else { return updater.automaticallyDownloadsUpdates }
        updater.automaticallyDownloadsUpdates = isOn
        if isOn, readyVersion != nil, install == nil, !updater.sessionInProgress { updater.checkForUpdatesInBackground() }
        return isOn
    }

    nonisolated func updater(_ updater: SPUUpdater, shouldProceedWithUpdate item: SUAppcastItem, updateCheck: SPUUpdateCheck) throws {
        let found = FoundUpdate(version: item.displayVersionString, build: item.versionString)
        try MainActor.assumeIsolated {
            guard !endDownloadOnce(), updateCheck == .updatesInBackground, controller?.updater.automaticallyDownloadsUpdates == false else { return }
            UserDefaults.standard.set(found.record, forKey: Self.foundKey)
            if readyVersion != found.version {
                readyVersion = found.version
                onReady(found.version)
            }
            throw CancellationError()
        }
    }

    nonisolated func updater(_ updater: SPUUpdater, didFinishUpdateCycleFor updateCheck: SPUUpdateCheck, error: (any Error)?) {
        MainActor.assumeIsolated {
            endDownloadOnce()
            waiting?.resume(throwing: SpotError.failed(1, Self.failed))
            waiting = nil
        }
    }

    @discardableResult
    private func endDownloadOnce() -> Bool {
        guard downloadsOnce else { return false }
        downloadsOnce = false
        controller?.updater.automaticallyDownloadsUpdates = false
        return true
    }

    nonisolated var supportsGentleScheduledUpdateReminders: Bool {
        true
    }

    nonisolated func updater(
        _ updater: SPUUpdater,
        willInstallUpdateOnQuit item: SUAppcastItem,
        immediateInstallationBlock immediateInstallHandler: @escaping () -> Void
    ) -> Bool {
        let version = item.displayVersionString
        nonisolated(unsafe) let handler = immediateInstallHandler
        MainActor.assumeIsolated {
            install = handler
            readyVersion = version
            if let waiting {
                self.waiting = nil
                waiting.resume(returning: true)
                handler()
            } else {
                onReady(version)
            }
        }
        return true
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

    func check() {
        NSApp.activate(ignoringOtherApps: true)
        start()
        controller?.checkForUpdates(nil)
    }

    func restart() async throws -> Bool {
        if let install {
            install()
            return true
        }
        guard readyVersion != nil, let updater = controller?.updater else { return false }
        guard waiting == nil, !updater.sessionInProgress else { throw SpotError.failed(1, Self.busy) }
        return try await withCheckedThrowingContinuation { continuation in
            waiting = continuation
            if !updater.automaticallyDownloadsUpdates {
                downloadsOnce = true
                updater.automaticallyDownloadsUpdates = true
            }
            updater.checkForUpdatesInBackground()
        }
    }
}
