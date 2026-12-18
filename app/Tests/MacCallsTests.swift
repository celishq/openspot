import XCTest
import ImageIO
@testable import OpenspotCore

final class MacCallsTests: XCTestCase {
    private final class Acts: @unchecked Sendable {
        private let lock = NSLock()
        private var kept: [String] = []

        var all: [String] { lock.withLock { kept } }

        func keep(_ act: String) {
            lock.withLock { kept.append(act) }
        }
    }

    private struct Windows: MacWindows {
        let acts: Acts

        func frame() async throws -> WindowFrame { WindowFrame(window: CGRect(x: 10, y: 20, width: 300, height: 400), area: CGRect(x: 0, y: 33, width: 1728, height: 1084)) }

        func move(_ move: WindowMove) async throws {
            acts.keep(move == WindowMove(words: ["0 0 1/2 1", "1/2 0 1/2 1"]) ? "move halves" : "move other")
        }

        func list(of app: String?) async throws -> [MacWindow] { [] }
    }

    private struct Screen: MacScreen {
        let acts: Acts

        func devices() async -> [ScreenDevice] {
            [
                ScreenDevice(kind: .display, id: "1", name: "Built-in", detail: "1728×1117"),
                ScreenDevice(kind: .window, id: "42", name: "Notes", detail: "Notes", app: "/Applications/Notes.app"),
                ScreenDevice(kind: .mic, id: "m1", name: "MacBook Microphone"),
                ScreenDevice(kind: .camera, id: "c1", name: "FaceTime Camera")
            ]
        }

        func shot(_ capture: ScreenCapture, in folder: URL) async throws -> URL? {
            acts.keep("shot \(capture.file ?? "-") in \(folder.lastPathComponent)")
            return URL(fileURLWithPath: "/shots/a.png")
        }

        func picture(of capture: ScreenCapture) async throws -> ScreenPicture? {
            acts.keep("picture")
            guard capture.source != .window(nil) else { return nil }
            if capture.source == .display(2) { throw SpotError.failed(1, "Openspot cannot see the screen.", fix: URL(string: "x-apple.systempreferences:screen")) }
            let context = try XCTUnwrap(CGContext(data: nil, width: 3, height: 2, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            context.setFillColor(CGColor(srgbRed: 1, green: 0.5, blue: 0, alpha: 1))
            context.fill(CGRect(x: 0, y: 0, width: 3, height: 2))
            return ScreenPicture(image: try XCTUnwrap(context.makeImage()), scale: 2)
        }

        func startRecording(_ capture: ScreenCapture, in folder: URL, stream: FileHandle?) async throws {
            acts.keep("record \(capture.file ?? "-") in \(folder.lastPathComponent)")
        }

        func stopRecording() async throws -> ScreenRecording { ScreenRecording(file: "/shots/a.mp4", camera: "/shots/a.camera.mov") }
        func recording() async throws -> ScreenRecording? { nil }
    }

    private struct FakeTranslation: MacTranslation {
        let acts: Acts

        func translate(_ text: String, from: String?, to: String?) async throws -> TranslatedText {
            acts.keep("translate \(text) from \(from ?? "-") to \(to ?? "-")")
            return TranslatedText(text: "hello")
        }

        func languages() async throws -> [String] { ["uk", "en"] }
    }

    private struct FakeImages: MacImages {
        let acts: Acts

        func text(in image: Data) async throws -> [String] {
            acts.keep("text of \(String(decoding: image, as: UTF8.self))")
            return ["Hello", "World"]
        }

        func codes(in image: Data) async throws -> [ImageCode] {
            acts.keep("codes of \(String(decoding: image, as: UTF8.self))")
            return [ImageCode(code: "https://openspot.sh", kind: "qr"), ImageCode(code: "4006381333931", kind: "ean13")]
        }
    }

    private var client: TestClient!
    private var socket: CommandSocket?
    private let acts = Acts()
    private let board = FakeClipboard(text: "kept text")

    private var host: Mac {
        Mac(
            clipboard: board, windows: Windows(acts: acts), screen: Screen(acts: acts), translation: FakeTranslation(acts: acts), images: FakeImages(acts: acts),
            pickColor: { HexColor(red: 1, green: 0x88 / 255.0, blue: 0) }, pickFolder: { URL(fileURLWithPath: "/Users/a/Repos") }
        )
    }

    private var folder: URL { client.folder }
    private var config: URL { client.config }

    override func setUpWithError() throws {
        client = try TestClient()
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("A.app/Contents/MacOS"), withIntermediateDirectories: true)
        try "#!/bin/sh\necho \"alone: $*\"\n".writeScript(to: folder.appendingPathComponent("A.app/Contents/MacOS/Openspot"))
        socket = CommandSocket(folder: config, api: CommandAPI(mac: host, places: .test(["OPENSPOT_CONFIG": config.path])))
    }

