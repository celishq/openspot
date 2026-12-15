import XCTest
@testable import OpenspotCore

@MainActor
final class AppUpdateTests: XCTestCase {
    private let feed = FakeUpdateFeed()
    private let next = FoundUpdate(version: "0.2.0", build: "200")
    private var told: [String] = []
    private var installs = 0

    private func update(kept: FoundUpdate? = nil) -> AppUpdate {
        AppUpdate(feed: feed, kept: kept) { [weak self] in self?.told.append($0) }
    }

    private func reason(of work: () async throws -> Void) async -> String? {
        do { try await work() } catch { return (error as? SpotError)?.reason }
        return nil
    }

    func testAnAutomaticUpdateDownloadsAndIsToldOnceItCanInstall() async throws {
        let update = update()

        XCTAssertTrue(update.downloads(next))
        XCTAssertEqual(told, [])
        update.downloaded(next) { self.installs += 1 }

        XCTAssertEqual(told, ["0.2.0"])
        XCTAssertEqual(installs, 0)
        try await update.install()
        XCTAssertEqual(installs, 1)
        XCTAssertEqual(feed.downloads, 0)
    }

    func testWithAutomaticOffAFoundUpdateIsKeptAndToldOnceAndNotDownloaded() {
        feed.isAutomatic = false
        let update = update()

        XCTAssertFalse(update.downloads(next))
        update.checkEnded(isUpToDate: false)
        XCTAssertFalse(update.downloads(next))

        XCTAssertEqual(update.version, "0.2.0")
        XCTAssertEqual(told, ["0.2.0"])
        XCTAssertEqual(feed.kept, [next, next])
        XCTAssertEqual(feed.downloads, 0)
    }

    func testInstallOfAFoundUpdateDownloadsItAndInstallsAtOnce() async throws {
        feed.isAutomatic = false
        let update = update(kept: next)
        feed.onDownload = {
            XCTAssertTrue(update.downloads(self.next))
            update.downloaded(self.next) { self.installs += 1 }
        }

        try await update.install()

        XCTAssertEqual(installs, 1)
        XCTAssertEqual(feed.downloads, 1)
        XCTAssertFalse(update.isAutomatic)
    }

    func testAFailedDownloadSaysWhyAndCanRunAgain() async {
        let update = update(kept: next)
        feed.onDownload = { update.checkEnded(isUpToDate: false) }

        let first = await reason { try await update.install() }
        _ = await reason { try await update.install() }

        XCTAssertEqual(first, "Openspot couldn't download the update. Check your internet connection, then try again.")
        XCTAssertEqual(update.version, "0.2.0")
        XCTAssertEqual(feed.downloads, 2)
    }

    func testAWithdrawnUpdateIsForgotten() async {
        let update = update(kept: next)
        feed.onDownload = { update.checkEnded(isUpToDate: true) }

        let reason = await reason { try await update.install() }

        XCTAssertEqual(reason, "Openspot 0.2.0 isn't available anymore.")
        XCTAssertNil(update.version)
        XCTAssertEqual(feed.kept, [nil])
    }

    func testInstallWaitsForNoOtherCheckAndNeedsAnUpdate() async {
        feed.isBusy = true
        let busy = update(kept: next)

        let whileBusy = await reason { try await busy.install() }
        let withNone = await reason { try await self.update().install() }

        XCTAssertEqual(whileBusy, "Openspot is already checking for an update. Try again in a minute.")
        XCTAssertEqual(withNone, "No update is ready. Run `openspot update check` first.")
        XCTAssertEqual(feed.downloads, 0)
    }

    func testTurningAutomaticOnDownloadsTheFoundUpdate() {
        feed.isAutomatic = false
        let update = update(kept: next)

        update.setAutomatic(false)
        XCTAssertEqual(feed.downloads, 0)
        update.setAutomatic(true)

        XCTAssertEqual(feed.downloads, 1)
        XCTAssertTrue(update.isAutomatic)
    }
}
