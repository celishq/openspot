import XCTest
@testable import OpenspotCore

@MainActor
final class WireTests: SpotRunsCase {
    private static let view = "frame=\\nclass=gap-inner\\n\\nfield=search\\nvalue=\\n\\nfield=title\\nvalue=Groceries\\n\\nbutton=go\\ntitle=Go\\n\\nbox=list\\nrole=list\\n\\nitem=a\\nparent=list\\ntitle=A\\nurl=https://example.com\\ndata.meeting=42\\n"

    private func spot(_ on: String, toml: String = "") throws -> SpotRun {
        try script(toml: "[settings]\ncity = 'text'\n\(toml)\n[on]\n\(on)", """
        in=$(cat)
        printf 'args=%s\\n%s\\n--\\n' "$*" "$in" >> '\(path("calls"))'
        case "$1" in show|every|openspot.sheet.text) printf '\(Self.view)' ;; esac
        """)
        runs.take(settings: [KeptSetting(spot: "script", key: "city", value: "Paris")])
        return try sheet()
    }

    private var calls: [String] {
        let text = (try? String(contentsOfFile: path("calls"), encoding: .utf8)) ?? ""
        return text.components(separatedBy: "\n--\n").dropLast()
    }

    private func sent(_ handler: String, by run: SpotRun, _ act: () async throws -> Void) async throws -> String {
        let count = calls.count
        try await act()
        let found = { self.calls.dropFirst(count).first { $0.hasPrefix("args=\(handler)\n") || $0 == "args=\(handler)" } }
        try await wait("the call of \(handler)") { found() != nil && run.calls.isEmpty }
        return try XCTUnwrap(found())
    }

    private func opened(_ run: SpotRun) async throws {
        run.open {}
        try await wait("the sheet") { run.panel != nil && run.list.all.count == 1 && run.calls.isEmpty }
    }

    func testTheShowsOfASheetAndItsPartsSendTheirHandlerAndInputs() async throws {
        let sheet = try spot("\"openspot.sheet.open\" = true")
        try await opened(sheet)
        XCTAssertEqual(calls, ["args=show\ninput.openspot.event=openspot.sheet.open\nsetting.city=Paris"])

        let field = try await sent("search", by: sheet) { sheet.set(try XCTUnwrap(sheet.panel?.parts.first { $0.id == "search" }), to: "milk") }
        let button = try await sent("go", by: sheet) { sheet.press(try XCTUnwrap(sheet.panel?.parts.first { $0.id == "go" })) }
        let pick = try await sent("press", by: sheet) { sheet.pick(try XCTUnwrap(sheet.list.all.first)) }
        let change = try await sent("show", by: sheet) { sheet.show(need: .change) }
        let page = try await sent("show", by: sheet) { sheet.show(FlowSheet(spot: "script", route: "photo")) }
        try await wait("the list") { sheet.list.all.count == 1 }
        let routed = try await sent("press", by: sheet) { sheet.pick(try XCTUnwrap(sheet.list.all.first)) }

        XCTAssertEqual(field, "args=search\ninput.search=milk\ninput.title=Groceries\ninput.openspot.value=milk\nsetting.city=Paris")
        XCTAssertEqual(button, "args=go\ninput.search=\ninput.title=Groceries\nsetting.city=Paris")
        XCTAssertEqual(pick, "args=press\ninput.openspot.item=a\ninput.openspot.item.data.meeting=42\nsetting.city=Paris")
        XCTAssertEqual(change, "args=show\ninput.search=\ninput.title=Groceries\ninput.openspot.event=openspot.spot.change\nsetting.city=Paris")
        XCTAssertEqual(page, "args=show\ninput.openspot.event=openspot.sheet.open\ninput.openspot.route=photo\nsetting.city=Paris")
        XCTAssertEqual(routed, "args=press\ninput.openspot.item=a\ninput.openspot.item.data.meeting=42\ninput.openspot.route=photo\nsetting.city=Paris")
    }

