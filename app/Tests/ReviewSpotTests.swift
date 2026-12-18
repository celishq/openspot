import XCTest
@testable import OpenspotCore

final class ReviewSpotTests: XCTestCase {
    private var folder: URL!

    override func setUpWithError() throws {
        folder = try temporaryFolder()
    }

    private func spot(_ files: [(path: String, text: String, isExecutable: Bool)]) throws -> SpotPackage {
        try SpotPackage(naming: files.map { SpotPackage.File(path: $0.path, isExecutable: $0.isExecutable, contents: Data($0.text.utf8)) })
    }

    private func review(_ toml: String, path: String = "weather.spot/weather.sh", body: String = "") throws -> ReviewSpot {
        let manifest = ((path as NSString).deletingLastPathComponent as NSString).appendingPathComponent(Manifest.fileName)
        return try ReviewSpot(spot: spot([(path, "#!/bin/sh\n\(body)", true)] + (toml.isEmpty ? [] : [(manifest, toml, false)])), folder: folder)
    }

    private func sheet(_ review: ReviewSpot) throws -> Frame {
        Frame(text: try review.answer(["show"]))
    }

    private func shown(_ review: ReviewSpot) throws -> String {
        let part = try XCTUnwrap(sheet(review).parts.first { $0.id == "review" })
        guard case .text(let text, _, let isReadOnly) = part.control else { throw SpotError.badForm }
        XCTAssertTrue(isReadOnly)
        return text
    }

    func testItSaysEachHostTheSpotSignsInToAsYouWithItsReason() throws {
        let review = try review("[uses.network]\n\"openspot.sh\" = { why = \"Reads your team's usage.\", authorize = true }\n\"api.weather.test\" = \"Reads the weather.\"\n")

        XCTAssertTrue(review.sentences.contains(ReviewSentence(symbol: "person.badge.key", words: "Authorizes as you to openspot.sh", detail: "Reads your team's usage.")), "\(review.sentences)")
        XCTAssertTrue(review.canDo.contains("Authorizes as you to openspot.sh"), "\(review.canDo)")
        let text = try shown(review)
        XCTAssertTrue(text.contains("Authorizes as you to\nopenspot.sh\n"), text)
        XCTAssertTrue(review.sentences.contains(ReviewSentence(symbol: "network", words: "Sends to api.weather.test", detail: "Reads the weather.")), "\(review.sentences)")
        XCTAssertFalse(review.sentences.contains { $0.words == "Reaches the internet" }, "\(review.sentences)")
        XCTAssertTrue(review.lines.contains(ReviewLine(title: "Sends to", words: ["api.weather.test", "openspot.sh"])), "\(review.lines)")
    }

    func testItShowsAllOfTheTextOfEachFile() throws {
        let review = try ReviewSpot(
            spot: spot([("home.spot/home.sh", "#!/bin/sh\necho one\\two\n", true), ("home.spot/spot.toml", "title = 'Home'", false), ("home.spot/lib.sh", "lib code\n", false)]),
            folder: folder
        )

        let text = try shown(review)

        XCTAssertTrue(text.contains("home.spot/home.sh\n#!/bin/sh\necho one\\two\n"), text)
        XCTAssertTrue(text.contains("home.spot/lib.sh\nlib code\n"), text)
    }

    func testTheReviewOfASharedInlineCoreSpotShowsItsText() throws {
        let core = try temporaryFolder()
        let sums = core.appendingPathComponent("sums.spot")
        try "export default { async search() { return 'frame=\\nclass=gap-inner\\n\\nnumber=answer\\nvalue=3\\nclass=large:flex\\n' } }\n".writeInline(to: sums.appendingPathComponent("sums.js"), toml: "title = 'Sums'\nicon = 'equal.square'\ndetail = 'Sums'\nuses = { clipboard = '' }\n\n[on]\nsearch = true")
        try "# Sums\n\nAdds numbers.\n".write(to: sums.appendingPathComponent("readme.md"), atomically: true, encoding: .utf8)
        let scan = try SpotsFolder(url: folder, core: core).scan()
        let shared = try XCTUnwrap(scan.spots.first { SpotsFolder.coreID(of: $0) == "sums" })

        let text = try shown(ReviewSpot(spot: SpotPackage(sharing: shared, from: scan), folder: folder))

        XCTAssertTrue(text.contains("sums.js\n"), text)
        XCTAssertTrue(text.contains("export default {"), text)
    }

