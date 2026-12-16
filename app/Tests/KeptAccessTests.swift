import XCTest
@testable import OpenspotCore

final class KeptAccessTests: XCTestCase {
    private final class Macs: @unchecked Sendable {
        private let lock = NSLock()
        private var kept: AccessStatus
        private var real: AccessStatus
        private let choice: AccessStatus?
        private var steps: [String] = []

        init(kept: AccessStatus, real: AccessStatus, choice: AccessStatus? = nil) {
            self.kept = kept
            self.real = real
            self.choice = choice
        }

        var log: [String] { lock.withLock { steps } }

        var access: KeptAccess {
            KeptAccess(
                kept: { self.lock.withLock { self.kept } },
                fresh: { self.lock.withLock { self.steps.append("fresh"); return self.real } },
                renew: { self.lock.withLock { self.steps.append("renew"); self.kept = self.real } },
                request: { self.lock.withLock { self.steps.append("request"); self.real = self.choice ?? self.real } },
                openSettings: { self.lock.withLock { self.steps.append("settings") } }
            )
        }
    }

    func testAnAccessAllowedWhileTheAppRunsReadsAllowedThoughTheAppKeptUnasked() async {
        let macs = Macs(kept: .unasked, real: .allowed)

        let status = await macs.access.status()

        XCTAssertEqual(status, .allowed)
    }

    func testAnAnswerSeenOnceIsRenewedSoTheNextReadNeedsNoProcess() async {
        let macs = Macs(kept: .unasked, real: .denied)

        _ = await macs.access.status()
        let status = await macs.access.status()

        XCTAssertEqual(status, .denied)
        XCTAssertEqual(macs.log, ["fresh", "renew"])
    }

    func testAnAccessThatPeopleNeverAnsweredIsNotRenewedSinceThatWouldAskThem() async {
        let macs = Macs(kept: .unasked, real: .unasked)

        let status = await macs.access.status()

        XCTAssertEqual(status, .unasked)
        XCTAssertEqual(macs.log, ["fresh"])
    }

    func testAFreshReadThatFailsKeepsUnaskedAndAsksNobody() async {
        let macs = Macs(kept: .unasked, real: .unknown)

        let status = await macs.access.status()

        XCTAssertEqual(status, .unasked)
        XCTAssertEqual(macs.log, ["fresh"])
    }

    func testAskingForAnAccessAlreadyAllowedAnswersAllowedAndOpensNothing() async {
        let macs = Macs(kept: .unasked, real: .allowed)

        let answer = await macs.access.ask()

        XCTAssertEqual(answer, .allowed)
        XCTAssertFalse(macs.log.contains("request"))
        XCTAssertFalse(macs.log.contains("settings"))
    }

    func testAskingAnswersWithWhatPeopleChose() async {
        let macs = Macs(kept: .unasked, real: .unasked, choice: .allowed)

        let answer = await macs.access.ask()

        XCTAssertEqual(answer, .allowed)
        XCTAssertFalse(macs.log.contains("settings"))
    }

    func testAskingOpensSystemSettingsWhenMacOSAsksNothing() async {
        let macs = Macs(kept: .unasked, real: .unasked)

        let answer = await macs.access.ask()

        XCTAssertNil(answer)
        XCTAssertEqual(macs.log.last, "settings")
    }

    func testAskingForADeniedAccessOpensSystemSettings() async {
        let macs = Macs(kept: .denied, real: .denied)

        let answer = await macs.access.ask()

        XCTAssertNil(answer)
        XCTAssertEqual(macs.log, ["settings"])
    }
}
