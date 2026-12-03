import Foundation

struct ClipboardCalls {
    let mac: (any MacClipboard)?
    let folder: URL

    func copy(_ path: String?, input: @escaping @Sendable () async -> String) -> CommandAPI.Work {
        CommandAnswer.work { [mac, folder] in
            let clipboard = try Mac.part(mac, "clipboard")
            if let path {
                try clipboard.copy(file: URL(fileURLWithPath: path, relativeTo: folder).standardizedFileURL)
            } else {
                try clipboard.copy(text: await input())
            }
            return ""
        }
    }

    func read() -> CommandAPI.Work {
        CommandAnswer.work { [mac] in mac?.text() ?? "" }
    }

    func read(within limit: TimeInterval, runs: SpotRuns) -> CommandAPI.Work {
        CommandAnswer.work { [mac] in
            guard await runs.isCopy(within: limit) else { return "" }
            return mac?.text() ?? ""
        }
    }

    func blocks(images: URL, clock: RunClock, within limit: TimeInterval? = nil, runs: SpotRuns? = nil) -> CommandAPI.Work {
        CommandAnswer.work { [mac] in
            if let limit, let runs, await !runs.isCopy(within: limit) { return "" }
            guard let mac else { return "" }
            let app = await runs?.copyApp()
            let source = [app.map { TextBlock.Field(key: "app", value: $0.bundleID) }, app?.path.map { TextBlock.Field(key: "icon", value: $0) }].compactMap { $0 }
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

    func paste() -> CommandAPI.Work {
        CommandAnswer.work { [mac] in
            try Mac.part(mac, "clipboard").paste()
            return ""
        }
    }

    private func end(_ loan: ClipboardLoan, of clipboard: any MacClipboard, seen: SeenCopy?, runs: SpotRuns?) async {
        if let runs {
            await runs.keep(seen) { clipboard.end(loan) }
        } else {
            _ = clipboard.end(loan)
        }
    }

    func paste(file path: String, runs: SpotRuns?) -> CommandAPI.Work {
        paste(.file(URL(fileURLWithPath: path, relativeTo: folder).standardizedFileURL), runs: runs)
    }

    func paste(_ value: Pasted, runs: SpotRuns?) -> CommandAPI.Work {
        CommandAnswer.work { [mac] in
            let clipboard = try Mac.part(mac, "clipboard")
            let seen = await runs?.copySeen()
            let loan = try clipboard.lend(value, marked: [ClipboardContents.transientType])
            do {
                try clipboard.paste()
                if clipboard.pastePause > .zero { try? await Task.sleep(for: clipboard.pastePause) }
            } catch {
                await end(loan, of: clipboard, seen: seen, runs: runs)
                throw error
            }
            await end(loan, of: clipboard, seen: seen, runs: runs)
            return ""
        }
    }
}
