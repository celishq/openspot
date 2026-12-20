import XCTest
@testable import OpenspotCore

@MainActor
final class AccessGrantTests: PanelCase {
    private var clock = FakeClock()
    private var accesses: FakeAccesses!

    override var runClock: RunClock {
        clock.value
    }

    override func setUp() async throws {
        try await super.setUp()
        try "#!/bin/sh\necho ran >> '\(folder.appendingPathComponent("runs").path)'\nopenspot calendar events\nopenspot screen shot\n".writeScript(to: spots.spotFile("standup"), toml: "title = 'Standup'\nuses = { calendar = 'Reads the meeting you are in.', screen = '' }")
        try "#!/bin/sh\nopenspot calendar events\n".writeScript(to: spots.spotFile("agenda"), toml: "title = 'Agenda'\nuses = { calendar = '' }")
        try "#!/bin/sh\necho hi\n".writeScript(to: spots.spotFile("plain"), toml: "title = 'Plain'")
        try "#!/bin/sh\nprintf 'text=t\\nvalue=Ask\\n'\n".writeScript(to: core.appendingPathComponent("openspot.spot/access.sh"), toml: "title = 'Ask'\nstarts = 'access'\nplaces = []\nuses = { spots = '' }\n\n\(TestSpot.sheet)")
        accesses = FakeAccesses([.calendars: .denied, .screen: .denied])
        try await start()
    }

    override func tearDown() async throws {
        model.endGrant()
        try await super.tearDown()
    }

    private func start() async throws {
        takeCalls(mac: Mac(accesses: accesses))
        await model.reload()
    }

    private var isAtStandup: Bool {
        model.settingsBook.page == .spotOf("standup")
    }

    private let ask = "openspot/access"

    private var waiting: Set<String> {
        Set(model.locks.filter(\.value.waits).keys)
    }

    private var ran: Bool {
        FileManager.default.fileExists(atPath: folder.appendingPathComponent("runs").path)
    }

    private func call(_ arguments: [String]) async throws -> CommandAnswer {
        let api = try XCTUnwrap(model.runs.api)
        let request = CommandRequest(arguments: arguments, folder: folder.path)
        let parsed = api.admit(try XCTUnwrap(api.call(of: request)), request: request)
        let work = try XCTUnwrap(api.work(for: parsed, request: request))
        return await work()
    }

    private func turn(_ access: MacAccess) async throws {
        model.frontAppChanged(to: SpotsModel.settingsApp)
        try await wait("the watch sleeps") { self.clock.sleepCount == 1 }
        accesses.set(access, to: .allowed)
        clock.advance(by: 1)
    }

    func testTheWalkAsksWhatMacOSAsksInPlaceThenWhatOpensSystemSettingsThenWhatNeedsARestart() {
        let grant = AccessGrant(spot: nil, steps: [.screen, .accessibility, .automation, .calendars])

        XCTAssertEqual(grant.steps, [.automation, .calendars, .accessibility, .screen])
    }

    func testAGrantOfASpotOpensTheAskInThePanelAndAsksMacOSNothingYet() async throws {
        let answer = try await call(["access", "grant", "standup"])

        XCTAssertEqual(answer.code, 0, answer.errors)
        XCTAssertEqual(answer.output, "Openspot asks you for Calendars and Screen Recording.\n")
        XCTAssertEqual(model.grant?.steps, [.calendars, .screen])
        XCTAssertEqual(model.grant?.step, .calendars)
        try await wait("the ask") { self.model.openSheetID == self.ask }
        XCTAssertNotEqual(model.arranging, .hub)
        XCTAssertEqual(accesses.asks, [])
    }

    func testAGrantAskedWhileThePanelIsOverTheHubWalksInTheHubAndKeepsItsStep() async throws {
        model.isShown = true
        model.arrange()
        model.raisePanel()

        let answer = try await call(["access", "grant", "standup"])

        XCTAssertEqual(answer.code, 0, answer.errors)
        XCTAssertEqual(model.grant?.inWindow, true)
        XCTAssertEqual(model.grant?.step, .calendars)
        XCTAssertTrue(model.isHubOpen)
        XCTAssertFalse(model.isPanelOverHub)
        XCTAssertNotEqual(model.openSheetID, ask)
    }

    func testTheButtonOfTheAskAsksMacOSForItsStep() async throws {
        _ = try await call(["access", "grant", "standup"])

        let answer = try await call(["access", "grant", "--next"])

        XCTAssertEqual(answer.code, 0, answer.errors)
        try await wait("the ask for calendars") { self.accesses.asks == [.calendars] }
    }