    func testAnActionLineOfOneWordRunsThatActionOfTheSpotWithTheInputsOfThePress() async throws {
        try script(toml: "[on]\nevery = 600", """
        in=$(cat)
        printf 'args=%s\\n%s\\n--\\n' "$*" "$in" >> '\(path("calls"))'
        case "$1" in show) printf 'frame=\\n\\nfield=find\\naction=look\\nvalue=\\n\\nbutton=go\\naction=save\\ntitle=Go\\n\\nbox=list\\nrole=list\\n\\nitem=a\\nparent=list\\naction=open\\ntitle=A\\ndata.n=1\\n' ;; esac
        """)
        let sheet = try sheet()
        try await opened(sheet)

        let field = try await sent("look", by: sheet) { sheet.set(try XCTUnwrap(sheet.panel?.parts.first { $0.id == "find" }), to: "milk") }
        let button = try await sent("save", by: sheet) { sheet.press(try XCTUnwrap(sheet.panel?.parts.first { $0.id == "go" })) }
        let pick = try await sent("open", by: sheet) { sheet.pick(try XCTUnwrap(sheet.list.all.first)) }

        XCTAssertEqual(field, "args=look\ninput.find=milk\ninput.openspot.value=milk")
        XCTAssertEqual(button, "args=save\ninput.find=")
        XCTAssertEqual(pick, "args=open\ninput.openspot.item=a\ninput.openspot.item.data.n=1")
    }

    func testTheItemsAndTheCardSendTheirHandlerAndInputs() async throws {
        let sheet = try spot("every = 600")
        let item = SpotItem(title: "A", run: "a", fields: [.init(key: "data.url", value: "x")])
        let action = try XCTUnwrap(CommandAction(id: "remove", block: TextBlock(fields: [.init(key: "button", value: "remove"), .init(key: "title", value: "Remove")])))

        let key = try await sent("panel-key", by: sheet) { sheet.set(SpotItem(title: "Key", run: "panel-key"), to: "cmd+k") }
        let toggle = try await sent("lid", by: sheet) { sheet.pick(SpotItem(title: "Lid", run: "lid", isOn: false, isToggle: true, fields: [.init(key: "data.kind", value: "lid")])) }
        let run = try await sent("remove", by: sheet) { sheet.run(action, item: item) }
        let answer = try await sent("remove", by: sheet) { _ = await sheet.answer(to: action, item: item) }
        let send = try await sent("note", by: sheet) { sheet.setCardPart("note", to: "hi") }
        let ping = try await sent("ping", by: sheet) { sheet.setCardPart("ping", to: nil) }
        let global = try await sent("go", by: sheet) { sheet.pressKey("go") }
        let call = try await sent("go", by: sheet) { _ = try await sheet.call("go", inputs: [.init(key: "x", value: "1")]) }
        let drag = try await sent("drag", by: sheet) { sheet.dragged([SpotItem(title: "A", run: "a"), SpotItem(title: "B", run: "b")]) }
        let card = try await sent("press", by: sheet) { sheet.pressCard() }

        XCTAssertEqual(key, "args=panel-key\ninput.openspot.value=cmd+k\nsetting.city=Paris")
        XCTAssertEqual(toggle, "args=lid\ninput.openspot.value=true\ninput.openspot.item.data.kind=lid\nsetting.city=Paris")
        XCTAssertEqual(run, "args=remove\ninput.openspot.item=a\ninput.openspot.item.data.url=x\nsetting.city=Paris")
        XCTAssertEqual(answer, "args=remove\ninput.openspot.item=a\ninput.openspot.item.data.url=x\nsetting.city=Paris")
        XCTAssertEqual(send, "args=note\ninput.openspot.value=hi\nsetting.city=Paris")
        XCTAssertEqual(ping, "args=ping\nsetting.city=Paris")
        XCTAssertEqual(global, "args=go\nsetting.city=Paris")
        XCTAssertEqual(call, "args=go\ninput.x=1\nsetting.city=Paris")
        XCTAssertEqual(drag, "args=drag\ninput.openspot.item=a\ninput.openspot.item=b\nsetting.city=Paris")
        XCTAssertEqual(card, "args=press\nsetting.city=Paris")
    }

    func testADropSendsDropWithEachFile() async throws {
        let sheet = try spot("every = 600", toml: "[actions.drop]\ntakes = ['txt']\ninputs.file = { type = '[file]', required = true }")
        let file = folder.appendingPathComponent("a.txt")
        try "a".write(to: file, atomically: true, encoding: .utf8)

        let drop = try await sent("drop", by: sheet) { XCTAssertTrue(sheet.drop(paths: [file.path, file.path])) }

        XCTAssertEqual(drop, "args=drop\ninput.file=\(file.path)\ninput.file=\(file.path)\nsetting.city=Paris")
    }

