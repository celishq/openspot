import XCTest
@testable import OpenspotCore

@MainActor
final class SpotTablesTests: XCTestCase {
    private var folder: URL!

    override func setUp() async throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("openspot-tables-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: folder)
    }

    private func fault(of toml: String) -> String? {
        do {
            _ = try SpotFile(script: URL(fileURLWithPath: "/none/probe.sh"), manifest: Manifest(text: toml.naming(main: "probe.sh"), folder: "/none").script("probe.sh"), id: "probe")
            return nil
        } catch {
            return (error as? SpotError)?.reason
        }
    }

    private func findings(_ script: String, toml: String = "") async throws -> [String] {
        try script.writeScript(to: folder.spotFile("probe"), toml: toml)
        return await SpotCheck(folder: SpotsFolder(url: folder)).findings().map(\.fault)
    }

    private func unknownKeys(of toml: String) throws -> [String] {
        try SpotFile(script: URL(fileURLWithPath: "/none/probe.sh"), manifest: Manifest(text: toml.naming(main: "probe.sh"), folder: "/none").script("probe.sh"), id: "probe").spots.first?.unknownKeys ?? []
    }

    func testAKeyThatOpenspotDoesNotKnowLoadsWithoutIt() throws {
        XCTAssertEqual(try unknownKeys(of: "titel = 'Coffee'"), ["titel"])
        XCTAssertEqual(try unknownKeys(of: "title = 'T'\nTitle = 'U'"), ["Title"])
        XCTAssertEqual(try unknownKeys(of: "title = 'T'\n[look]\ncolour = 'red'"), ["look"])
        XCTAssertEqual(try unknownKeys(of: "title = 'T'\n[actions.go]\ntitle = 'Go'\ncolour = 'red'"), ["[actions.go] colour"])
        XCTAssertEqual(try unknownKeys(of: "title = 'T'\n[settings]\nlook = { type = 'text', titel = 'Look' }"), ["[settings] look titel"])
        XCTAssertEqual(try unknownKeys(of: "title = 'T'\n[on]\nsunrise = true"), ["[on] sunrise"])
        XCTAssertEqual(try unknownKeys(of: "title = 'Coffee'\n# Set CITY=Paris to change it"), [])
    }

    func testANameThatOpenspotKeepsRefusesTheSpot() {
        XCTAssertEqual(fault(of: "title = 'T'\n[actions.openspot]"), "T has [actions.openspot], and Openspot keeps the word openspot. Give the action another name.")
        XCTAssertEqual(fault(of: "title = 'T'\n[actions.data]"), "T has [actions.data], and Openspot keeps the word data. Give the action another name.")
        XCTAssertEqual(fault(of: "title = 'T'\n[events.openspot]"), "T has [events.openspot], and Openspot keeps the word openspot. Give the event another name.")
        XCTAssertEqual(fault(of: "title = 'T'\n[bindings]\nopenspot = { spot = 'x' }"), "T has [bindings] openspot, and Openspot keeps the word openspot. Give the binding another name.")
        XCTAssertEqual(fault(of: "title = 'T'\n[settings]\npress = 'text'"), "T has [settings] press, a key that Openspot keeps for the person. Give the setting another name.")
        XCTAssertEqual(fault(of: "title = 'T'\n[settings]\nopen = 'text'"), "T has [settings] open, a key that Openspot keeps for the person. Give the setting another name.")
        XCTAssertEqual(fault(of: "title = 'T'\n[settings]\nfiles = 'text'"), "T has [settings] files, a key that Openspot keeps for the person. Give the setting another name.")
        XCTAssertNil(fault(of: "title = 'T'\n[actions.open]\n[settings]\nopener = 'text'"))
    }

    func testASpotOfANewerMajorProtocolIsRefusedWithUpdateOpenspot() throws {
        XCTAssertEqual(try unknownKeys(of: "protocol = 1"), [])
        XCTAssertEqual(try unknownKeys(of: "protocol = 1.4"), [])
        XCTAssertEqual(fault(of: "title = 'T'\nprotocol = 2"), "T is written for protocol 2, and this Openspot runs protocol 1. Update Openspot.")
        XCTAssertEqual(fault(of: "title = 'T'\nprotocol = 'one'"), "T has protocol = one. Write the number of the protocol, such as protocol = 1.")
    }