    override func tearDownWithError() throws {
        socket?.close()
        client.remove()
    }

    private func run(_ arguments: [String], input: String = "", in place: URL? = nil) throws -> (output: String, errors: String, code: Int32) {
        try client.run(arguments, input: input, in: place)
    }

    func testTheAppAnswersThroughItsSocketWhenTheConfigFolderHasALongPath() throws {
        let deep = folder.appendingPathComponent(String(repeating: "deep-folder-", count: 10), isDirectory: true)
        try FileManager.default.createDirectory(at: deep, withIntermediateDirectories: true)
        XCTAssertGreaterThan(deep.appendingPathComponent(CommandSocket.name).path.utf8.count, 103)
        let socket = try XCTUnwrap(CommandSocket(folder: deep, api: CommandAPI(mac: host, places: .test(["OPENSPOT_CONFIG": deep.path]))))
        defer { socket.close() }

        let answer = try client.run(["clipboard", "read"], config: deep)

        XCTAssertEqual(answer.output, "kept text")
        XCTAssertEqual(answer.code, 0)
    }

    func testTheAppCopiesStdinAndAFileOfTheCallersFolderReadsAndPastes() throws {
        let place = folder.appendingPathComponent("notes", isDirectory: true)
        try FileManager.default.createDirectory(at: place, withIntermediateDirectories: true)

        let read = try run(["clipboard", "read"])
        let copied = try run(["clipboard", "copy"], input: "hello")
        let words = board.text()
        let text = try run(["clipboard", "copy", "--text", "rgb(255 0 0)"])
        let given = board.text()
        let file = try run(["clipboard", "copy", "list.txt"], in: place)
        let pasted = try run(["clipboard", "paste"])

        XCTAssertEqual([copied.code, file.code, read.code, pasted.code], [0, 0, 0, 0], copied.output + file.output + pasted.output)
        XCTAssertEqual(read.output, "kept text")
        XCTAssertEqual(words, "hello")
        XCTAssertEqual(text.code, 0, text.output)
        XCTAssertEqual(given, "rgb(255 0 0)")
        XCTAssertEqual(board.text(), URL(fileURLWithPath: "\(place.path)/list.txt").absoluteString)
        XCTAssertEqual(board.pasteCount, 1)
    }

    private func bytes(_ arguments: [String], input: Data = Data()) throws -> (output: Data, errors: String, code: Int32) {
        let call = try client.start(arguments)
        let writer = call.input.fileHandleForWriting
        DispatchQueue.global().async {
            writer.write(input)
            try? writer.close()
        }
        let output = call.output.fileHandleForReading.readDataToEndOfFile()
        let errors = call.errors.fileHandleForReading.readDataToEndOfFile()
        call.process.waitUntilExit()
        return (output, String(decoding: errors, as: UTF8.self), call.process.terminationStatus)
    }