    func testAGrantSaysSoWhenTheSpotNeedsNoAccess() async throws {
        let answer = try await call(["access", "grant", "plain"])

        XCTAssertEqual(answer.output, "Plain has each macOS permission it needs.\n")
        XCTAssertNil(model.grant)
        XCTAssertNotEqual(model.arranging, .hub)
    }

    func testAStepMovesOnWhenItsAccessTurnsOnAndWaitsForThePressToTakeTheNext() async throws {
        _ = try await call(["access", "grant", "standup"])
        host.restarts = 0

        try await turn(.calendars)

        try await wait("the next step") { self.model.grant?.step == .screen }
        XCTAssertEqual(self.host.restarts, 0)
        _ = try await call(["access", "grant", "--next"])
        try await wait("System Settings at the screen's switch") { self.accesses.asks == [.screen] }
        XCTAssertEqual(self.host.restarts, 0)
        XCTAssertEqual(model.grant?.allow, "Quit & Reopen")
        _ = try await call(["access", "grant", "--next"])
        try await wait("the restart for the screen") { self.host.restarts == 1 }
        XCTAssertEqual(accesses.asks, [.screen])
        XCTAssertEqual(clock.tolerances.first ?? nil, .milliseconds(250))
    }

    func testTheScreenStepAsksMacOSAndOpensItsSwitchBeforeItOffersARestart() async throws {
        _ = try await call(["access", "grant", "standup"])
        try await turn(.calendars)
        try await wait("the screen step") { self.model.grant?.step == .screen }
        host.restarts = 0
        XCTAssertEqual(model.grant?.allow, "Open System Settings")

        _ = try await call(["access", "grant", "--next"])

        try await wait("the ask for the screen") { self.accesses.asks == [.screen] }
        try await wait("the restart offered") { self.model.grant?.allow == "Quit & Reopen" }
        XCTAssertEqual(self.host.restarts, 0)
        model.endGrant()
        _ = try await call(["access", "grant", "screen"])
        XCTAssertEqual(model.grant?.allow, "Quit & Reopen")
    }

    func testTheScreenStepStillOffAfterItsRestartSaysToAddOpenspotAgain() async throws {
        _ = try await call(["access", "grant", "standup"])
        try await turn(.calendars)
        try await wait("the screen step") { self.model.grant?.step == .screen }
        host.restarts = 0
        _ = try await call(["access", "grant", "--next"])
        try await wait("the restart offered") { self.model.grant?.allow == "Quit & Reopen" }
        _ = try await call(["access", "grant", "--next"])
        try await wait("the restart for the screen") { self.host.restarts == 1 }

        clock = FakeClock()
        host = FakeHost()
        relaunch()
        try await start()
        await model.resumeGrant()

        XCTAssertEqual(model.grant?.step, .screen)
        XCTAssertEqual(model.grant?.allow, "Open System Settings")
        XCTAssertEqual(model.grant?.message, "If Openspot is already on in System Settings › Privacy & Security › Screen & System Audio Recording, remove it with −, then turn it on again.")
    }

    func testAccessGrantPrintsTheStepItWaitsOnAndWhereItsSwitchIs() async throws {
        _ = try await call(["access", "grant", "standup"])
        try await turn(.calendars)
        try await wait("the next step") { self.model.grant?.step == .screen }

        let answer = try await call(["access", "grant"])

        XCTAssertEqual(answer.output, "item=grant\nspot=standup\ntitle=Standup\nask=Takes screenshots and screen recordings\nmessage=To do this, turn on Openspot in System Settings › Privacy & Security › Screen & System Audio Recording.\nstep=screen\nallow=Open System Settings\n")
    }

    func testTheButtonOfAStepWhoseSwitchIsInSystemSettingsOffersTheAppToDragIntoItsList() async throws {
        _ = try await call(["access", "grant", "standup"])
        try await turn(.calendars)
        try await wait("the screen step") { self.model.grant?.step == .screen }
        XCTAssertNil(host.accessDrag)

        model.nextGrantStep()
        model.frontAppChanged(to: SpotsModel.settingsApp)

        XCTAssertEqual(host.accessDrag, .screen)
        try await wait("System Settings at the screen's switch") { self.accesses.asks == [.screen] }
    }