    func testAnUnknownKeyIsLoggedOnceAndCheckFailsOnIt() async throws {
        let id = "probe-\(UUID().uuidString.prefix(8).lowercased())"
        try "#!/bin/sh\necho\n".writeScript(to: folder.appendingPathComponent("\(id).spot/\(id).sh"), toml: "title = 'Probe'\ncolour = 'red'\n[actions.go]\nlater = 1")

        let scans = try (0..<2).map { _ in try SpotsFolder(url: folder).scan() }
        let faults = await SpotCheck(folder: SpotsFolder(url: folder)).findings().map(\.fault)

        XCTAssertEqual(scans.map { $0.spots.map(\.id) }, [[id], [id]])
        XCTAssertEqual(UnknownKeyLog.shared.told(of: id), ["colour", "[actions.go] later"])
        XCTAssertEqual(faults, ["Probe has an unknown key in its spot.toml: colour", "Probe has an unknown key in its spot.toml: [actions.go] later"])
    }

    private func appFault(of toml: String) -> String? {
        do {
            _ = try SpotFile(script: URL(fileURLWithPath: "/none/probe.sh"), manifest: Manifest(text: toml.naming(main: "probe.sh"), folder: "/none").script("probe.sh"), id: "probe", isApp: true)
            return nil
        } catch {
            return (error as? SpotError)?.reason
        }
    }

    func testAnActionOfTheAppCannotTakeAKeyThatOpenspotKeepsForAnotherAct() {
        XCTAssertEqual(appFault(of: "title = 'T'\n[actions.go]\ntitle = 'Go'\nshortcut = 'cmd+k'"), "T gives ⌘K to [actions.go], and Openspot keeps ⌘K for Actions. Pick another key.")
        XCTAssertEqual(appFault(of: "title = 'T'\n[actions.go]\ntitle = 'Go'\nshortcut = 'cmd+return'"), "T gives ⌘⏎ to [actions.go], and Openspot keeps ⌘⏎ for Paste. Pick another key.")
        XCTAssertNil(appFault(of: "title = 'T'\n[actions.paste]\ntitle = 'Paste'\nshortcut = 'cmd+return'"))
        XCTAssertNil(appFault(of: "title = 'T'\n[actions.go]\ntitle = 'Go'\nshortcut = 'cmd+g'"))
    }

    func testASpotThatGivesAnActionAShortcutLoadsWithoutIt() throws {
        let spot = try SpotFile(script: URL(fileURLWithPath: "/none/probe.sh"), manifest: Manifest(text: "title = 'T'\n[actions.go]\ntitle = 'Go'\nshortcut = 'cmd+return'".naming(main: "probe.sh"), folder: "/none").script("probe.sh"), id: "probe").spots.first

        XCTAssertEqual(spot?.unknownKeys, ["[actions.go] shortcut"])
        XCTAssertNil(spot?.actions.first?.shortcut)
    }

    func testAKeyThatAnActionOrASettingDoesNotTakeIsAFault() {
        XCTAssertEqual(fault(of: "title = 'T'\n[actions.go]\ntitle = 'Go'\ntakes = ['.png']"), "Probe cannot load: spot.toml: [actions.go] has a type in takes that Openspot doesn't know. Use image, video, audio, text, link, color, file, folder, spot, a file ending such as png, or *.")
    }

    func testASpotTomlThatCannotBeReadIsAFaultThatNamesItsLine() {
        XCTAssertEqual(fault(of: "title = 'T'\non openspot.sheet.open"), "Probe cannot load: spot.toml, line 3: expected a key and a value")
    }

    func testASettingThatAsksForAHotkeyIsAFault() {
        XCTAssertEqual(
            fault(of: "title = 'T'\n[settings]\nkey = { type = 'hotkey', title = 'Shortcut' }"),
            "Probe cannot load: spot.toml: [settings] key has an unknown type: hotkey. Use text, number, bool, date, duration, url, file, secret, choice, or a list such as [text]."
        )
        XCTAssertNil(fault(of: "title = 'T'\n[settings]\ntoken = { type = 'secret' }"))
    }