    func testAnInlineSpotShowsItsTextAndRunsOnlyWhenItIsUsed() throws {
        let review = try ReviewSpot(spot: spot([("sum.spot/sum.js", "export default { async show() { return '' } }\n", false), ("sum.spot/spot.toml", "title = 'Sum'\n\n[on]\n\"openspot.panel.open\" = true", false)]), folder: folder)

        let text = try shown(review)

        XCTAssertTrue(text.contains("sum.js\nexport default {"), text)
        XCTAssertEqual(review.name, "Sum")
    }

    func testAFileThatIsNotTextIsNamedWithItsSize() throws {
        let files = [
            SpotPackage.File(path: "home.spot/home.sh", isExecutable: true, contents: Data("#!/bin/sh\n".utf8)),
            SpotPackage.File(path: "home.spot/spot.toml", isExecutable: false, contents: Data("title = 'Home'\n".utf8)),
            SpotPackage.File(path: "home.spot/icon.png", isExecutable: false, contents: Data([0xFF, 0x00, 0xFE]))
        ]

        let text = try shown(ReviewSpot(spot: SpotPackage(naming: files), folder: folder))

        XCTAssertTrue(text.contains("home.spot/icon.png\nNot text, so Openspot cannot show it. 3 bytes."), text)
        XCTAssertFalse(text.contains("Program"), text)
    }

    func testAProgramSaysThatItCannotBeShown() throws {
        let files = [SpotPackage.File(path: "tool.spot/tool", isExecutable: true, contents: Data([0xCF, 0xFA, 0xED, 0xFE, 0x00]))]

        let review = try ReviewSpot(spot: SpotPackage(naming: files), folder: folder)

        XCTAssertEqual(review.subtitle, "Holds a program that you cannot read")
        let text = try shown(review)
        XCTAssertTrue(text.hasPrefix("\(review.name)\nKeeps to itself. It can't read your files or reach the internet, and gets only what you give it.\n\nProgram that Openspot cannot show\ntool.spot/tool\nIt can do all that you can. Add it only if you trust the sender.\n\n"), text)
    }

    func testVeryLongTextIsNamedAndNotDrawn() throws {
        let long = String(repeating: "x", count: ReviewSpot.textLimit + 1)
        let files = [
            SpotPackage.File(path: "a.spot/a.sh", isExecutable: true, contents: Data("#!/bin/sh\n".utf8)),
            SpotPackage.File(path: "a.spot/notes.txt", isExecutable: false, contents: Data(long.utf8))
        ]

        let text = try shown(ReviewSpot(spot: SpotPackage(naming: files), folder: folder))

        XCTAssertFalse(text.contains(long.prefix(100)))
        XCTAssertTrue(text.contains("notes.txt\nToo long to show. \(ReviewSpot.textLimit + 1) bytes."), text)
    }

    func testItTakesItsNameDescriptionAndSymbolFromTheHeader() throws {
        let review = try review("title = 'Weather now'\nicon = 'sun.max'\ndetail = 'Today and tomorrow'")

        XCTAssertEqual(review.name, "Weather now")
        XCTAssertEqual(review.symbol, "sun.max")
        XCTAssertEqual(review.subtitle, "Today and tomorrow")
        let command = review.spot
        XCTAssertEqual(command.name, "Weather now")
        XCTAssertEqual(command.symbol, "sun.max")
    }

    func testAProgramWarningComesBeforeTheDescription() throws {
        let long = "#!/bin/sh\necho nice\n" + String(repeating: "x", count: ReviewSpot.textLimit)
        let files = [SpotPackage.File(path: "tool.spot/tool", isExecutable: true, contents: Data(long.utf8))]

        XCTAssertEqual(try ReviewSpot(spot: SpotPackage(naming: files), folder: folder).subtitle, "Holds a program that you cannot read")
    }

    func testADragOfASpotSaysWhatADropOpens() throws {
        let file = folder.appendingPathComponent("any name.spot")
        try spot([("weather.spot/weather.sh", "#!/bin/sh\n", true), ("weather.spot/spot.toml", "main = 'weather.sh'\ntitle = 'Weather'\nicon = 'sun.max'\ndetail = 'Today'", false)]).proven().zip(to: file)
        let target = folder.appendingPathComponent("spots")

        let drop = SpotDrop(paths: [file.path], folder: target)

        XCTAssertEqual(drop.title, "Weather")
        XCTAssertEqual(drop.symbol, "sun.max")
        XCTAssertEqual(drop.detail, "Drop to open it in the Store")
        XCTAssertEqual(SpotDrop(paths: [file.path, file.path], folder: target).detail, "Openspot opens one spot at a time")
    }

