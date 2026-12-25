import Foundation

public struct SpotCheck: Sendable {
    public let folder: SpotsFolder
    public let timeout: TimeInterval
    public let views: ViewLibrary
    let callers: SpotCallers?
    let only: String?
    let environment: [String: String]

    public init(folder: SpotsFolder, timeout: TimeInterval = 10, views: ViewLibrary = .standard(), environment: [String: String] = ProcessInfo.processInfo.environment) {
        self.init(folder: folder, timeout: timeout, views: views, callers: nil, environment: environment)
    }

    init(folder: SpotsFolder, timeout: TimeInterval = 10, views: ViewLibrary = .standard(), only: String? = nil, callers: SpotCallers?, environment: [String: String] = ProcessInfo.processInfo.environment) {
        self.environment = environment
        self.folder = folder
        self.timeout = timeout
        self.views = views
        self.callers = callers
        self.only = only
    }

    public struct Finding: Equatable, Sendable, PrintedRecord {
        public let spot: String?
        public let file: String?
        public let fault: String

        public init(spot: String?, file: String?, fault: String) {
            self.spot = spot
            self.file = file
            self.fault = fault
        }

        public var line: String {
            spot.map { "\($0): \(fault)" } ?? fault
        }

        var blocks: [[(String, String?)]] {
            [[("fault", fault), ("spot", spot), ("file", file)]]
        }
    }

    public func faults() async -> [String] {
        await findings().map(\.line)
    }

    public func findings() async -> [Finding] {
        var built: [Finding] = []
        for build in folder.readBuilds() where (only == nil || build.folder.lastPathComponent == only) && build.isDue() {
            do {
                try await build.run()
            } catch {
                built.append(Finding(spot: build.id, file: build.folder.path, fault: Self.reason(error)))
            }
        }
        let scan: ScanResult
        do {
            scan = try scanned()
        } catch {
            return [Finding(spot: nil, file: folder.url.path, fault: "Cannot read \(folder.url.path).")]
        }
        var findings = built + scan.refused.map { Finding(spot: $0.file, file: SpotID($0.file).file(in: folder.url)?.path, fault: $0.reason) }
        if let only, scan.scripts.isEmpty, findings.isEmpty {
            let fault = "Openspot found no program to run in \(only). Name it as main in its \(Manifest.fileName), and make it executable with `chmod +x`."
            return [Finding(spot: SpotID(path: only).name, file: folder.url.appendingPathComponent(only).path, fault: fault)]
        }
        for script in scan.scripts {
            let manifest = Manifest(beside: script.url)
            if let fault = MachProgram.fault(of: script.url, name: manifest.title ?? script.id, manifest: manifest) {
                findings.append(Finding(spot: script.id, file: script.url.path, fault: fault))
            }
        }
        let viewed = scan.scripts.flatMap { script in script.views.values.sorted().map { (spot: script.id, view: $0) } }
        async let viewFaults = Self.each(viewed) { [views] pair -> String? in
            do {
                _ = try await views.library(of: URL(fileURLWithPath: pair.view))
                return nil
            } catch {
                return Self.reason(error)
            }
        }
        let libraries = await viewFaults
        guard !Task.isCancelled else { return findings }
        let runs = await SpotRuns(environment: environment, callers: callers ?? SpotCallers())
        for script in scan.scripts where script.hasSheet && script.mode != .remoteSpot {
            guard !Task.isCancelled else { return findings }
            func found(_ fault: String) -> Finding { Finding(spot: script.id, file: script.url.path, fault: fault) }
            do {
                let text = try await runs.answer(of: script, ScriptEntry.show.name, limit: timeout)
                let check = FrameCheck(text: text, kinds: script.kinds, isApp: script.isBuiltIn)
                let output = check.output
                _ = try script.state(of: output)
                if script.triggers.every != nil, MetricValue(output: output) == nil { throw SpotError.badMetric }
                findings += output.errors.map { found("cannot read the item \($0)") }
                findings += Self.brokenBlocks(in: text, kinds: script.kinds).map(found)
                findings += check.partFaults.map(found)
                findings += Self.wordFaults(of: text, in: script).map(found)
            } catch {
                findings.append(found(Self.reason(error)))
            }
        }
        var sampled = Set<URL>()
        for script in scan.scripts where sampled.insert(script.folder).inserted {
            for old in SpotSample.oldNames.map(script.folder.appendingPathComponent) where FileManager.default.fileExists(atPath: old.path) {
                let fault = "the Store shows no \(old.lastPathComponent). Move it into samples/ as a .frame named by its order and what it shows, such as samples/1-full.frame"
                findings.append(Finding(spot: script.id, file: old.path, fault: fault))
            }
            for file in SpotSample.files(in: script.folder) {
                guard let text = try? String(contentsOf: file, encoding: .utf8) else { continue }
                findings += Self.sampleFaults(of: text, named: file.lastPathComponent, in: script).map { Finding(spot: script.id, file: file.path, fault: $0) }
            }
        }
        for script in scan.scripts {
            findings += Self.readPictureFaults(of: script)
        }
        for script in scan.scripts {
            for key in script.unknownKeys {
                findings.append(Finding(spot: script.id, file: script.url.path, fault: "\(script.name) has an unknown key in its \(Manifest.fileName): \(key)"))
            }
            for key in script.localKeys {
                findings.append(Finding(spot: script.id, file: script.url.path, fault: "\(script.name) runs on a server, so its \(Manifest.fileName) takes no \(key). Remove it"))
            }
            if SpotReach(spot: script).isUnlisted {
                findings.append(Finding(spot: script.id, file: script.url.path, fault: "\(script.name) reads your things and can reach any site. Name each site it sends to in [uses.network] of its \(Manifest.fileName), or let it read nothing."))
            }
        }
        for script in scan.scripts {
            for command in script.commands where FrameCheck.calls.contains(command.id) {
                findings.append(Finding(spot: script.id, file: script.url.path, fault: "a command cannot be called \(command.id), since Openspot calls the spot with \(command.id)"))
            }
        }
        for script in scan.scripts where !script.isBuiltIn {
            let uses = (try? Manifest(beside: script.url).script(script.url))?.uses ?? UseReasons()
            for use in SpotUse.allCases where SpotUse.appOnly.contains(use) && uses.contains(use) {
                let fault = "\(script.name) has \(use.rawValue) in its uses, which only a spot of Openspot takes. Remove it"
                findings.append(Finding(spot: script.id, file: script.url.path, fault: fault))
            }
        }
        let shared = Dictionary(grouping: scan.scripts, by: \.folder).filter { $0.value.count == 1 }.keys
        for script in scan.scripts {
            let isAlone = shared.contains(script.folder)
            findings += Self.useFaults(of: script, files: isAlone ? Self.files(in: script.folder) : [script.url])
            findings += Self.sandboxFaults(of: script, files: isAlone ? Self.files(in: script.folder, endingIn: ["js", "sh", "swift"]) : [script.url])
        }
        for script in scan.scripts {
            for (kind, view) in script.views.sorted(by: { $0.key < $1.key }) where BlockKind.words.contains(kind) {
                let fault = "the view \(URL(fileURLWithPath: view).lastPathComponent) has the name of the kind \(kind), so a \(kind) block never reaches it. Rename the file"
                findings.append(Finding(spot: script.id, file: view, fault: fault))
            }
        }
        for (pair, fault) in zip(viewed, libraries) {
            guard let fault = fault ?? nil else { continue }
            findings.append(Finding(spot: pair.spot, file: pair.view, fault: fault))
        }
        return findings
    }