    func testTheAppToDragLeavesWhenItsAccessTurnsOn() async throws {
        XCTAssertTrue(model.grant(nil, needs: [.screen]))
        model.nextGrantStep()
        model.frontAppChanged(to: SpotsModel.settingsApp)
        XCTAssertEqual(host.accessDrag, .screen)

        try await turn(.screen)
        try await wait("the end of the grant") { self.model.grant == nil }
        XCTAssertNil(host.accessDrag)
    }

    func testTheAppToDragLeavesWhenTheGrantEnds() async throws {
        XCTAssertTrue(model.grant(nil, needs: [.screen]))
        model.nextGrantStep()
        model.frontAppChanged(to: SpotsModel.settingsApp)
        XCTAssertEqual(host.accessDrag, .screen)

        model.endGrant()

        XCTAssertNil(host.accessDrag)
    }

    func testTheAppToDragShowsOnlyWhileSystemSettingsIsInFront() async throws {
        XCTAssertTrue(model.grant(nil, needs: [.screen]))
        model.nextGrantStep()
        XCTAssertNil(host.accessDrag)

        model.frontAppChanged(to: SpotsModel.settingsApp)
        XCTAssertEqual(host.accessDrag, .screen)

        model.frontAppChanged(to: "com.apple.finder")
        XCTAssertNil(host.accessDrag)

        model.frontAppChanged(to: SpotsModel.settingsApp)
        XCTAssertEqual(host.accessDrag, .screen)
    }

    func testAStepThatMacOSAsksInPlaceKeepsAllowAndOffersNoAppToDrag() async throws {
        _ = try await call(["access", "grant", "agenda"])
        XCTAssertEqual(model.grant?.allow, "Allow")

        model.nextGrantStep()

        try await wait("the ask for calendars") { self.accesses.asks == [.calendars] }
        XCTAssertNil(host.accessDrag)
    }

    func testAChangeOfAnAccessReachesAHiddenSpotUnlessItSkipsItWhileHidden() async throws {
        let heard = folder.appendingPathComponent("heard")
        try "#!/bin/sh\n\(TestSpot.event)\necho \"ear $ev $val\" >> '\(heard.path)'\n".writeScript(to: spots.spotFile("ear"), toml: "title = 'Ear'\n\n[on]\n\"openspot.access.change\" = true\nskip-while-hidden = [\"openspot.access.change\"]")
        try "#!/bin/sh\n\(TestSpot.event)\necho \"keeper $ev $val\" >> '\(heard.path)'\n".writeScript(to: spots.spotFile("keeper"), toml: "title = 'Keeper'\n\n[on]\n\"openspot.access.change\" = true")
        await model.reload()
        _ = try await call(["access", "grant", "standup"])

        try await turn(.calendars)

        try await wait("the event of the keeper") { (try? String(contentsOf: heard, encoding: .utf8))?.contains("keeper openspot.access.change calendars") == true }
        XCTAssertFalse(try String(contentsOf: heard, encoding: .utf8).contains("ear openspot.access.change"))
    }

    func testAChangeOfAnAccessSeenWithNoWalkTellsEachSpotThatListens() async throws {
        let heard = folder.appendingPathComponent("heard")
        try "#!/bin/sh\n\(TestSpot.event)\necho \"$ev $val\" >> '\(heard.path)'\n".writeScript(to: spots.spotFile("ear"), toml: "title = 'Ear'\n\n[on]\n\"openspot.access.change\" = true\n\"openspot.panel.open\" = true")
        await model.reload()
        model.runs.panelOpened()
        try await wait("the marks") { self.waiting == ["standup", "agenda"] }

        accesses.set(.screen, to: .allowed)
        model.readLocks()

        try await wait("the event") { (try? String(contentsOf: heard, encoding: .utf8))?.contains("openspot.access.change screen") == true }
    }

    func testBluetoothIsReadForTheLocksOnlyWhenASpotNeedsIt() async throws {
        model.runs.panelOpened()
        try await wait("the marks") { self.waiting == ["standup", "agenda"] }
        XCTAssertFalse(accesses.reads.contains(.bluetooth))

        accesses.set(.bluetooth, to: .unasked)
        try "#!/bin/sh\necho hi\n".writeScript(to: spots.spotFile("buds"), toml: "title = 'Buds'\nuses = { bluetooth = 'Connects your buds.' }")
        await model.reload()

        try await wait("the mark of the buds") { self.waiting.contains("buds") }
        XCTAssertTrue(accesses.reads.contains(.bluetooth))
    }