    private func picture(in data: Data) -> (type: String, width: Int)? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil), let type = CGImageSourceGetType(source),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { return nil }
        return (type as String, image.width)
    }

    func testAShotToADashWritesAPNGToStdoutAndAFormatPicksAnother() throws {
        let png = try bytes(["screen", "shot", "display:1", "-"])
        let jpeg = try bytes(["screen", "shot", "--format", "jpg", "display:1", "-"])
        let heic = try bytes(["screen", "shot", "display:1", "--format", "heic", "-"])

        XCTAssertEqual([png.code, jpeg.code, heic.code], [0, 0, 0], png.errors + jpeg.errors + heic.errors)
        XCTAssertEqual(picture(in: png.output)?.type, "public.png")
        XCTAssertEqual(picture(in: png.output)?.width, 3)
        XCTAssertEqual(picture(in: jpeg.output)?.type, "public.jpeg")
        XCTAssertEqual(picture(in: heic.output)?.type, "public.heic")
        XCTAssertEqual(acts.all, ["picture", "picture", "picture"])
    }

    func testAShotToADashThatThePersonCancelsPrintsNothing() throws {
        let cancelled = try bytes(["screen", "shot", "window", "-"])

        XCTAssertEqual(cancelled.code, 0, cancelled.errors)
        XCTAssertEqual(cancelled.output, Data())
        XCTAssertEqual(cancelled.errors, "")
    }

    func testAShotToADashThatFailsKeepsItsFixOffStdout() throws {
        let denied = try bytes(["screen", "shot", "display:2", "-"])

        XCTAssertEqual(denied.code, 1)
        XCTAssertEqual(denied.output, Data())
        XCTAssertEqual(denied.errors, "Openspot cannot see the screen.\nlink=x-apple.systempreferences:screen\n")
    }

    func testAShotWhoseFormatDisagreesWithItsFileFails() throws {
        let shot = try run(["screen", "shot", "--format", "jpg", "a.png"])

        XCTAssertEqual(shot.code, 1)
        XCTAssertEqual(shot.errors, "Openspot cannot write a .jpg picture as a.png. Name a .jpg file, or leave out --format.\n")
        XCTAssertEqual(acts.all, [])
    }

    func testAShotToADashRefusesATerminalBeforeItCaptures() throws {
        var main: Int32 = -1
        var side: Int32 = -1
        XCTAssertEqual(openpty(&main, &side, nil, nil, nil), 0)
        let terminal = FileHandle(fileDescriptor: main, closeOnDealloc: true)
        let errors = Pipe()
        let process = Process()
        process.executableURL = client.program
        process.arguments = ["screen", "shot", "display:1", "-"]
        process.environment = ["OPENSPOT_CONFIG": config.path, "PATH": "/usr/bin:/bin"]
        process.standardOutput = FileHandle(fileDescriptor: side, closeOnDealloc: true)
        process.standardError = errors
        process.standardInput = FileHandle.nullDevice
        try process.run()
        process.waitUntilExit()
        _ = terminal

        XCTAssertEqual(process.terminationStatus, 1)
        XCTAssertEqual(String(decoding: errors.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self), "Openspot cannot write a picture to the terminal. Name a file, or pipe it to a command.\n")
        XCTAssertEqual(acts.all, [])
    }

    func testAPictureOnStdinCopiesAsAPictureAndEmptyStdinCopiesNothing() throws {
        let png = try bytes(["screen", "shot", "display:1", "-"]).output
        let jpeg = try bytes(["screen", "shot", "--format", "jpg", "display:1", "-"]).output
        let before = board.count()

        let empty = try bytes(["clipboard", "copy"])
        let kept = (board.count(), board.text())
        let copied = try bytes(["clipboard", "copy"], input: png)
        let pictureTypes = board.types()
        let picture = board.image()
        let copiedJPEG = try bytes(["clipboard", "copy"], input: jpeg)
        let jpegTypes = board.types()

        XCTAssertEqual([empty.code, copied.code, copiedJPEG.code], [0, 0, 0], empty.errors + copied.errors + copiedJPEG.errors)
        XCTAssertEqual(kept.0, before)
        XCTAssertEqual(kept.1, "kept text")
        XCTAssertEqual(pictureTypes, ["public.png"])
        XCTAssertEqual(picture, png)
        XCTAssertEqual(jpegTypes, ["public.jpeg"])
    }

    func testTheAppReadsAndMovesTheWindowInFront() throws {
        let frame = try run(["window", "frame"])
        let moved = try run(["window", "move", "0 0 1/2 1", "1/2 0 1/2 1"])

        XCTAssertEqual(frame.output, "10 20 300 400 0 33 1728 1084\n")
        XCTAssertEqual([frame.code, moved.code], [0, 0], moved.output)
        XCTAssertEqual(acts.all, ["move halves"])
    }

    func testTheAppListsSourcesTakesAShotAndRecordsInTheCallersFolder() throws {
        let place = folder.appendingPathComponent("talks", isDirectory: true)
        try FileManager.default.createDirectory(at: place, withIntermediateDirectories: true)

        let sources = try run(["screen", "sources"])
        let shot = try run(["screen", "shot", "display:1", "a.png"], in: place)
        let start = try run(["screen", "record", "start", "display:1", "b.mp4"], in: place)
        let stop = try run(["screen", "record", "stop"])
        let status = try run(["screen", "record", "status"])

        XCTAssertEqual(sources.output, """
        item=display:1
        title=Built-in
        detail=Display · 1728×1117
        icon=display

        item=window:42
        title=Notes
        detail=Notes
        icon=/Applications/Notes.app

        item=system
        title=Sound of the Mac
        detail=Sound
        icon=speaker.wave.2

        item=mic:m1
        title=MacBook Microphone
        detail=Microphone
        icon=mic

        item=camera:c1
        title=FaceTime Camera
        detail=Camera
        icon=camera


        """)
        XCTAssertEqual([shot.output, stop.output, status.output], ["/shots/a.png\n", "/shots/a.mp4\n/shots/a.camera.mov\n", "state=idle\n"])
        XCTAssertEqual(start.code, 0, start.output)
        XCTAssertEqual(acts.all, ["shot a.png in talks", "record b.mp4 in talks"])
    }

    @MainActor
    func testASpotsCaptureIntoAFileOutsideItsFoldersIsRefused() async throws {
        let runs = SpotRuns()
        let fenced = runs.callers.issue(for: Spot(id: "shots", name: "Shots", url: folder.appendingPathComponent("shots.sh"), dataName: "shots", uses: [.screen]))
        let free = runs.callers.issue(for: Spot(id: "files", name: "Files", url: folder.appendingPathComponent("files.sh"), dataName: "files", settings: [Manifest.Setting(Manifest.Parameter(files: ["~"]))], uses: [.screen]))
        let api = CommandAPI(mac: host, places: .test(["OPENSPOT_CONFIG": config.path]), runs: runs)
        let home = URL(fileURLWithPath: try XCTUnwrap(ProcessInfo.processInfo.environment["HOME"], "the test scheme gives a private home"), isDirectory: true).standardizedFileURL
        let data = URL(fileURLWithPath: try XCTUnwrap(ScriptProcess.environment(base: ProcessInfo.processInfo.environment, app: "", dataName: "shots")["OPENSPOT_DATA"]), isDirectory: true)
        let outside = home.appendingPathComponent("Documents/mc-\(UUID().uuidString.prefix(8))", isDirectory: true)
        try FileManager.default.createSymbolicLink(at: folder.appendingPathComponent("away"), withDestinationURL: URL(fileURLWithPath: "/usr", isDirectory: true))
        func answer(_ arguments: [String], _ caller: SpotCaller, in place: URL) async throws -> CommandAnswer {
            let request = CommandRequest(arguments: arguments, folder: place.path, caller: caller)
            let work = try XCTUnwrap(api.work(for: try XCTUnwrap(api.call(of: request)), request: request))
            return await work()
        }

        let shot = try await answer(["screen", "shot", "display:1", "a.png"], fenced, in: outside)
        let events = try await answer(["screen", "record", "start", "display:1", "--events", outside.appendingPathComponent("e.json").path], fenced, in: data)
        let linked = try await answer(["screen", "shot", "display:1", "away/b.png"], fenced, in: folder)
        let climbed = try await answer(["screen", "shot", "display:1", "away/../g.png"], fenced, in: folder)
        let own = try await answer(["screen", "shot", "display:1", "c.png"], fenced, in: data)
        let temp = try await answer(["screen", "shot", "display:1", "d.png"], fenced, in: FileManager.default.temporaryDirectory)
        let desktop = try await answer(["screen", "shot", "display:1", "e.png"], fenced, in: home.appendingPathComponent("Desktop"))
        let anywhere = try await answer(["screen", "shot", "display:1", "f.png"], free, in: outside)

        XCTAssertEqual(shot.errors, "Openspot keeps Shots from writing \(outside.appendingPathComponent("a.png").path). Name a file in its data folder or a temp folder, or add its folder to `files` in its spot.toml.\n")
        XCTAssertEqual([shot.code, events.code, linked.code, climbed.code], [1, 1, 1, 1])
        XCTAssertEqual([own.code, temp.code, desktop.code, anywhere.code], [0, 0, 0, 0], own.errors + temp.errors + desktop.errors)
        XCTAssertEqual(acts.all, ["shot c.png in shots", "shot d.png in \(FileManager.default.temporaryDirectory.lastPathComponent)", "shot e.png in Desktop", "shot f.png in \(outside.lastPathComponent)"])
    }

    func testTheAppTranslatesStdinAndListsItsLanguages() throws {
        let translated = try run(["translate", "text", "--to", "en"], input: "hola")
        let languages = try run(["translate", "languages"])

        XCTAssertEqual(translated.output, "text=hello\n")
        XCTAssertEqual(TextBlock.blocks(in: languages.output).compactMap { $0.value("item") }.sorted(), ["en", "uk"])
        XCTAssertEqual(acts.all, ["translate hola from - to en"])
    }

    func testTheAppReadsTheTextAndTheCodesOfAPictureOnStdinOrInAFile() throws {
        try Data("picture".utf8).write(to: folder.appendingPathComponent("shot.png"))

        let text = try run(["image", "text"], input: "png")
        let file = try run(["image", "text", "shot.png"], in: folder)
        let codes = try run(["image", "codes", "-"], input: "qr")
        let empty = try run(["image", "codes"])

        XCTAssertEqual([text.code, file.code, codes.code, empty.code], [0, 0, 0, 0], text.errors + file.errors + codes.errors)
        XCTAssertEqual(text.output, "Hello\nWorld\n")
        XCTAssertEqual(codes.output, "code=https://openspot.sh\nkind=qr\n\ncode=4006381333931\nkind=ean13\n")
        XCTAssertEqual(empty.output, "")
        XCTAssertEqual(acts.all, ["text of png", "text of picture", "codes of qr"])
    }

    func testCoreWritesTheBlocksOfARecordingATranslationAndTheLanguages() {
        XCTAssertEqual(ScreenRecording.status(of: ScreenRecording(file: "/a.mp4", events: "/e.json", seconds: 7)), "state=recording\nfile=/a.mp4\nevents=/e.json\nseconds=7\n")
        XCTAssertEqual(ScreenRecording(block: ScreenRecording(file: "/a.mp4", camera: "/a.camera.mov", seconds: 7).block), ScreenRecording(file: "/a.mp4", camera: "/a.camera.mov", seconds: 7))
        XCTAssertNil(ScreenRecording(block: TextBlock(fields: [.init(key: "state", value: "idle")])))
        XCTAssertEqual(TranslatedText(status: .missing, from: "es", to: "uk").block.text, "status=missing\nfrom=es\nto=uk\n")
        XCTAssertEqual(TranslatedText(block: TranslatedText(text: "hello", from: "es", to: "en").block), TranslatedText(text: "hello", from: "es", to: "en"))
        XCTAssertEqual(TranslatedText().block.text, "")
        XCTAssertEqual(
            TranslatedText.languages(["uk", "en"], preferred: ["de-DE", "en"], locale: Locale(identifier: "en")),
            "preferred=de\npreferred=en\n\nitem=en\ntitle=English\n\nitem=uk\ntitle=Ukrainian\n"
        )
    }

    func testAMacWithNoPartSaysSoAndAFakeStubsOneNoun() async throws {
        let api = CommandAPI(mac: Mac(windows: Windows(acts: acts)), places: .test(["OPENSPOT_CONFIG": config.path]))
        func answer(_ arguments: [String]) async throws -> CommandAnswer {
            try await XCTUnwrap(api.work(for: .test(arguments)))()
        }

        let frame = try await answer(["window", "frame"])
        let copied = try await answer(["clipboard", "copy", "a.txt"])
        let sources = try await answer(["screen", "sources"])
        let translated = try await answer(["translate", "text"])
        let read = try await answer(["image", "text", "a.png"])
        let events = try await answer(["calendar", "events"])
        let colour = try await answer(["color", "pick"])

        XCTAssertEqual(frame.output, "10 20 300 400 0 33 1728 1084\n")
        XCTAssertEqual([copied.errors, sources.errors, translated.errors, events.errors], ["This Mac has no clipboard.\n", "This Mac has no screen.\n", "This Mac cannot translate.\n", "This Mac has no calendar.\n"])
        XCTAssertEqual([colour.output, colour.errors], ["", ""])
        XCTAssertEqual(read.errors, "This Mac cannot read pictures.\n")
    }


    func testTheAppAsksForAColourAndAFolder() async throws {
        let client = client!
        let colour = try await Task.detached { try client.run(["color", "pick"]) }.value
        let picked = try await Task.detached { try client.run(["folder", "pick"]) }.value

        XCTAssertEqual(colour.output, "#FF8800\n")
        XCTAssertEqual(picked.output, "/Users/a/Repos\n")
    }
}