    func readScripts() -> [Spot] {
        ((try? scanned())?.scripts ?? [])
    }

    private func scanned() throws -> ScanResult {
        let scan = try folder.scan()
        guard let only else { return scan }
        let name = SpotID(path: only).name
        return ScanResult(
            files: scan.files.map { file in SpotFile(id: file.id, spots: file.spots.filter { $0.folder.lastPathComponent == only }) },
            refused: scan.refused.filter { SpotID($0.file).name == name || $0.file == only }
        )
    }

    public func notes() throws -> [String] {
        try scanned().scripts.filter { !$0.isBuiltIn }.sorted { $0.id < $1.id }.flatMap { script in
            script.manifestNotes.map { "\(script.id): \($0)" } + [Self.wayNote(of: script)].compactMap { $0 }
        }
    }

    private static func wayNote(of script: Spot) -> String? {
        let ways = [
            script.url.pathExtension == "js" ? "JavaScript" : nil,
            script.url.pathExtension == "swift" ? "Swift" : nil,
            script.views.isEmpty ? nil : "its own view",
            script.mode.stays ? "stay = true" : nil
        ].compactMap { $0 }
        guard !ways.isEmpty else { return nil }
        return "\(script.id): it takes \(ways.dropLast().joined(separator: ", "))\(ways.count > 1 ? " and " : "")\(ways.last ?? ""). Say in your answer why a shell script could not do it."
    }