    func testTheLastAccessEndsTheGrantAndTheWatch() async throws {
        accesses.set(.screen, to: .allowed)
        _ = try await call(["access", "grant", "standup"])
        XCTAssertEqual(model.grant?.steps, [.calendars])

        try await turn(.calendars)

        try await wait("the end of the grant") { self.model.grant == nil }
        XCTAssertEqual(host.confirms, ["Standup is ready"])
        try await wait("the marks go") { self.waiting.isEmpty }
        let answer = try await call(["access", "grant"])
        XCTAssertEqual(answer.output, "")
        let reads = accesses.reads.count
        clock.advance(by: 10)
        XCTAssertEqual(clock.sleepCount, 0)
        XCTAssertEqual(accesses.reads.count, reads)
    }

    func testTheWatchRunsOnlyWhileSystemSettingsIsInFront() async throws {
        _ = try await call(["access", "grant", "standup"])
        XCTAssertNil(model.grantWatch)

        model.frontAppChanged(to: SpotsModel.settingsApp)
        XCTAssertNotNil(model.grantWatch)

        model.frontAppChanged(to: "com.apple.Safari")
        XCTAssertNil(model.grantWatch)
    }

    func testLeavingSystemSettingsReadsTheStepOnce() async throws {
        accesses.set(.screen, to: .allowed)
        _ = try await call(["access", "grant", "standup"])
        model.frontAppChanged(to: SpotsModel.settingsApp)
        accesses.set(.calendars, to: .allowed)

        model.frontAppChanged(to: "com.apple.Safari")

        try await wait("the end of the grant") { self.model.grant == nil }
    }

    func testEndStopsTheWatch() async throws {
        _ = try await call(["access", "grant", "standup"])
        model.frontAppChanged(to: SpotsModel.settingsApp)
        try await wait("the watch sleeps") { self.clock.sleepCount == 1 }

        let answer = try await call(["access", "grant", "--end"])

        XCTAssertEqual(answer.output, "")
        XCTAssertNil(model.grant)
        try await wait("the watch ends") { self.clock.sleepCount == 0 }
        XCTAssertNil(defaults.stringArray(forKey: SpotsModel.grantKey))
    }

    func testAStepThatNeedsARestartIsKeptAndTheAskOpensAgainAtItAfterTheStart() async throws {
        _ = try await call(["access", "grant", "standup"])
        XCTAssertNil(defaults.stringArray(forKey: SpotsModel.grantKey))
        try await turn(.calendars)
        try await wait("the screen step") { self.model.grant?.step == .screen }
        XCTAssertEqual(defaults.stringArray(forKey: SpotsModel.grantKey), ["standup", "calendars", "screen"])

        clock = FakeClock()
        host = FakeHost()
        relaunch()
        try await start()
        await model.resumeGrant()

        XCTAssertEqual(model.grant?.step, .screen)
        try await wait("the ask") { self.model.openSheetID == self.ask }
        model.frontAppChanged(to: SpotsModel.settingsApp)
        try await wait("the watch sleeps") { self.clock.sleepCount == 1 }
        accesses.set(.screen, to: .allowed)
        clock.advance(by: 1)
        try await wait("the end of the grant") { self.model.grant == nil }
        XCTAssertNil(defaults.stringArray(forKey: SpotsModel.grantKey))
    }

    func testACardWhoseSpotNeedsAccessIsMarkedAndItsPressOpensTheAskInsteadOfARun() async throws {
        try await wait("the marks") { self.waiting == ["standup", "agenda"] }
        let reads = accesses.reads.count

        model.press("standup")

        XCTAssertEqual(model.grant?.spot, "standup")
        XCTAssertEqual(accesses.reads.count, reads)
        try await wait("the ask") { self.model.openSheetID == self.ask && self.model.grant?.spot == "standup" }
        XCTAssertNotEqual(model.arranging, .hub)
        XCTAssertFalse(ran)
    }

    func testThePressOfAMarkedCardOpensTheAskAndItsSettingsActionOpensSettingsAtTheSpot() async throws {
        try await wait("the marks") { self.waiting == ["standup", "agenda"] }

        model.press("standup")
        try await wait("the ask") { self.model.openSheetID == self.ask }
        XCTAssertTrue(model.openSettings(at: .spotOf("standup")))

        XCTAssertTrue(isAtStandup)
        XCTAssertEqual(model.arranging, .hub)
    }