    func testFilesNamesTheFoldersASpotWritesToAsARowOfItsSettings() throws {
        let manifest = try Manifest(text: "title = 'T'\nfiles = ['/a', '/b']", folder: "/none")
        let row = try XCTUnwrap(manifest.settings.first)

        XCTAssertEqual(row.id, "files")
        XCTAssertEqual(row.title, "Folders it writes to")
        XCTAssertEqual(row.parameter.type, ValueType(.file, isList: true))
        XCTAssertEqual(row.defaultValue, "/a\n/b")
        XCTAssertTrue(row.writes)
    }

    func testFilesTakesFullPathsTheHomeFolderForATildeAndTheTildeAloneForAnywhere() throws {
        let manifest = try Manifest(text: "title = 'T'\nfiles = ['~/b', '~']", folder: "/none")

        XCTAssertEqual(manifest.settings.first?.defaultValue, NSString(string: "~/b").expandingTildeInPath + "\n~")
        XCTAssertEqual(
            fault(of: "title = 'T'\nfiles = ['b']"),
            "Probe cannot load: spot.toml: files takes folders that start with / or ~, such as files = [\"~/Library/Caches\"], and got b."
        )
    }

    func testFilesTakesNeitherASettingOfTheSameNameNorStay() {
        XCTAssertEqual(
            fault(of: "title = 'T'\nfiles = ['/a']\n[settings]\nfiles = 'text'"),
            "T has files = [...] and [settings] files. Give the setting another name."
        )
        XCTAssertEqual(
            fault(of: "title = 'T'\nstay = true\nfiles = ['/a']"),
            "T has files = [...] and stay = true, so a folder that people remove would stay open to it. Remove one."
        )
    }

    func testFilesIsNoUse() {
        XCTAssertEqual(fault(of: "title = 'T'\nuses = { files = '' }"), "T has an unknown use in its uses: files. Use app, spots, screen, windows, color, clipboard, paste, calendar, reminders, power, network, timer, attachment, context, browser or timeline")
    }

    func testARowHoldsKeysOfItsOwnWhichACheckDoesNotReport() async throws {
        let faults = try await findings("#!/bin/sh\nprintf 'item=a\\ntitle=A\\nruns=38\\n\\nitem=b\\ntitle=B\\npush.replace=true\\n'\n", toml: "")

        XCTAssertEqual(faults, [])
    }

    func testARootKeyThatOpenspotDoesNotKnowIsReportedByACheck() async throws {
        let faults = try await findings("#!/bin/sh\nprintf 'frame=\\ntitle=T\\ntoost=Saved\\n\\nitem=a\\ntitle=A\\n'\n", toml: "")

        XCTAssertEqual(faults, ["the root has an unknown key: toost"])
    }

    func testShownIsAnUnknownRootKeyOutsideTheSpotsOfTheApp() async throws {
        let faults = try await findings("#!/bin/sh\nprintf 'frame=\\ntitle=T\\nshown=false\\n'\n", toml: "[on]\nevery = 600")

        XCTAssertEqual(faults, ["the root has an unknown key: shown"])
        XCTAssertEqual(FrameCheck(text: "frame=\ntitle=T\nshown=false\n", isApp: true).partFaults, [])
    }

    func testOnlyShownInTheHeadOfASpotOfTheAppMovesItsCardOnOrOffThePanel() throws {
        let spot = Spot(id: "u", name: "U", url: URL(fileURLWithPath: "/none/u.sh"), triggers: .panel)

        XCTAssertFalse(try spot.builtIn().state(of: Frame(text: "frame=\ntitle=U\nshown=false\n")).isOnPanel)
        XCTAssertTrue(try spot.builtIn().state(of: Frame(text: "frame=\ntitle=U\nshown=true\n")).isOnPanel)
        XCTAssertTrue(try spot.builtIn().state(of: Frame(text: "frame=\ntitle=U\ngrid=false\n")).isOnPanel)
        XCTAssertTrue(try spot.state(of: Frame(text: "frame=\ntitle=U\nshown=false\n")).isOnPanel)
    }