    private static func each<Item: Sendable, Answer: Sendable>(_ items: [Item], _ work: @escaping @Sendable (Item) async -> Answer) async -> [Answer?] {
        await withTaskGroup(of: (Int, Answer).self) { group in
            var answers = [Answer?](repeating: nil, count: items.count)
            let width = max(1, ProcessInfo.processInfo.activeProcessorCount)
            var next = 0
            while next < min(width, items.count) {
                let index = next
                group.addTask { (index, await work(items[index])) }
                next += 1
            }
            while let (index, answer) = await group.next() {
                answers[index] = answer
                guard next < items.count, !Task.isCancelled else { continue }
                let added = next
                group.addTask { (added, await work(items[added])) }
                next += 1
            }
            return answers
        }
    }

    static func sampleFaults(of text: String, named name: String, in script: Spot) -> [String] {
        let check = FrameCheck(text: text, kinds: script.kinds, isApp: script.isBuiltIn)
        let faults = (Self.brokenBlocks(in: text, kinds: script.kinds) + check.partFaults.filter { $0.contains("has an unknown key") }).map { "the sample \(name): \($0)" }
        let drawsNothing = SpotSample(id: name, title: "", text: text, frame: check.output).sizes.isEmpty
        return (drawsNothing ? ["the sample \(name) draws no card and no sheet. Give it the blocks that the spot prints"] : []) + faults
    }

    private static func readPictureFaults(of script: Spot) -> [Finding] {
        script.settings.flatMap { setting -> [Finding] in
            guard let pictures = setting.parameter.pictures else { return [] }
            let folder = script.folder.appendingPathComponent(pictures, isDirectory: true)
            return setting.options.compactMap { option in
                let file = Manifest.Parameter.picture(of: option, in: folder)
                guard !FileManager.default.fileExists(atPath: file.path) else { return nil }
                return Finding(spot: script.id, file: file.path, fault: "\(script.name) has no picture of \(option), an option of its setting \(setting.id). Add \(pictures)/\(file.lastPathComponent)")
            }
        }
    }

    static func wordFaults(of text: String, in script: Spot) -> [String] {
        let declared = Set(script.actions.map(\.id)).union([ScriptEntry.press.name])
        let sending = Set(script.views.filter { (try? String(contentsOfFile: $0.value, encoding: .utf8))?.contains("spot.send(") == true }.keys)
        let blocks = TextBlock.blocks(in: text)
        let isForm = Frame(text: text).isForm
        return blocks.compactMap { block in
            guard let head = block.fields.first else { return nil }
            let changes = BlockKind.of(block, in: BlockKind.all) == .field && !isForm && block.value(BlockKind.variantKey) != "search" && block.flag("readonly") != true
            let presses = head.key == BlockKind.button.word || changes
            let sends = sending.contains(head.key)
            guard let word = PeekAct(block: block).map({ $0.word }) ?? (presses || sends ? head.value : nil), !declared.contains(word) else { return nil }
            return "the \(head.key) \(head.value) runs \(word), which \(script.id) does not declare. Add [actions.\(word)] to its \(Manifest.fileName)"
        }
    }

    public static func json(_ findings: [Finding]) -> String {
        (try? PrintForm.json(findings)) ?? "[]\n"
    }

    static func brokenBlocks(in text: String, kinds: [BlockKind] = BlockKind.all) -> [String] {
        let fix = "as a value with a new line prints. Print each value from data with openspot_kv, openspot_item or esc"
        let lists: Set<String> = ["value", "hides", "color", "keywords", TextBlock.addKey, PeekAct.key]
        var faults: [String] = []
        let blocks = text.components(separatedBy: "\n").split { $0.isEmpty || $0 == SheetFrames.mark }
        let views = Set(kinds.filter { $0.source != nil }.map(\.word))
        for block in blocks {
            let name = block.first ?? ""
            let isView = views.contains(name.split(separator: "=", maxSplits: 1).first.map(String.init) ?? "")
            if block.contains(where: { !$0.contains("=") }) { faults.append("the block \(name) has a line with no =, \(fix)") }
            var seen: Set<String> = []
            var told: Set<String> = []
            for line in block {
                guard let key = line.split(separator: "=", maxSplits: 1).first.map(String.init) else { continue }
                guard isView ? ViewNode.commonKeys.contains(key) : !lists.contains(key) else { continue }
                if !seen.insert(key).inserted, told.insert(key).inserted { faults.append("the block \(name) has \(key) twice, \(fix)") }
            }
        }
        return faults
    }

    private static func reason(_ error: Error) -> String {
        (error as? SpotError)?.reason ?? String(describing: error)
    }
}