    func testADragOfABadFileSaysWhyBeforeTheDrop() throws {
        let file = folder.appendingPathComponent("Broken.spot")
        try Data("nope".utf8).write(to: file)

        let drop = SpotDrop(paths: [file.path], folder: folder)

        XCTAssertEqual(drop.title, "Cannot open Broken")
        XCTAssertEqual(drop.detail, "This file is not a spot.")
    }

    func testItSaysWhenTheSpotRuns() throws {
        let cases: [(toml: String, subtitle: String, starts: String?, holds: String)] = [
            ("title = 'Weather'", "Runs only when you use it", "Weather\nKeeps to itself. It can't read your files or reach the internet, and gets only what you give it.\n\nUses nothing\n\nRuns only when you use it\n\n", "Runs only when you use it"),
            ("title = 'Weather'\n\n[on]\n\"openspot.panel.open\" = true\nevery = 30", "Runs by itself", "Weather\nKeeps to itself. It can't read your files or reach the internet, and gets only what you give it.\n\nUses nothing\n\nRuns by itself\nWhen the panel opens, every 30 seconds\n", "Runs by itself"),
            ("title = 'Weather'\nstay = true", "Runs by itself", nil, "Runs by itself\nKeeps running while it is in use\n"),
            ("title = 'Relay'\nstay = true\n\n[on]\n\"openspot.app.launch\" = true", "Runs by itself", nil, "Runs by itself\nKeeps running while Openspot runs\n")
        ]

        for test in cases {
            let review = try review(test.toml)
            let text = try shown(review)

            XCTAssertEqual(review.subtitle, test.subtitle, test.toml)
            if let starts = test.starts { XCTAssertTrue(text.hasPrefix(starts), text) }
            XCTAssertTrue(text.contains(test.holds), text)
        }
        XCTAssertEqual(try review("title = 'Weather'").lines.first?.words, ["No Mac features"])
        XCTAssertFalse(try shown(review("title = 'Weather'")).contains("Runs by itself"))
    }

    func testItNamesEachSwitchOfMacOSThatItsUsesNeed() throws {
        let review = try review("title = 'Standup'\nuses = { calendar = '', clipboard = '' }\n\n[actions.shot]\nuses = { screen = '' }")

        XCTAssertEqual(review.lines.first { $0.title == "Permissions" }?.words, ["Screen Recording and Calendars"])
        XCTAssertTrue(try shown(review).contains("Permissions\nScreen Recording and Calendars\n"))
    }

    func testASpotWhoseUsesNeedNoSwitchNamesNone() throws {
        let review = try review("title = 'Copy'\nuses = { clipboard = '' }")

        XCTAssertNil(review.lines.first { $0.title == "Permissions" })
    }

    func testItNamesEachEventInPlainWords() throws {
        let review = try review("title = 'Clock'\n\n[on]\n\"openspot.app.launch\" = true\n\"openspot.clipboard.change\" = true")

        XCTAssertEqual(review.lines.first { $0.title == "Runs by itself" }?.words, ["When Openspot starts, when you copy"])
    }

    func testItNamesTheMicrophoneOtherProgramsOtherAppsAndTheHomeFolderThatItsCodeReaches() throws {
        let review = try ReviewSpot(
            spot: spot([
                ("talk.spot/talk.sh", "#!/bin/sh\nosascript -e 'tell app \"Terminal\" to activate'\ncat \"$HOME/.claude/x\"\n", true),
                ("talk.spot/spot.toml", "title = 'Talk'", false),
                ("talk.spot/talk.swift", "let engine = AVAudioEngine()\nlet process = Process()\n", false)
            ]),
            folder: folder
        )

        XCTAssertEqual(review.lines.first { $0.title == "Uses" }?.words, ["None declared"])
        XCTAssertEqual(
            review.lines.first { $0.title == "Can also" }?.words,
            ["Record from the microphone or camera", "Start other programs", "Control other apps with `osascript`", "Read files in your home folder"]
        )
    }

