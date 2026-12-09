import AppKit
import OpenspotCore

@MainActor
enum SpotCommandLine {
    private static let postedKeysPause: Duration = .milliseconds(100)

    static func run(_ call: CommandLineCall, words: [String]) -> Never {
        enterBundle()
        let output = CommandOutput { text, isError in (isError ? FileHandle.standardError : FileHandle.standardOutput).write(Data(text.utf8)) }
        if call.rule.flags.contains(.startsScripts) { ProcessGroups.watch() }
        var info = stat()
        let isPiped = fstat(0, &info) == 0 && (info.st_mode & S_IFMT == S_IFIFO || info.st_mode & S_IFMT == S_IFREG)
        let request = CommandRequest(arguments: words, folder: FileManager.default.currentDirectoryPath, isPiped: isPiped)
        if let work = CommandAPI(mac: SpotMac().mac, places: .standard).work(for: call, request: request, input: { standardInput }, output: output) {
            Task {
                let answer = await work()
                output.print(answer.output)
                output.report(answer.errors)
                if call.value as? ClipboardCommand == .paste(nil) { try? await Task.sleep(for: postedKeysPause) }
                exit(answer.code)
            }
            if call.rule.flags.contains(.events) {
                NSApplication.shared.setActivationPolicy(.accessory)
                NSApplication.shared.run()
            }
            dispatchMain()
        }
        if call.value is RenderCommand {
            let theme = ThemeFolder.standard(environment: ProcessInfo.processInfo.environment, builtIn: SpotMac().mac.theme).read()
            SpotLoadedTheme.shared.take(theme)
        }
        switch call.value {
        case SpotCommand.show(let id) as SpotCommand:
            SpotShowLink.send(id)
        case RenderCommand.spot(let id, let size?, let sample?, let path, let isLight) as RenderCommand:
            SpotCardPicture.run(spot: id, sample: sample, size: size, path: path, isLight: isLight)
        case RenderCommand.spot(let id, let size?, nil, let path, let isLight) as RenderCommand:
            SpotCardPicture.run(spot: id, size: size, path: path, isLight: isLight)
        case RenderCommand.spot(let id, nil, let sample, let path, let isLight) as RenderCommand:
            renderSheet(of: id, sample: sample, to: path, isLight: isLight)
        case RenderCommand.sheet(let path, let view) as RenderCommand:
            SpotSheetPicture.run(text: standardInput, path: path, view: view)
        case RenderCommand.card(let size, let path) as RenderCommand:
            SpotCardPicture.run(text: standardInput, size: size, path: path)
        case RenderCommand.panel(let path, let scene) as RenderCommand where scene.arranging == .full:
            SpotArrangePicture.run(path: path, scene: scene)
        case RenderCommand.panel(let path, let scene) as RenderCommand:
            SpotPanelPicture.run(path: path, scene: scene)
        case RenderCommand.store(let path, let scene) as RenderCommand:
            SpotStorePicture.run(path: path, scene: scene)
        case RenderCommand.settings(let at, let path, let isLight, let isSmallest) as RenderCommand:
            SettingsPicture.run(path: path, at: at, isLight: isLight, isSmallest: isSmallest)
        case RenderCommand.playground(let at, let path, let isLight) as RenderCommand:
            PlaygroundPicture.run(path: path, at: at, isLight: isLight)
        case HelperCommand.capability(SpotTranslation.capability.name) as HelperCommand:
            SpotTranslation.serve()
        case HelperCommand.capability(SpotRecording.capability.name) as HelperCommand:
            SpotRecording.serve()
        case HelperCommand.glyphs(let side, let fontSize, let path) as HelperCommand:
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
