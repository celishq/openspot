import AppKit
import OpenspotCore

@MainActor
enum SpotCommandLine {
    private static let postedKeysPause: Duration = .milliseconds(100)

    static func run(_ call: CommandLineCall, words: [String]) -> Never {
        enterBundle()
        let output = CommandOutput(isTerminal: isatty(STDOUT_FILENO) == 1, sink: StandardStreams())
        var info = stat()
        let hasStdin = fstat(0, &info) == 0 && (info.st_mode & S_IFMT == S_IFIFO || info.st_mode & S_IFMT == S_IFREG)
        let request = CommandRequest(arguments: words, folder: FileManager.default.currentDirectoryPath, hasStdin: hasStdin)
        if let work = CommandAPI(mac: SpotMac().mac, places: .standard).work(for: call, request: request, stdin: DataStream { FileHandle.standardInput.readDataToEndOfFile() }, output: output) {
            Task {
                let answer = await work()
                output.print(answer.output)
                output.report(answer.errors)
                if call.value as? ClipboardCall == .paste(nil) { try? await Task.sleep(for: postedKeysPause) }
                exit(answer.code)
            }
            if call.rule.flags.contains(.events) {
                NSApplication.shared.setActivationPolicy(.accessory)
                NSApplication.shared.run()
            }
            dispatchMain()
        }
        if call.value is RenderCall {
            let theme = ThemeFolder.standard(environment: ProcessInfo.processInfo.environment, builtIn: SpotMac().mac.theme).read()
            SpotLoadedTheme.shared.take(theme)
        }
        switch call.value {
        case SpotCall.show(let id) as SpotCall:
            SpotShowLink.send(id)
        case RenderCall.spot(let id, let size?, let sample?, let path, let isLight) as RenderCall:
            SpotCardPicture.run(spot: id, sample: sample, size: size, path: path, isLight: isLight)
        case RenderCall.spot(let id, let size?, nil, let path, let isLight) as RenderCall:
            SpotCardPicture.run(spot: id, size: size, path: path, isLight: isLight)
        case RenderCall.spot(let id, nil, let sample, let path, let isLight) as RenderCall:
            renderSheet(of: id, sample: sample, to: path, isLight: isLight)
        case RenderCall.sheet(let path, let view) as RenderCall:
            SpotSheetPicture.run(text: standardInput, path: path, view: view)
        case RenderCall.card(let size, let path) as RenderCall:
            SpotCardPicture.run(text: standardInput, size: size, path: path)
        case RenderCall.panel(let path, let scene) as RenderCall where scene.arranging == .hub:
            HubPicture.run(path: path, scene: scene)
        case RenderCall.panel(let path, let scene) as RenderCall:
            SpotPanelPicture.run(path: path, scene: scene)
        case RenderCall.store(let path, let scene) as RenderCall:
            HubPicture.run(path: path, scene: PanelScene(arranging: .hub, isLight: scene.isLight), store: scene)
        case RenderCall.settings(let at, let path, let isLight, let isSmallest) as RenderCall:
            HubPicture.run(path: path, scene: PanelScene(arranging: .hub, isLight: isLight, hidesPane: isSmallest, hidesList: isSmallest, isSmallest: isSmallest), settings: at.map { SettingsPlace(place: $0) ?? .general } ?? .general)
        case RenderCall.playground(let at, let path, let isLight) as RenderCall:
            PlaygroundPicture.run(path: path, at: at, isLight: isLight)
        case RenderCall.timeline(let path, let isLight) as RenderCall:
            TimelinePicture.run(path: path, isLight: isLight)
        case HelperCall.capability(SpotTranslation.capability.name) as HelperCall:
            SpotTranslation.serve()
        case HelperCall.capability(SpotImages.capability.name) as HelperCall:
            SpotImages.serve()
        case HelperCall.capability(SpotLinks.capability.name) as HelperCall:
            SpotLinks.serve()
        case HelperCall.capability(SpotRecording.capability.name) as HelperCall:
            SpotRecording.serve()
        case HelperCall.capability(SpotBluetooth.capability.name) as HelperCall:
            SpotBluetooth.serve()
        case HelperCall.labels(let path) as HelperCall:
            SpotPictureLabels.serve(path)
        case HelperCall.lift(let path, let place) as HelperCall:
            SpotPictureLift.serve(path, to: place)
        case HelperCall.capability(SpotBluetoothAccess.name) as HelperCall:
            SpotBluetoothAccess.print()
        case HelperCall.glyphs(let side, let fontSize, let path) as HelperCall:
            let glyphs = standardInput.split(separator: "\n").map(String.init)
            exit(SpotGlyphBook.write(GlyphBook(glyphs: glyphs, side: side, fontSize: fontSize), to: path) ? 0 : 1)
        default:
            FileHandle.standardError.write(Data("openspot cannot do this: \(words.joined(separator: " "))\n\n\(CommandLineCall.usage)".utf8))
            exit(2)
        }
    }

    private static func enterBundle() {
        guard Bundle.main.bundleIdentifier == nil else { return }
        var size = UInt32(PATH_MAX)
        var path = [CChar](repeating: 0, count: Int(size))
        guard _NSGetExecutablePath(&path, &size) == 0, let real = realpath(path, nil) else { return }
        defer { free(real) }
        guard strcmp(real, path) != 0 else { return }
        execv(real, CommandLine.unsafeArgv)
    }

    nonisolated private static var standardInput: String {
        String(decoding: FileHandle.standardInput.readDataToEndOfFile(), as: UTF8.self)
    }

    private static func renderSheet(of id: String, sample: String?, to path: String, isLight: Bool) -> Never {
        let model = SpotsModel(host: SpotQuietHost.shared, runs: SpotRuns())
        var loaded = false
        Task {
            await model.reload()
            loaded = true
        }
        while !loaded { RunLoop.main.run(mode: .default, before: .distantFuture) }
        guard let spot = model.pictured(id)?.spot else {
            FileHandle.standardError.write(Data("Openspot has no spot \(id). Run `openspot check spots` to see each file that does not load.\n".utf8))
            exit(1)
        }
        if let sample {
            guard let found = SpotSample.named(sample, of: spot) else {
                FileHandle.standardError.write(Data("\(SpotSample.missing(sample, of: spot))\n".utf8))
                exit(1)
            }
            SpotSheetPicture.run(text: found.text, path: path, spot: spot, isLight: isLight)
        }
        var answer: Result<String, Error>?
        Task {
            do { answer = .success(try await SpotRuns().answer(of: spot, ScriptEntry.show.name, limit: 10)) } catch { answer = .failure(error) }
        }
        while answer == nil { RunLoop.main.run(mode: .default, before: .distantFuture) }
        guard case .success(let text)? = answer, !text.isEmpty else {
            let reason = if case .failure(let error)? = answer { SpotsModel.reason(error) } else { "\(spot.name) printed no sheet." }
            FileHandle.standardError.write(Data("\(reason)\n".utf8))
            exit(1)
        }
        SpotSheetPicture.run(text: text, path: path, spot: spot, isLight: isLight)
    }
}

private struct StandardStreams: CommandSink {
    func write(_ bytes: Data, isError: Bool) {
        (isError ? FileHandle.standardError : FileHandle.standardOutput).write(bytes)
    }
}