    func testACommandAndItsFormSendCommandWithTheWord() async throws {
        let sheet = try spot("command = [\"snooze\"]", toml: "[actions.start]\ntitle = 'Start'\ninputs.minutes = { type = 'text', required = true }")
        let word = CommandAction.word("snooze")
        let start = CommandAction(id: "start", title: "Start", scope: .spot)
        var draft = FormDraft(form: try XCTUnwrap(ItemForm(output: Frame(text: "form=\ntitle=Snooze\n\nfield=until\ntitle=Until\n"))))
        draft.set("noon", for: "until")

        let command = try await sent("command", by: sheet) { _ = try await sheet.launch(word, search: SearchQuery(text: "tomorrow")) }
        let submit = try await sent("command", by: sheet) { _ = try await sheet.submit(word, item: nil, draft: draft) }
        let launch = try await sent("start", by: sheet) { _ = try await sheet.launch(start, search: SearchQuery(text: "45", layouts: [])) }

        XCTAssertEqual(command, "args=command\ninput.openspot.name=snooze\ninput.openspot.text=tomorrow\nsetting.city=Paris")
        XCTAssertEqual(submit, "args=command\ninput.openspot.name=snooze\ninput.until=noon\nsetting.city=Paris")
        XCTAssertEqual(launch, "args=start\ninput.minutes=45\nsetting.city=Paris")
    }

    func testADeclaredInputNamedItemStaysApartFromTheItemThatOpenspotAdds() async throws {
        let sheet = try spot("\"openspot.sheet.open\" = true", toml: "[actions.keep]\ntitle = 'Keep'\ninputs.item = { type = 'text', required = true }")
        try await opened(sheet)
        let keep = CommandAction(id: "keep", title: "Keep", scope: .item)
        var draft = FormDraft(form: try XCTUnwrap(ItemForm(output: Frame(text: "form=\ntitle=Keep\n\nfield=item\ntitle=Item\n"))))
        draft.set("mine", for: "item")

        let kept = try await sent("keep", by: sheet) { _ = try await sheet.submit(keep, item: try XCTUnwrap(sheet.list.all.first), draft: draft) }

        XCTAssertEqual(kept, "args=keep\ninput.item=mine\ninput.openspot.item=a\nsetting.city=Paris")
    }

    func testTheSearchesSendTheirTextAndEachFormOfIt() async throws {
        let sheet = try spot("search = true\n\"openspot.sheet.text\" = true")

        let main = try await sent("search", by: sheet) { runs.raise(.query("ыфа")) }
        try await opened(sheet)
        let typed = try await sent("openspot.sheet.text", by: sheet) { sheet.search("ыфа") }

        XCTAssertEqual(main, "args=search\ninput.openspot.query=ыфа\ninput.openspot.alt=yfa\nsetting.city=Paris")
        XCTAssertEqual(typed, "args=openspot.sheet.text\ninput.search=\ninput.title=Groceries\ninput.openspot.value=ыфа\ninput.openspot.alt=yfa\nsetting.city=Paris")
    }

    func testTheClockSendsEveryAndTheTextOfASearchedSheet() async throws {
        menuBar.insert("script")
        let sheet = try spot("every = 1\n\"openspot.sheet.text\" = true")
        try await wait("the first tick") { self.calls.count == 1 && sheet.calls.isEmpty }
        let tick = calls[0]
        try await opened(sheet)
        _ = try await sent("openspot.sheet.text", by: sheet) { sheet.search("ab") }

        let searched = try await sent("openspot.sheet.text", by: sheet) { time += 1 }

        XCTAssertEqual(tick, "args=every\nsetting.city=Paris")
        XCTAssertEqual(searched, "args=openspot.sheet.text\ninput.search=\ninput.title=Groceries\ninput.openspot.value=ab\nsetting.city=Paris")
    }

