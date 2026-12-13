import XCTest
@testable import OpenspotCore

final class PanelAskTests: PanelCase {
    private var called: URL {
        folder.appendingPathComponent("called")
    }

    private var go: URL {
        folder.appendingPathComponent("go")
    }

    func testASettingFormDoesNotOpenInAHiddenPanel() async throws {
        try script("editor", toml: "title = 'Editor'\n[settings]\neditor = { type = 'text' }", """
        touch '\(called.path)'
        [ "$1" = openspot.setting.change ] && printf 'frame=\\ntitle=Editor\\n\\nfield=editor\\ntitle=Editor\\n'
        """)
        await model.reload()

        XCTAssertTrue(model.changeSetting("editor", of: "editor"))

        try await wait("the call") { FileManager.default.fileExists(atPath: self.called.path) }
        try await wait("the answer") { self.model.pendingAsk == nil }
        XCTAssertNil(model.form)
    }

    func testAChangedSettingRunsTheSettingChangeWordWithItsName() async throws {
        try script("editor", toml: "title = 'Editor'\n[settings]\neditor = { type = 'text' }", "[ \"$1\" = show ] || { echo \"$1\"; cat; } > '\(called.path)'")
        await model.reload()

        XCTAssertTrue(model.changeSetting("editor", of: "editor"))

        try await wait("the call") { (try? String(contentsOf: self.called, encoding: .utf8))?.contains("input.openspot.name=editor") == true }
        XCTAssertEqual(try String(contentsOf: called, encoding: .utf8).split(separator: "\n").first, "openspot.setting.change")
    }

    func testThePanelHoldsItsFocusWhileAPickerAsksAndTakesItBackAfter() async throws {
        await model.reload()
        model.isShown = true
        model.panelWillShow()
        let takes = host.focusTakes

        let held = await model.holdingFocus { self.model.holdsFocus }

        XCTAssertTrue(held)
        XCTAssertFalse(model.holdsFocus)
        XCTAssertEqual(host.focusTakes, takes + 1)
    }

    func testChooseOnASettingOpensItsSpotsFormInSettingsAndSendsItThereWithThePanelClosed() async throws {
        try script("editor", toml: "title = 'Editor'\n[settings]\neditor = { type = 'text' }", """
        if [ "$1" = openspot.setting.change ]; then printf 'form=editor\\ntitle=Editor\\n\\nfield=editor\\ntitle=Editor\\n'
        elif [ "$1" != show ]; then { echo "$1"; cat; } > '\(called.path)'; fi
        """)
        await model.reload()

        model.chooseSetting("editor", of: "editor")

        try await wait("the form in Settings") { self.model.settingsForm != nil }
        XCTAssertNil(model.form)
        XCTAssertEqual(host.shows, 0)
        model.setSettingsFormValue("vim", for: "editor")
        model.submitSettingsForm()
        try await wait("the sent form") { (try? String(contentsOf: self.called, encoding: .utf8))?.contains("input.editor=vim") == true }
        try await wait("the closed form") { self.model.settingsForm == nil }
        XCTAssertEqual(host.shows, 0)
    }

    func testATickInAPickerFormInSettingsSendsTheTickedOptionAloneAndKeepsTheNextForm() async throws {
        try script("agenda", toml: "title = 'Agenda'\n[settings]\ncalendars = { type = 'text' }", """
        if [ "$1" = show ]; then exit 0; fi
        [ "$1" = openspot.setting.change ] || { echo "$1"; cat; } >> '\(called.path)'
        printf 'form=calendars\\ntitle=Calendars\\n\\nfield=calendars\\ntype=[choice]\\ntitle=Calendars\\nvalue=work\\n\\noption=work\\nparent=calendars\\ntitle=Work\\n\\noption=home\\nparent=calendars\\ntitle=Home\\n'
        """)
        await model.reload()
        model.chooseSetting("calendars", of: "agenda")
        try await wait("the form in Settings") { self.model.settingsForm != nil }
        let first = try XCTUnwrap(model.settingsForm?.id)

        model.tapSettingsForm("home")

        try await wait("the sent tick") { (try? String(contentsOf: self.called, encoding: .utf8))?.contains("input.calendars=home") == true }
        XCTAssertFalse(try String(contentsOf: called, encoding: .utf8).contains("input.calendars=work"))
        XCTAssertEqual(model.settingsForm?.id, first)
        XCTAssertEqual(host.shows, 0)
    }

    func testASettingThatItsSpotChangesLeavesThePanelOpen() async throws {
        try script("editor", toml: "title = 'Editor'\n[settings]\neditor = { type = 'text' }", "touch '\(called.path)'")
        await model.reload()
        model.isShown = true
        model.panelWillShow()

        XCTAssertTrue(model.changeSetting("editor", of: "editor"))

        try await wait("the call") { FileManager.default.fileExists(atPath: self.called.path) }
        try await wait("the answer") { self.model.pendingAsk == nil }
        XCTAssertEqual(host.dismissals, 0)
    }

    func testASettingWithOptionsIsAChoiceThatOpenspotKeepsWithNoCall() async throws {
        try script("snooze", toml: "title = 'Snooze'\n[settings]\nmorning = { type = 'choice', options = ['7:00', '8:00', '9:00'] }", "[ \"$1\" = show ] || touch '\(called.path)'")
        await model.reload()
        model.isShown = true
        model.panelWillShow()
        try? FileManager.default.removeItem(at: called)

        XCTAssertTrue(model.changeSetting("morning", of: "snooze"))

        let field = try XCTUnwrap(model.form?.draft.form.fields.first)
        XCTAssertEqual(field.type, .choice)
        XCTAssertEqual(field.options.map(\.id), ["7:00", "8:00", "9:00"])
        model.chooseFormOption(SpotItem(title: "9:00", run: "9:00"))
        try await wait("the kept value") { self.model.files.config.read().setting("morning", of: "snooze") == "9:00" }
        XCTAssertFalse(FileManager.default.fileExists(atPath: called.path))
    }

    func testAFailureShowsAfterItsAskWasLeft() async throws {
        try script("notes", toml: "title = 'Notes'", """
        [ "$1" = openspot.setting.change ] || { \(TestSpot.frame); exit 0; }
        touch '\(called.path)'
        while [ ! -f '\(go.path)' ]; do sleep 0.02; done
        echo 'No notes folder' >&2
        exit 3
        """)
        await model.reload()
        model.isShown = true
        model.panelWillShow()
        let entry = try XCTUnwrap(model.entry("notes"))

        model.ask(CommandAction(id: "add", title: "Add", scope: .spot), on: SpotsModel.Target(entry: entry, item: nil)) { [runsByID = model.runsByID] in
            try await runsByID["notes"]?.change(setting: "folder")
        }
        try await wait("the call") { FileManager.default.fileExists(atPath: self.called.path) }
        model.closeSheet(moving: false)
        FileManager.default.createFile(atPath: go.path, contents: nil)

        try await wait("the failure") { self.host.notes.contains { $0.hasPrefix("Add failed.") } }
    }
}