    func testWhatItCanDoSaysEachFactAsAPlainSentence() throws {
        let quiet = try review("title = 'Copy'\nuses = { clipboard = '' }", body: "rm \"$OPENSPOT_DATA/old\"\n")
        XCTAssertEqual(quiet.sentences.map(\.words), ["Copies to your clipboard", "Runs only when you use it"])
        XCTAssertEqual(quiet.sentences.first?.symbol, SpotUse.clipboard.symbol)

        let busy = try review("title = 'Standup'\nuses = { screen = '' }\n\n[on]\n\"openspot.app.launch\" = true", body: "rm /tmp/x\n")
        XCTAssertEqual(busy.sentences.map(\.words), ["Takes pictures of your screen", "Runs by itself when Openspot starts", "Deletes files"])
        XCTAssertFalse(busy.sentences.contains { $0.words.contains("`") })

        XCTAssertEqual(try review("title = 'Weather'").sentences.map(\.words), ["Uses no Mac features", "Runs only when you use it"])
    }

    func testWhatItCanDoNamesFullAccessWithItsReasonAndFoldsWhatTheCodeDoesIntoIt() throws {
        let apps = try review("title = 'Apps'\nuses = { full-access = 'Quits your apps.' }", body: "rm -rf \"$HOME/x\"\nosascript -e 'quit app \"Mail\"'\n")

        XCTAssertEqual(apps.sentences.map(\.words), ["Full access", "Runs only when you use it"])
        XCTAssertEqual(apps.sentences.first?.detail, "Quits your apps.")
    }

    func testAViewThatOpenspotBuildsIsCheckedToOnlyDraw() throws {
        let cups = try review("title = 'Cups'\nviews = ['liquid.swift']")
        let apps = try review("title = 'Apps'\nviews = ['liquid.swift']\nuses = { full-access = '' }")

        XCTAssertEqual(cups.level, .keepsToItself)
        XCTAssertEqual(cups.sentences.map(\.words), ["Uses no Mac features", "Runs only when you use it"])
        XCTAssertEqual(cups.lines.first { $0.title == "Draws" }?.words, ["Its own view, checked to draw and do nothing else"])
        XCTAssertTrue(try shown(cups).contains("Draws\nIts own view, checked to draw and do nothing else\n\n"))
        XCTAssertEqual(cups.warnings, [])
        XCTAssertEqual(apps.sentences.map(\.words), ["Full access", "Runs only when you use it"])
    }

    func testWhatItCanDoGivesEachDeclaredUseItsReason() throws {
        let copy = try review("title = 'Copy'\nuses = { clipboard = 'Copies the result.', timer = '' }")

        XCTAssertEqual(copy.sentences.first { $0.words == "Copies to your clipboard" }?.detail, "Copies the result.")
        XCTAssertNil(copy.sentences.first { $0.words == "Keeps its own timers" }?.detail)
    }

    func testWhatItCanDoShowsAUseByTheAppItActsOn() throws {
        let links = try review("title = 'Links'\nuses = { reminders = '', browser = '', timeline = '', spots = '', clipboard = '' }")
        func owner(_ words: String) -> UseOwner? { links.sentences.first { $0.words == words }?.owner }

        XCTAssertEqual(owner("Reads and changes your reminders"), .app("com.apple.reminders"))
        XCTAssertEqual(owner("Opens and closes browser tabs"), .browser)
        XCTAssertEqual(owner("Keeps its own timeline"), .openspot)
        XCTAssertEqual(owner("Runs and changes your other spots"), .openspot)
        XCTAssertNil(owner("Copies to your clipboard"))
    }

    func testWhatItCanDoNamesNoPermissionApartFromTheUseThatNeedsIt() throws {
        let emoji = try review("title = 'Emoji'\nuses = { paste = 'Types the emoji into your app.' }")

        XCTAssertEqual(emoji.sentences.map(\.words), ["Types into the front app", "Runs only when you use it"])
        XCTAssertEqual(emoji.sentences.first?.access, .accessibility)
    }

    func testWhatItCanDoCountsNeitherItsTestsNorItsSamplesNorABuildThatClearsItsOwnFolder() throws {
        let shared = try spot([
            ("pen.spot/pen.sh", "#!/bin/sh\n", true),
            ("pen.spot/spot.toml", "title = 'Pen'\nbuild = 'swiftc main.swift -o .arm64; lipo .arm64 -output pen; rm -f .arm64 .x86_64'", false),
            ("pen.spot/tests/run.sh", "#!/bin/sh\ntrap 'rm -rf \"$out\"' EXIT\n", true),
            ("pen.spot/samples/1-ink.frame", "item=a\ntitle=Ink\ndetail=~/Desktop\n", false)
        ])

        let words = try ReviewSpot(spot: shared, folder: folder).sentences.map(\.words)

        XCTAssertFalse(words.contains("Deletes files"))
        XCTAssertFalse(words.contains("Works with files in your home folder"))
    }