    func testTheEventsOfTheMacSendTheirHandlerAndValue() async throws {
        menuBar.insert("script")
        let sheet = try spot("\"openspot.panel.open\" = true\n\"openspot.power.change\" = true\n\"openspot.clipboard.change\" = true\n\"openspot.app.launch\" = true\n\"openspot.spot.want\" = true")

        let panel = try await sent("show", by: sheet) { runs.panelOpened() }
        let power = try await sent("openspot.power.change", by: sheet) { runs.raise(.named(EventName.powerChange, value: "ac")) }
        let clipboard = try await sent("openspot.clipboard.change", by: sheet) { runs.raise(.named(EventName.clipboard, value: nil)) }
        let launch = try await sent("openspot.app.launch", by: sheet) { runs.launched() }
        let want = try await sent("show", by: sheet) { runs.want("script") }

        XCTAssertEqual(panel, "args=show\ninput.openspot.event=openspot.panel.open\nsetting.city=Paris")
        XCTAssertEqual(power, "args=openspot.power.change\ninput.openspot.value=ac\nsetting.city=Paris")
        XCTAssertEqual(clipboard, "args=openspot.clipboard.change\nsetting.city=Paris")
        XCTAssertEqual(launch, "args=openspot.app.launch\nsetting.city=Paris")
        XCTAssertEqual(want, "args=show\ninput.openspot.event=openspot.spot.want\nsetting.city=Paris")
    }

    func testARunFromTerminalAndACheckSendTheirHandler() async throws {
        let sheet = try spot("\"openspot.sheet.open\" = true")
        let settings = [TextBlock.Field(key: "city", value: "Paris")]

        _ = await TerminalRun(spot: sheet.spot, handler: nil, input: nil, inputs: [], settings: settings, chosen: [:], callers: nil, environment: nil, folder: nil).start { _ in }
        _ = await TerminalRun(spot: sheet.spot, handler: "go", input: "x=2\n", inputs: [.init(key: "x", value: "1")], settings: settings, chosen: [:], callers: nil, environment: nil, folder: nil).start { _ in }
        _ = try await runs.answer(of: sheet.spot, ScriptEntry.show.name)

        XCTAssertEqual(calls, ["args=show\ninput.openspot.event=openspot.sheet.open\nsetting.city=Paris", "args=go\ninput.x=1\nx=2\nsetting.city=Paris", "args=show\n"])
    }

    func testAStayingSpotGetsEachCallAsABlock() async throws {
        try script(toml: "stay = true\n[settings]\ncity = 'text'\n\(TestSpot.sheet)", """
        while IFS= read -r line; do
          printf '%s\\n' "$line" >> '\(path("stdin"))'
          case $line in
            call=*) n=${line#call=} ;;
            '') printf 'call=%s\\n---\\ntitle=Hi\\n---\\nend=%s\\n---\\n' "$n" "$n" ;;
          esac
        done
        """)
        let sheet = try sheet()
        runs.take(settings: [KeptSetting(spot: "script", key: "city", value: "Paris")])
        runs.panelOpened()
        sheet.open {}
        try await wait("the show") { ((try? String(contentsOfFile: self.path("stdin"), encoding: .utf8)) ?? "").hasSuffix("\n\n") }

        sheet.pick(SpotItem(title: "A", run: "a", fields: [.init(key: "data.url", value: "x")]))

        try await wait("the press") { ((try? String(contentsOfFile: self.path("stdin"), encoding: .utf8)) ?? "").components(separatedBy: "\n\n").count == 3 }
        let tokens = try String(contentsOfFile: path("stdin"), encoding: .utf8).split(separator: "\n").filter { $0.hasPrefix("token=") }
        XCTAssertEqual(Set(tokens).count, 2)
        XCTAssertEqual(stdin(), """
        call=1
        arg=show
        input.openspot.event=openspot.sheet.open
        setting.city=Paris

        call=2
        arg=press
        input.openspot.item=a
        input.openspot.item.data.url=x
        setting.city=Paris


        """)
        let before = stdin()
        _ = try await runs.answer(of: sheet.spot, ScriptEntry.show.name, input: "x=2\n", limit: 10)
        XCTAssertEqual(stdin().dropFirst(before.count), "call=3\narg=show\ninput.openspot.event=openspot.panel.open\nx=2\n\n")
    }

    private func stdin() -> String {
        let text = (try? String(contentsOfFile: path("stdin"), encoding: .utf8)) ?? ""
        return text.split(separator: "\n", omittingEmptySubsequences: false).filter { !$0.hasPrefix("token=") }.joined(separator: "\n")
    }
}