    func testWhenTheLastAccessOfAPressedCardWithNoViewTurnsOnOnlyAToastSaysSo() async throws {
        accesses.set(.screen, to: .allowed)
        try await wait("the marks") { self.waiting == ["standup", "agenda"] }
        model.press("standup")
        try await wait("the ask") { self.model.grant?.spot == "standup" }

        try await turn(.calendars)

        try await wait("the end of the grant") { self.model.grant == nil }
        XCTAssertEqual(host.confirms, ["Standup is ready"])
        XCTAssertNil(model.openSheetID)
        XCTAssertFalse(ran)
    }

    func testAPressOfAKeysOnlySpotFromAHiddenPanelOpensOnlySettings() async throws {
        try "#!/bin/sh\n".writeScript(to: spots.spotFile("shift"), toml: "title = 'Shift'\n\n[actions.left]\ntitle = 'Left'\n[actions.right]\ntitle = 'Right'")
        await model.reload()
        host.dismiss()

        model.press("shift")

        XCTAssertEqual(model.arranging, .hub)
        XCTAssertEqual(model.arranging, .hub)
        XCTAssertNil(model.openSheetID)
    }

    func testWhenTheLastAccessOfAPressedListTurnsOnItsSheetOpens() async throws {
        try "#!/bin/sh\nprintf 'item=a\\ntitle=A\\n'\n".writeScript(to: spots.spotFile("events"), toml: "title = 'Events'\nuses = { calendar = '' }")
        await model.reload()
        try await wait("a list") { self.model.entry("events")?.kind == .list && self.waiting.contains("events") }
        model.press("events")
        try await wait("the ask") { self.model.grant?.spot == "events" }

        try await turn(.calendars)

        try await wait("the sheet") { self.model.openSheetID == "events" }
    }

    func testTheSheetOpenedAfterAGrantShowsLoadingAndNotItsFrameFromBefore() async throws {
        let slow = folder.appendingPathComponent("slow").path
        try "#!/bin/sh\nif [ -f '\(slow)' ]; then sleep 30; printf 'item=new\\ntitle=New\\n'; else printf 'item=old\\ntitle=Old\\n'; fi\n".writeScript(to: spots.spotFile("events"), toml: "title = 'Events'\nuses = { calendar = '' }")
        accesses.set(.calendars, to: .allowed)
        await model.reload()
        model.press("events")
        try await wait("the old rows") { self.model.openItems?.shown.map(\.title) == ["Old"] }
        model.closeSheet(moving: false)
        accesses.set(.calendars, to: .unasked)
        await model.reload()
        try await wait("the lock") { self.waiting.contains("events") }
        model.press("events")
        try await wait("the ask") { self.model.grant?.spot == "events" }
        FileManager.default.createFile(atPath: slow, contents: nil)

        try await turn(.calendars)

        try await wait("the sheet") { self.model.openSheetID == "events" }
        XCTAssertEqual(model.openItems?.shown.map(\.title), [])
        XCTAssertEqual(model.openItems?.isLoading, true)
        model.closeSheet(moving: false)
    }

    func testTheAskOpensWithNoFrameKeptFromTheLastWalk() async throws {
        try await wait("the marks") { self.waiting == ["standup", "agenda"] }
        model.press("standup")
        try await wait("the first ask") { self.model.runsByID[self.ask]?.lastAnswer != nil }
        model.closeSheet(moving: false)
        try await wait("the walk ends") { self.model.grant == nil }
        try "#!/bin/sh\nsleep 30\n".writeScript(to: core.appendingPathComponent("openspot.spot/access.sh"), toml: "title = 'Ask'\nstarts = 'access'\nplaces = []\nuses = { spots = '' }\n\n\(TestSpot.sheet)")
        await model.reload()

        model.press("agenda")

        try await wait("the ask") { self.model.grant?.spot == "agenda" }
        XCTAssertNil(model.runsByID[ask]?.lastAnswer)
        XCTAssertNil(model.runsByID[ask]?.panel)
        model.closeSheet(moving: false)
    }

    func testAllowInSettingsAsksInAnAlertOverSettingsNotThePanel() async throws {
        model.openSettings()

        await model.settingsBook.allow("standup")

        XCTAssertEqual(model.grant?.spot, "standup")
        XCTAssertEqual(host.alerts.map(\.ask), ["Reads the meeting you are in"])
        XCTAssertNotEqual(model.openSheetID, ask)
    }