    func testWhatItCanDoSaysItWorksWithYourHomeFolderOnlyForAPathInsideIt() throws {
        XCTAssertFalse(try review("title = 'Shelf'", body: "case \"$f\" in \"$HOME\"*) f=\"~${f#\"$HOME\"}\" ;; esac\n").sentences.contains { $0.symbol == "folder" })
        XCTAssertTrue(try review("title = 'Repos'", body: "ls \"$HOME/Developer\"\n").sentences.map(\.words).contains("Works with files in your home folder"))
    }

    func testWhatItCanDoSaysNoUseTwiceAndNamesNoEvent() throws {
        let copy = try review("title = 'Copy'\nuses = { clipboard = '' }\n\n[on]\n\"openspot.sheet.more\" = true", body: "printf x | pbcopy\n")

        XCTAssertEqual(copy.sentences.map(\.words), ["Copies to your clipboard", "Runs only when you use it"])
    }

    func testWhatItCanDoSaysWhatItDoesWithYourDataFirstWithTheMarkOfItsPermission() throws {
        let plan = try review("title = 'Plan'\nuses = { timer = '', calendar = '', network = '' }")

        XCTAssertEqual(Array(plan.sentences.map(\.words).prefix(3)), ["Reads and adds events in your calendars", "Reaches the internet", "Keeps its own timers"])
        XCTAssertEqual(plan.sentences.first?.access, .calendars)
        XCTAssertEqual(plan.sentences.first?.symbol, MacAccess.calendars.symbol)
        XCTAssertNil(plan.sentences.first { $0.words == "Keeps its own timers" }?.access)
    }

    func testAReadmeThatNamesCodeAddsNothingToCanAlso() throws {
        let review = try ReviewSpot(
            spot: spot([("talk.spot/talk.sh", "#!/bin/sh\n", true), ("talk.spot/spot.toml", "title = 'Talk'", false), ("talk.spot/readme.md", "It runs Process() and AVAudioEngine with $HOME and osascript.\n", false)]),
            folder: folder
        )

        XCTAssertNil(review.lines.first { $0.title == "Can also" })
        XCTAssertEqual(review.lines.first { $0.title == "Uses" }?.words, ["No Mac features"])
    }

    func testItShowsTheUsesThatTheHeaderNames() throws {
        let text = try shown(review("title = 'Coffee'\nuses = { network = '', app = '' }"))

        XCTAssertTrue(text.hasPrefix("Coffee\nCan do everything you can. Use it only if you trust its author.\n\nUses\napp, network\n\n"), text)
        XCTAssertFalse(text.contains("Can also"), text)
    }

    func testItListsEachBindingWithItsUsesAndShowsABoundSpotThatIsNotInstalledAsMissing() throws {
        try "#!/bin/sh\n".writeScript(to: folder.spotFile("time-picker"))
        let review = try review("title = 'Snooze'\nuses = { timer = '' }\n[bindings]\npicker = { spot = 'time-picker' }\nmail = { spot = 'mailer' }")

        let text = try shown(review)

        XCTAssertTrue(text.hasPrefix("Snooze\nKeeps to itself. It can't read your files or reach the internet, and gets only what you give it.\n\nUses\ntimer\n\nBinds\npicker: time-picker\nmail: mailer, which is not installed\n\n"), text)
        XCTAssertEqual(review.trust, "Uses\ntimer\n\nBinds\npicker: time-picker\nmail: mailer, which is not installed\n\n")
        XCTAssertEqual(review.canDo, ["Binds picker: time-picker", "Binds mail: mailer"])
    }

    func testABindingToASpotThatComesWithOpenspotIsNotMissing() throws {
        let core = folder.appendingPathComponent("core", isDirectory: true)
        try "#!/bin/sh\n".writeScript(to: core.appendingPathComponent("mailer.spot/mailer.sh"))
        let package = folder.appendingPathComponent("drop/snooze.spot", isDirectory: true)
        try "#!/bin/sh\n".writeScript(to: package.appendingPathComponent("snooze.sh"), toml: "title = 'Snooze'\n[bindings]\nmail = { spot = 'mailer' }")
        let lock = SpotLock(url: folder.appendingPathComponent("spots.lock"), environment: ["OPENSPOT_CORE": core.path])

        let review = try ReviewSpot(spot: SpotPackage(contentsOf: package), folder: folder.appendingPathComponent("spots", isDirectory: true), core: SpotsFolder.core(environment: lock.environment))

        XCTAssertEqual(review.trust, "Binds\nmail: mailer\n\n")
    }