    func testANewKindOfBlockIsOneValueOfTheTable() {
        let meter = BlockKind(
            name: "meter",
            keys: ["steps"],
            holdsValue: true,
            isReading: true,
            control: { .number(NumberReading(block: $0)) },
            faults: { $0.value("steps") == "0" ? ["the part \($0.fields.first?.value ?? "") needs a step"] : [] },
            field: { block, name, label in ItemForm.Field(name: name, label: label, value: block.value("value")) }
        )
        let frame = "form=\ntitle=T\nclass=gap-inner\n\nmeter=m\ntitle=M\nvalue=3\nsteps=0\ncolour=red\n"

        let check = FrameCheck(text: frame, kinds: BlockKind.all + [meter])

        XCTAssertEqual(check.output.parts.map(\.kind), ["meter"])
        XCTAssertEqual(check.output.parts.first?.number?.text, "3")
        XCTAssertEqual(check.partFaults, ["the part m has an unknown key: colour", "the part m needs a step"])
        XCTAssertEqual(check.output.metric?.value("value"), "3")
        XCTAssertEqual(ItemForm(output: check.output)?.fields.map(\.name), ["m"])
        XCTAssertTrue(check.output.isPicture)
        XCTAssertEqual(Frame(text: frame).errors, ["meter=m"])
    }

    func testABlockIsReadByTheKindThatItsWordAndItsTypeName() {
        let output = Frame(text: "frame=\nclass=gap-inner\n\nnumber=one\nvalue=0.5\nmax=1\n\nnumber=bars\nvariant=series\nvalue=1\nvalue=2\n\nfield=level\ntype=number\nvariant=slider\n\nfield=key\ntype=shortcut\n\nfield=name\n\nfield=done\ntype=bool\nvariant=tick\n")

        XCTAssertEqual(output.parts.map(\.kind), ["number", "series", "slider", "hotkey", "field", "switch"])
        XCTAssertEqual(output.parts.last?.isTick, true)
        XCTAssertEqual(output.fields.map(\.kind.name), ["slider", "field", "switch"])
        XCTAssertEqual(BlockKind.words, ["text", "item", "number", "series", "picture", "icon", "switch", "field", "choice", "option", "part", "button", "items", "box", "peek"])
    }

    private func unknownKeys(in frame: String) -> [String] {
        let check = FrameCheck(text: frame)
        return check.output.isPicture ? check.partFaults.filter { $0.contains("has an unknown key") } : []
    }

    func testEachShippedExampleAndEachFrameOfTheDocsHoldsOnlyKeysOfTheTables() throws {
        let tiles = """
        frame=
        class=gap-inner

        field=tone
        type=choice
        title=Skin tone
        value=none

        option=none
        parent=tone
        title=Yellow

        option=light
        parent=tone
        title=Light

        box=a
        role=list
        class=grid grid-cols-7

        button=open
        parent=a
        title=Copy

        item=grin
        parent=a
        title=Grinning face
        icon=😀

        item=joy
        parent=a
        title=Tears of joy
        icon=😂

        item=love
        parent=a
        title=Heart eyes
        icon=😍

        item=think
        parent=a
        title=Thinking face
        icon=🤔

        item=party
        parent=a
        title=Party face
        icon=🥳

        item=cool
        parent=a
        title=Sunglasses
        icon=😎

        item=wave
        parent=a
        title=Waving hand
        icon=👋

        item=dog
        parent=a
        title=Dog face
        icon=🐶

        item=fox
        parent=a
        title=Fox
        icon=🦊

        item=flower
        parent=a
        title=Cherry blossom
        icon=🌸

        item=fire
        parent=a
        title=Fire
        icon=🔥

        item=pizza
        parent=a
        title=Pizza
        icon=🍕

        item=rocket
        parent=a
        title=Rocket
        icon=🚀

        item=heart
        parent=a
        title=Red heart
        icon=❤️
        """
        XCTAssertEqual(FrameCheck(text: tiles).partFaults, [])
        for example in PlaygroundFrames(folder: Repo.root.appendingPathComponent("app/Frames")).read(as: .example) {
            XCTAssertEqual(FrameCheck(text: example.text).partFaults, [], example.title)
        }
        for doc in try [RepoDoc("SPOTS.md")] + RepoDoc.all().filter({ $0.path.hasPrefix("app/Help/") || $0.path.hasPrefix("docs/") }) {
            for fence in doc.fences where fence.language == "ini" {
                for frame in fence.text.components(separatedBy: "\n\(SheetFrames.mark)") {
                    XCTAssertEqual(unknownKeys(in: frame), [], "\(doc.path): \(frame.prefix(60))")
                }
            }
        }
    }