    func testTheAlertSaysWhyItsStepIsNeededAndWhereItsSwitchIs() async throws {
        model.openSettings()

        await model.settingsBook.allow("standup")

        let alert = try XCTUnwrap(host.alerts.last)
        XCTAssertEqual(alert.allow, "Allow")
        XCTAssertEqual(alert.message, "To do this, allow Calendars, then Screen Recording.")
    }

    func testTheAlertOfAStepInSettingsNamesItsSwitch() {
        let alert = AccessGrant(spot: "improve", steps: [.accessibility])

        XCTAssertEqual(alert.ask, "Reads selected text, types for you and moves windows")
        XCTAssertEqual(alert.message, "To do this, turn on Openspot in System Settings › \(MacAccess.accessibility.place).")
    }

    func testAllowOfTheAlertAsksMacOSForItsStep() async throws {
        model.openSettings()
        await model.settingsBook.allow("standup")

        model.nextGrantStep()

        try await wait("the ask for calendars") { self.accesses.asks == [.calendars] }
    }

    func testARefusedQuestionFromSettingsShowsTheAlertAgainAndNotThePanel() async throws {
        accesses.set(.calendars, to: .unasked)
        accesses.answer(.calendars, with: .denied)
        model.openSettings()
        await model.settingsBook.allow("agenda")
        let shows = host.shows

        model.nextGrantStep()

        try await wait("the alert again") { self.host.alerts.count == 2 }
        XCTAssertEqual(host.shows, shows)
        XCTAssertNotEqual(model.openSheetID, ask)
    }

    func testAnAskWithNoSpotIsTitledByItsAccess() async throws {
        _ = try await call(["access", "grant", "screen"])

        let answer = try await call(["access", "grant"])

        XCTAssertTrue(answer.output.hasPrefix("item=grant\ntitle=Screen Recording\n"), answer.output)
    }

    func testAnAnsweredQuestionBringsTheAskBackAtTheNextStepAndWaitsForThePress() async throws {
        try "#!/bin/sh\nopenspot calendar events\n".writeScript(to: spots.spotFile("plan"), toml: "title = 'Plan'\nuses = { calendar = '', reminders = '' }")
        accesses.set(.calendars, to: .unasked)
        accesses.set(.reminders, to: .unasked)
        accesses.answer(.calendars, with: .allowed)
        accesses.answer(.reminders, with: .allowed)
        await model.reload()
        try await wait("the marks") { self.waiting.contains("plan") }
        model.press("plan")
        try await wait("the ask") { self.model.openSheetID == self.ask }
        let dismissals = host.dismissals

        _ = try await call(["access", "grant", "--next"])

        try await wait("the next step") { self.model.grant?.step == .reminders && !self.model.isPanelHidden && self.model.openSheetID == self.ask }
        XCTAssertEqual(accesses.asks, [.calendars])
        XCTAssertEqual(host.dismissals, dismissals + 1)
        XCTAssertEqual(model.openSheetID, ask)

        _ = try await call(["access", "grant", "--next"])

        try await wait("the walk ends") { self.model.grant == nil }
        XCTAssertEqual(accesses.asks, [.calendars, .reminders])
    }

    func testAnAnswerOfMacOSsQuestionCountsWhileMacOSStillReadsTheAccessAsNeverAsked() async throws {
        try "#!/bin/sh\nopenspot calendar events\n".writeScript(to: spots.spotFile("plan"), toml: "title = 'Plan'\nuses = { calendar = '', reminders = '' }")
        accesses.set(.calendars, to: .unasked)
        accesses.set(.reminders, to: .unasked)
        accesses.answer(.calendars, with: .allowed, lags: true)
        accesses.answer(.reminders, with: .allowed, lags: true)
        await model.reload()
        try await wait("the marks") { self.waiting.contains("plan") }
        model.press("plan")
        try await wait("the ask") { self.model.openSheetID == self.ask }

        _ = try await call(["access", "grant", "--next"])
        try await wait("the next step") { self.model.grant?.step == .reminders }
        _ = try await call(["access", "grant", "--next"])

        try await wait("the walk ends") { self.model.grant == nil }
        XCTAssertEqual(accesses.asks, [.calendars, .reminders])
        try await wait("the lock goes") { !self.waiting.contains("plan") }
    }