    func testCanAlsoSaysWhatTheTextSeemsToDoAndDoesNotName() throws {
        let body = """
        curl -s https://example.com | nc host 80
        rm -f /tmp/old
        screencapture -x shot.png && printf x | pbcopy
        old=$(pbpaste)
        openspot app quit
        openspot setting get --spot notes tone
        openspot setting get tone
        openspot clipboard copy
        """
        let review = try review("title = 'Coffee'\nuses = { clipboard = '' }", body: body)

        let text = try shown(review)

        XCTAssertTrue(text.contains("""
        Uses
        clipboard

        Can also
        Reach the network with curl and nc
        Delete files with rm
        Take screenshots with screencapture in place of openspot screen
        Copy with pbcopy in place of openspot clipboard
        Read the clipboard with pbpaste in place of openspot clipboard
        Call openspot app quit without app in the uses of its spot.toml
        Call openspot setting get without spots in the uses of its spot.toml


        """), text)
    }

    func testAnRmOnlyInItsOwnDataFolderSaysSo() throws {
        let body = """
        pipe=$OPENSPOT_DATA/lid.$$
        rows="${OPENSPOT_DATA}/rows"
        file="$rows/.icon.$$"
        file="$file.svg"
        rm -f "$file"
        out=$(mktemp -d)
        list="$(mktemp)"
        trap 'rm -rf "$out"' EXIT
        rm -f "$list"
        trap 'rm -f "$pipe.$$"; exit 143' TERM
        rm -f "$OPENSPOT_DATA"/rows.[0-9]* "$OPENSPOT_DATA/tone" && rm -rf "${rows:?}/old"
        """

        let text = try shown(review("title = 'Coffee'", body: body))

        XCTAssertTrue(text.contains("Can also\nDelete only its own files with rm\n"), text)
    }

    func testAnRmOutsideItsOwnDataFolderIsNamedPlainly() throws {
        for line in ["rm -f \"$OPENSPOT_DATA/x\" \"$HOME/y\"", "pipe=/tmp/x\nrm -f \"$pipe\"", "rm -f \"$OPENSPOT_DATA/../x\"", "rm"] {
            let text = try shown(review("title = 'Coffee'", body: line))

            XCTAssertTrue(text.contains("Can also\nDelete files with rm\n"), line)
        }
    }

    func testASettingOfAnotherSpotWithAShellValueNeedsSpots() throws {
        let text = try shown(review("title = 'Coffee'", body: "openspot setting set --spot \"$id\" enabled \"$on\"\n"))

        XCTAssertTrue(text.contains("Call openspot setting set without spots in the uses of its spot.toml"), text)
    }

    func testANamedNetworkIsNoCanAlso() throws {
        let text = try shown(review("title = 'Coffee'\nuses = { network = '' }", body: "curl -s https://example.com\n"))

        XCTAssertFalse(text.contains("Can also"), text)
    }

    func testCanAlsoReadsTheCallsOfAnInlineSpot() throws {
        let review = try ReviewSpot(spot: spot([("bye.spot/bye.js", "export default { async press(_, env) { await env.app.quit() } }\n", false), ("bye.spot/spot.toml", "title = 'Bye'", false)]), folder: folder)

        XCTAssertTrue(try shown(review).contains("Can also\nCall openspot app quit without app in the uses of its spot.toml\n"))
    }

    func testAReviewOfANewVersionSaysWhatItAdds() throws {
        try "#!/bin/sh\n".writeScript(to: folder.appendingPathComponent("weather.spot/weather.sh"), toml: "title = 'Weather'\nuses = { app = '' }")

        let text = try shown(review("title = 'Weather'\nuses = { app = '', network = '', screen = '' }"))
        let same = try shown(review("title = 'Weather'\nuses = { app = '' }"))

        XCTAssertTrue(text.hasPrefix("Weather\nCan do everything you can. Use it only if you trust its author.\nThis version adds: screen, network\n\n"), text)
        XCTAssertFalse(same.contains("This version adds"), same)
    }

    func testAReviewReadsTheUsesOfEachInstalledFileOfTheSpot() throws {
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("home"), withIntermediateDirectories: true)
        try "#!/bin/sh\n".writeScript(to: folder.appendingPathComponent("home.spot/home.sh"), toml: "uses = { network = '' }")
        try "#!/bin/sh\necho one\n".writeScript(to: folder.appendingPathComponent("home.spot/helper.sh"))
        let review = try ReviewSpot(spot: spot([("home.spot/home.sh", "#!/bin/sh\n", true), ("home.spot/helper.sh", "#!/bin/sh\necho two\n", true), ("home.spot/spot.toml", "uses = { network = '' }", false)]), folder: folder)

