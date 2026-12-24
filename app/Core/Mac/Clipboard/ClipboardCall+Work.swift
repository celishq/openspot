import Foundation

extension ClipboardCall {
    func work(in context: CallContext) -> CommandAPI.Work? {
        guard let work = settledWork(in: context) else { return nil }
        return { [runs = context.runs] in
            await runs?.clipboardLoans.settle()
            return await work()
        }
    }

    private func settledWork(in context: CallContext) -> CommandAPI.Work? {
        let mac = context.mac.clipboard
        switch self {
        case .copy(let given, true):
            guard let runs = context.runs else { return CommandAnswer.notRunning("clipboard copy --secret") }
            return CommandAnswer.work { [folder = context.folder, stdin = context.stdin] in
                guard case .text(let text) = await Self.value(of: given, in: folder, stdin: stdin), !text.isEmpty else { return "" }
                let board = try Mac.part(mac, "clipboard")
                let seen = await runs.clipboardLoans.begin()
                await runs.clipboardLoans.keep(secret: try Clipboard(board: board).lend(secret: text), seen: seen, on: board)
                return ""
            }
        case .copy(.input, false):
            return CommandAnswer.work { [stdin = context.stdin] in
                try Clipboard(board: try Mac.part(mac, "clipboard")).copy(bytes: await stdin.bytes())
                return ""
            }
        case .copy(let given, false):
            return CommandAnswer.work { [folder = context.folder, stdin = context.stdin] in
                let clipboard = try Mac.part(mac, "clipboard")
                switch await Self.value(of: given, in: folder, stdin: stdin) {
                case .file(let url): try clipboard.copy(file: url)
                case .text(let text): try clipboard.copy(text: text)
                }
                return ""
            }
        case .paste(nil):
            return CommandAnswer.work {
                try Mac.part(mac, "clipboard").paste()
                return ""
            }
        case .paste(let given?):
            guard let runs = context.runs else { return CommandAnswer.notRunning("clipboard paste") }
            return CommandAnswer.work { [folder = context.folder, stdin = context.stdin] in
                try await Clipboard(board: try Mac.part(mac, "clipboard")).paste(await Self.value(of: given, in: folder, stdin: stdin), loans: runs.clipboardLoans)
                return ""
            }
        case .read(nil, false):
            return CommandAnswer.work { mac?.text() ?? "" }
        case .read(let within?, false):
            guard let runs = context.runs else { return CommandAnswer.notRunning("clipboard read --within") }
            return CommandAnswer.work {
                guard await runs.copyWatch.isSeen(within: within) else { return "" }
                return mac?.text() ?? ""
            }
        case .read(nil, true):
            return blocks(mac, images: Self.pictures(in: context), clock: context.runs?.clock ?? RunClock(), runs: context.runs)
        case .read(let within?, true):
            guard let runs = context.runs else { return CommandAnswer.notRunning("clipboard read --within") }
            return blocks(mac, images: Self.pictures(in: context), clock: runs.clock, within: within, runs: runs)
        }
    }

    private static func pictures(in context: CallContext) -> URL {
        guard let data = context.caller?.dataName, context.readFence() != nil else { return context.places.clipboard }
        return ScriptProcess.tempFolder(base: context.runs?.environment ?? ProcessInfo.processInfo.environment, dataName: data)
    }

    private static func value(of given: ClipboardGiven, in folder: URL, stdin: any ByteStream) async -> Pasted {
        switch given {
        case .input: .text(await stdin.text())
        case .text(let text): .text(text)
        case .file(let path): .file(URL(fileURLWithPath: path, relativeTo: folder).standardizedFileURL)
        }
    }

    private func blocks(_ mac: (any MacClipboard)?, images: URL, clock: RunClock, within limit: TimeInterval? = nil, runs: SpotRuns?) -> CommandAPI.Work {
        CommandAnswer.work {
            if let limit, let runs, await !runs.copyWatch.isSeen(within: limit) { return "" }
            guard let mac else { return "" }
            let app = await runs?.copyWatch.copyApp()
            let source = [app.map { TextBlock.Field(key: "app", value: $0.id) }, app?.path.map { TextBlock.Field(key: "icon", value: $0) }].compactMap { $0 }
            switch ClipboardContents(of: mac) {
            case .none:
                return ""
            case .files(let urls):
                return TextBlock(fields: Thing.Kind.file.fields(urls.map(\.path)) + source).text
            case .text:
                let text = autoreleasepool { mac.text() }
                guard text.utf8.count <= Timeline.entryLimit, text.contains(where: { !$0.isWhitespace }) else { return "" }
                let value = TextBlock(fields: (Clipboard.link(in: text).map { Thing.Kind.url.fields([$0]) } ?? Thing.Kind.text.fields([text])) + source)
                let peek = text.count > HexColor.cssLimit ? [] : HexColor(css: text)?.peek ?? []
                return ([value] + peek).map(\.text).joined(separator: "\n")
            case .image(let kind):
                guard let data = autoreleasepool(invoking: { mac.image() }) else { return "" }
                let folder = images.appendingPathComponent("blocks", isDirectory: true)
                let hourAgo = clock.now().addingTimeInterval(-3_600)
                for old in (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.contentModificationDateKey])) ?? [] {
                    if let made = try? old.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate, made < hourAgo { try? FileManager.default.removeItem(at: old) }
                }
                try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                let file = folder.appendingPathComponent("Copied image \(mac.count()) \(UUID().uuidString.prefix(8)).\(kind)")
                try data.write(to: file, options: .atomic)
                return TextBlock(fields: Thing.Kind.file.fields([file.path]) + [.init(key: "title", value: "Copied image")] + source).text
            }
        }
    }
}