    func testARefusedQuestionOfMacOSBringsTheAskBackAtItsStep() async throws {
        accesses.set(.calendars, to: .unasked)
        accesses.answer(.calendars, with: .denied)
        _ = try await call(["access", "grant", "agenda"])
        try await wait("the ask") { self.model.openSheetID == self.ask }
        let dismissals = host.dismissals

        _ = try await call(["access", "grant", "--next"])

        try await wait("the panel back with the ask") { self.host.dismissals == dismissals + 1 && !self.model.isPanelHidden && self.model.openSheetID == self.ask }
        XCTAssertEqual(model.grant?.step, .calendars)
        XCTAssertEqual(model.openSheetID, ask)
    }

    func testSystemSettingsInFrontDuringAWalkHidesThePanel() async throws {
        _ = try await call(["access", "grant", "standup"])
        let before = host.dismissals

        model.frontAppChanged(to: SpotsModel.settingsApp)

        XCTAssertEqual(host.dismissals, before + 1)
    }

    func testALockedRowOfTheMenuOpensTheAskForItsOwnAccessAndRunsNothing() async throws {
        let shot = folder.appendingPathComponent("shot")
        try "#!/bin/sh\n[ \"$1\" = shoot ] && echo shot > '\(shot.path)'\n\(TestSpot.frame)\n".writeScript(to: spots.spotFile("snap"), toml: "title = 'Snap'\n\n[actions.shoot]\ntitle = 'Shoot'\nuses = { screen = '' }")
        await model.reload()
        model.readLocks()
        try await wait("the lock") { self.model.isLocked("shoot", of: "snap") }
        model.openMenu(on: SpotsModel.Target(entry: try XCTUnwrap(model.entry("snap")), item: nil))

        let row = try XCTUnwrap(model.menu?.shown.firstIndex { $0.title == "Shoot" })
        XCTAssertEqual(model.menu?.shown[row].icon, .symbol("lock.fill"))

        model.pressMenu(row: row)

        try await wait("the ask") { self.model.openSheetID == self.ask && self.model.grant?.steps == [.screen] }
        XCTAssertFalse(FileManager.default.fileExists(atPath: shot.path))
    }

    func testThePressOfACardWhoseOneActionIsLockedOpensTheAskAndTheActionDoesNotRunAfterIt() async throws {
        let shot = folder.appendingPathComponent("shot")
        try "#!/bin/sh\n[ \"$1\" = shoot ] && echo shot > '\(shot.path)'\n\(TestSpot.frame)\n".writeScript(to: spots.spotFile("snap"), toml: "title = 'Snap'\n\n[actions.shoot]\ntitle = 'Shoot'\nuses = { screen = '' }")
        await model.reload()
        model.readLocks()
        try await wait("the lock") { self.model.isLocked("shoot", of: "snap") }

        model.press("snap")
        try await wait("the ask") { self.model.grant?.steps == [.screen] }
        try await turn(.screen)

        try await wait("the end") { self.model.grant == nil }
        XCTAssertEqual(host.confirms, ["Snap is ready"])
        XCTAssertFalse(FileManager.default.fileExists(atPath: shot.path))
    }

    func testAnAccessGivenToASpotWithNoSheetEndsWithNoSettingsAndRunsNoAction() async throws {
        let moved = folder.appendingPathComponent("moved")
        try "#!/bin/sh\necho moved > '\(moved.path)'\n".writeScript(to: spots.spotFile("move"), toml: "title = 'Move'\nuses = { screen = '' }\n\n[actions.place]\ntitle = 'Place'\n[actions.left]\ntitle = 'Left'")
        await model.reload()
        model.readLocks()
        try await wait("the lock") { self.model.waits("move") }

        model.press("move")
        try await wait("the ask") { self.model.grant?.steps == [.screen] }
        try await turn(.screen)

        try await wait("the end") { self.model.grant == nil }
        XCTAssertEqual(host.confirms, ["Move is ready"])
        XCTAssertNotEqual(model.arranging, .hub)
        XCTAssertFalse(FileManager.default.fileExists(atPath: moved.path))
    }

    func testAnInstallOfASpotThatLacksAnAccessAsksInAnAlertAndNotThePanel() async throws {
        model.showInstalled("agenda")

        try await wait("the ask") { self.model.grant?.spot == "agenda" && !self.host.alerts.isEmpty }
        XCTAssertEqual(host.shows, 0)
        XCTAssertNotEqual(model.openSheetID, ask)
    }