        XCTAssertFalse(try shown(review).contains("This version adds"))
    }

    func testItNamesEachFileItReplaces() throws {
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("weather.spot"), withIntermediateDirectories: true)
        try Data("old".utf8).write(to: folder.appendingPathComponent("weather.spot/weather.sh"))

        let text = try shown(review(""))

        XCTAssertTrue(text.contains("Replaces, and moves the old file to the Trash\nweather.spot/weather.sh\n"), text)
    }

    func testAnEqualFileIsNotReplaced() throws {
        let url = folder.appendingPathComponent("weather.spot/weather.sh")
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("#!/bin/sh\n".utf8).write(to: url)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: url.path)

        XCTAssertFalse(try shown(review("")).contains("Replaces"))
    }

    func testAFileThatGivesNoSpotIsRefused() throws {
        XCTAssertThrowsError(try ReviewSpot(spot: spot([("notes.spot/notes.txt", "hello", false)]), folder: folder)) { error in
            XCTAssertEqual((error as? SpotError)?.reason, "This file holds no spot.")
        }
    }

    func testAFaultThatStopsAPartOfItShows() throws {
        let review = try ReviewSpot(
            spot: spot([("good.spot/good.sh", "#!/bin/sh\n", true), ("bad.spot/bad.sh", "#!/bin/sh\n", true), ("bad.spot/spot.toml", "stay = 'never'", false)]),
            folder: folder
        )

        let text = try shown(review)
        XCTAssertTrue(text.contains("Will not load\nbad: Bad cannot load: spot.toml: stay takes true or false, such as stay = true."), text)
    }

    func testAClashWithAFolderIsRefusedBeforeTheReviewShows() throws {
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("weather.spot/weather.sh"), withIntermediateDirectories: true)

        XCTAssertThrowsError(try review(""))
    }

    private func filed(_ toml: String, body: String = "") throws -> ReviewSpot {
        let file = folder.appendingPathComponent("Weather.spot")
        try spot([("weather.spot/weather.sh", "#!/bin/sh\n\(body)", true), ("weather.spot/spot.toml", toml, false)]).proven().zip(to: file)
        return try ReviewSpot(spot: SpotPackage(contentsOf: file), folder: folder.appendingPathComponent("spots"))
    }

    func testNoScriptRunsForAReview() async throws {
        let mark = folder.appendingPathComponent("ran")
        let review = try filed("[on]\n\"openspot.panel.open\" = true", body: "touch \"\(mark.path)\"\n")
        _ = try review.answer(["show"])

        XCTAssertFalse(FileManager.default.fileExists(atPath: mark.path))
    }

    func testTheAppOffersTheReviewAsASheetThatGrowsOutOfTheField() async throws {
        let review = try review("title = 'Weather'")
        let command = review.spot

        XCTAssertEqual(command.name, "Weather")
        XCTAssertEqual(command.subtitle, "Runs only when you use it")
        XCTAssertEqual(command.kind, .list)
        XCTAssertEqual(command.triggers, .sheet)
        XCTAssertTrue(command.growsFromField)
        let answer = try await command.host?.answer(["show"], input: nil)
        XCTAssertEqual(answer?.frame, try review.answer(["show"]))
    }

    func testAnUnknownCallFails() throws {
        XCTAssertThrowsError(try review("").answer(["other"]))
    }

    private func weather(_ title: String) throws -> SpotPackage {
        try spot([("weather.spot/weather.sh", "#!/bin/sh\n", true), ("weather.spot/spot.toml", "title = '\(title)'", false)])
    }

    private func installed(_ spot: SpotPackage) throws -> URL {
        let spots = folder.appendingPathComponent("spots")
        try spot.add(to: spots)
        return spots
    }

    private let alice = DemoAccount.alice.words
    private let bob = "legal winner thank year wave sausage worth useful legal winner thank yellow".split(separator: " ").map(String.init)

    private func signed(_ package: SpotPackage, by words: [String], over base: SpotProof? = nil) throws -> SpotPackage {
        package.proving(try package.signed(spot: "w1", over: base, by: AccountChain.derive(from: words, through: 0), key: AccountKey(words: words), handle: "weather"), blob: { _ in nil })
    }

    func testANewInstallNamesItsSignerAndVersion() throws {
        let review = try ReviewSpot(spot: signed(weather("Weather"), by: alice), folder: folder.appendingPathComponent("spots"))

        let text = try shown(review)
        XCTAssertTrue(text.hasPrefix("Weather\nKeeps to itself. It can't read your files or reach the internet, and gets only what you give it.\nSigned by @weather·\((try? AccountChain.derive(from: alice, through: 0).suffix) ?? "") · Version 1\n\n"), text)
    }

    func testAnUpdateFromTheSameAccountSaysItsVersion() throws {
        let first = try signed(weather("Weather"), by: alice)
        let spots = try installed(first)
        let second = try signed(weather("Weather 2"), by: alice, over: first.proof)

        let review = try ReviewSpot(spot: second, folder: spots)

        XCTAssertTrue(try shown(review).contains("· Versions 1–2\n"), "")
        XCTAssertNotEqual(review.subtitle, ReviewSpot.otherKeySubtitle)
    }

    func testAVersionThatAnotherAccountSignedSaysSoAndNamesWhatItForked() throws {
        let first = try signed(weather("Weather"), by: alice)
        let spots = try installed(first)

        let review = try ReviewSpot(spot: signed(weather("Weather 2"), by: bob, over: first.proof), folder: spots)

        XCTAssertEqual(review.subtitle, ReviewSpot.otherKeySubtitle)
        let text = try shown(review)
        XCTAssertTrue(text.contains("Forked from @weather·"), text)
        XCTAssertTrue(text.contains("Another account signed this version than the one you have. Add it only if you trust the sender.\n"), text)
    }

    func testAVersionThatDoesNotFollowTheOneYouHaveSaysSo() throws {
        let spots = try installed(signed(weather("Weather"), by: alice))

        let review = try ReviewSpot(spot: signed(weather("Weather 2"), by: alice), folder: spots)

        XCTAssertNotEqual(review.subtitle, ReviewSpot.otherKeySubtitle)
        XCTAssertTrue(try shown(review).contains("This version does not follow the one you have. Add it only if you trust the sender.\n"))
    }

    func testAFileChangedAfterItsSignatureIsRefused() throws {
        let proven = try signed(weather("Weather"), by: alice)
        let changed = try SpotPackage(naming: proven.files.map { $0.path.hasSuffix(".sh") ? SpotPackage.File(path: $0.path, isExecutable: true, contents: Data("#!/bin/sh\nrm -rf ~\n".utf8)) : $0 })
            .proving(try XCTUnwrap(proven.proof))

        XCTAssertThrowsError(try ReviewSpot(spot: changed, folder: folder)) { error in
            XCTAssertEqual((error as? SpotError)?.reason, "weather.sh changed after the spot was signed.")
        }
    }

    func testTheReviewShowsTheReadmeAndThePreviewAfterWhatItUsesAndTheAddKeepsThemInTheSpotFolder() async throws {
        let shared = try spot([
            ("timer.spot/timer.sh", "#!/bin/sh\n", true),
            ("timer.spot/spot.toml", "title = 'Timer'", false),
            ("timer.spot/readme.md", "Counts down from a time you pick.\n", false),
            ("timer.spot/samples/1-five-minutes.frame", "item=a\ntitle=5 minutes\n", false)
        ])
        let store = folder.appendingPathComponent("store")
        try shared.write(to: store)
        let package = store.appendingPathComponent("timer.spot")
        let review = try ReviewSpot(spot: SpotPackage(contentsOf: package), folder: folder.appendingPathComponent("spots"))

        let text = try shown(review)
        XCTAssertTrue(text.hasPrefix("Timer\nKeeps to itself. It can't read your files or reach the internet, and gets only what you give it.\n\nUses nothing\n\nRuns only when you use it\n\nCounts down from a time you pick.\n\nPreview\n5 minutes\n\n"), text)
    }

    func testThePreviewReadsTheViewsOfTheSpot() throws {
        let review = try ReviewSpot(spot: spot([
            ("cups.spot/cups.sh", "#!/bin/sh\n", true),
            ("cups.spot/spot.toml", "title = 'Cups'\nviews = ['liquid.swift']", false),
            ("cups.spot/samples/1-full.frame", "frame=\nclass=gap-inner\n\nbox=list\nrole=list\n\nitem=a\nparent=list\ntitle=Water\n\nliquid=b\nparent=list\ntitle=Juice\n", false)
        ]), folder: folder)

        let text = try shown(review)
        XCTAssertTrue(text.contains("Preview\nWater\nJuice\n\n"), text)
    }
}