    func testEachSampleOfASpotAndOfAnExampleHoldsOnlyKeysOfTheTables() throws {
        var count = 0
        for name in Repo.spotFolders {
            for folder in Set(try SpotsFolder(url: Repo.root.appendingPathComponent(name)).scan().scripts.map(\.folder)) {
                for file in SpotSample.files(in: folder) {
                    count += 1
                    XCTAssertEqual(unknownKeys(in: try String(contentsOf: file, encoding: .utf8)), [], file.path)
                }
            }
        }
        XCTAssertGreaterThan(count, 20)
    }

    func testASampleThatDrawsNothingOrHoldsAnUnknownKeyIsReportedByACheckAndAGoodOneIsNot() async throws {
        let samples = folder.appendingPathComponent("probe.spot/samples")
        try FileManager.default.createDirectory(at: samples, withIntermediateDirectories: true)
        try "item=a\ntitle=Fine\n".write(to: samples.appendingPathComponent("1-fine.frame"), atomically: true, encoding: .utf8)
        try "frame=\n".write(to: samples.appendingPathComponent("2-empty.frame"), atomically: true, encoding: .utf8)
        try "frame=\nclass=gap-inner\n\ntext=a\ntitle=Odd\ncolour=red\n".write(to: samples.appendingPathComponent("3-odd.frame"), atomically: true, encoding: .utf8)

        let faults = try await findings("#!/bin/sh\nprintf 'item=a\\ntitle=Real\\n'\n", toml: "title = 'Probe'")

        XCTAssertEqual(faults.filter { $0.contains("1-fine.frame") }, [])
        XCTAssertEqual(faults.filter { $0.contains("2-empty.frame") }, ["the sample 2-empty.frame draws no card and no sheet. Give it the blocks that the spot prints"])
        XCTAssertEqual(faults.filter { $0.contains("3-odd.frame") }.count, 1)
        XCTAssertTrue(faults.contains { $0.hasPrefix("the sample 3-odd.frame: ") && $0.contains("has an unknown key") }, "\(faults)")
    }

    func testASampleLeftBesideTheScriptIsReportedByACheck() async throws {
        let spot = folder.appendingPathComponent("probe.spot")
        try FileManager.default.createDirectory(at: spot, withIntermediateDirectories: true)
        try "item=a\ntitle=Kept\n".write(to: spot.appendingPathComponent("sample.frame"), atomically: true, encoding: .utf8)
        try "#!/bin/sh\n".writeScript(to: spot.appendingPathComponent("sample.sh"))

        let faults = try await findings("#!/bin/sh\nprintf 'item=a\\ntitle=Real\\n'\n", toml: "title = 'Probe'")

        XCTAssertEqual(faults.filter { $0.contains("sample.") }, [
            "the Store shows no sample.frame. Move it into samples/ as a .frame named by its order and what it shows, such as samples/1-full.frame",
            "the Store shows no sample.sh. Move it into samples/ as a .frame named by its order and what it shows, such as samples/1-full.frame"
        ])
    }

    func testTheAccountUseOnASpotThatDoesNotShipInOpenspotIsReportedByACheck() async throws {
        let faults = try await findings("#!/bin/sh\n", toml: "title = 'Mine'\nuses = { account = '', network = '' }")

        XCTAssertEqual(faults, ["Mine has account in its uses, which only a spot of Openspot takes. Remove it"])
    }

    func testTheAgentUseOnASpotThatDoesNotShipInOpenspotIsReportedByACheck() async throws {
        let faults = try await findings("#!/bin/sh\n", toml: "title = 'Mine'\nuses = { agent = '' }")

        XCTAssertEqual(faults, ["Mine has agent in its uses, which only a spot of Openspot takes. Remove it"])
    }
}