    func testAnInstallOfASpotThatLacksNothingAsksNothing() async throws {
        model.showInstalled("plain")
        model.showInstalled("standup")
        try await wait("the ask of the second") { self.model.grant?.spot == "standup" }

        XCTAssertNotEqual(model.arranging, .hub)
    }

    func testAWalkSurvivesThePanelStartingCleanAndTheAskShowsAgain() async throws {
        try await wait("the marks") { self.waiting == ["standup", "agenda"] }
        model.press("standup")
        try await wait("the ask") { self.model.openSheetID == self.ask }

        model.panelWillHide()
        clock.advance(by: Park.restoreTime + 1)
        model.panelWillShow()

        XCTAssertEqual(model.grant?.spot, "standup")
        try await wait("the ask again") { self.model.openSheetID == self.ask }
    }

    func testClosingTheAskEndsTheGrant() async throws {
        try await wait("the marks") { self.waiting == ["standup", "agenda"] }
        model.press("standup")
        try await wait("the ask") { self.model.openSheetID == self.ask }

        model.closeSheet(moving: false)

        XCTAssertNil(model.grant)
        try await wait("the watch ends") { self.clock.sleepCount == 0 }
    }

    func testALockThatChangesWhileThePanelShowsFades() async throws {
        try await wait("the marks") { self.waiting == ["standup", "agenda"] }
        model.isShown = true
        accesses.set(.calendars, to: .allowed)

        model.readLocks()

        try await wait("the mark leaves") { self.waiting == ["standup"] }
        XCTAssertEqual(host.motions.last, .fade)
    }

    func testTheLockOfAFinishedWalkFadesWhileThePanelShows() async throws {
        try await wait("the marks") { self.waiting == ["standup", "agenda"] }
        model.press("agenda")
        try await wait("the ask") { self.model.grant?.spot == "agenda" }
        model.frontAppChanged(to: SpotsModel.settingsApp)
        try await wait("the watch sleeps") { self.clock.sleepCount == 1 }
        model.isShown = true
        host.lockMotions = []
        accesses.set(.calendars, to: .allowed)

        clock.advance(by: 1)

        try await wait("the lock goes") { !self.waiting.contains("agenda") }
        XCTAssertEqual(host.lockMotions, [.fade])
    }

    func testTheCornerOfACardShowsItsLockBeforeNewAndNewOnceTheLockGoes() async throws {
        try await wait("the marks") { self.waiting == ["standup", "agenda"] }
        let agenda = try XCTUnwrap(model.entry("agenda"))
        XCTAssertEqual(model.cornerMark(of: agenda), .locked)
        XCTAssertTrue(model.isNew(agenda))

        accesses.set(.calendars, to: .allowed)
        model.readLocks()

        try await wait("the lock goes") { !self.waiting.contains("agenda") }
        XCTAssertEqual(model.cornerMark(of: agenda), .new)
        model.settleNewCards()
        XCTAssertNil(model.cornerMark(of: agenda))
    }

    func testALockThatChangesWhileThePanelIsHiddenCuts() async throws {
        try await wait("the marks") { self.waiting == ["standup", "agenda"] }
        model.isShown = false
        let motions = host.motions.count
        accesses.set(.calendars, to: .allowed)

        model.readLocks()

        try await wait("the mark leaves") { self.waiting == ["standup"] }
        XCTAssertFalse(host.motions.dropFirst(motions).contains(.fade))
    }

    func testAReadySpotIsNotMarkedAndItsPressRunsIt() async throws {
        accesses.set(.calendars, to: .allowed)
        accesses.set(.screen, to: .allowed)
        model.readLocks()
        try await wait("no marks") { self.waiting.isEmpty }

        model.press("standup")

        try await wait("the run") { FileManager.default.fileExists(atPath: self.folder.appendingPathComponent("runs").path) }
        XCTAssertNotEqual(model.arranging, .hub)
    }

    func testTheMarksOfThePanelAreTheSpotsThatSettingsSaysNeedYou() async throws {
        try await wait("the marks") { self.waiting == ["standup", "agenda"] }

        await model.settingsBook.read()

        XCTAssertEqual(Set(model.settingsBook.spots.waiting.map(\.id)), waiting)
    }

    func testANeedsYouRowCarriesTheFixOfItsPage() async throws {
        model.arrange()

        await model.settingsBook.read()

        try await wait("the fix") { self.model.hub.installed.first { $0.id == "standup" }?.fix == "Allow…" }
    }
}
