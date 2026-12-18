import Foundation

public struct ReviewSpot: Equatable, Sendable {
    public static let id = "openspot/install"
    static let textLimit = 256_000

    public let shared: SpotPackage
    public let name: String
    public let symbol: String
    public let description: String?
    public let folder: URL?
    public let subtitle: String
    public let trust: String
    public let canDo: [String]
    public let uses: [SpotUse]
    public let lines: [ReviewLine]
    public let level: SpotLevel
    public let whatItCanDo: SpotCanDo
    public let warnings: [ReviewSentence]
    private let text: String

    public init(spot: SpotPackage, scan: ScanResult? = nil, folder: URL?, core: URL? = nil, lacksTools: Bool = false, chains: KnownChains? = nil) throws {
        if let clash = folder.flatMap(spot.clash(in:)) { throw SpotError.fault(clash) }
        let proof = try spot.proof == nil ? nil : spot.checkedProof(by: chains)
        let scan = try scan ?? Self.scan(of: spot)
        let spots = scan.files.flatMap(\.spots)
        let primary = spot.files.lazy.compactMap { file in spots.first { $0.url.path.hasSuffix("/\(file.path)") } }.first
        guard let primary else { throw SpotError.fault("This file holds no spot.") }
        let ran = Self.selfRuns(in: scan)
        let runs = ran.map(\.line)
        self.shared = spot
        name = primary.name
        symbol = primary.symbol
        description = primary.subtitle
        self.folder = folder
        let programs = spot.files.filter { ($0.isExecutable || (lacksTools && ViewLibrary.isLibrary($0.path))) && !Self.canShow($0) }.map(\.path)
        let quiet = Self.quiet
        let release = Self.release(proof, over: spot.roots.first.flatMap { root in folder.flatMap { SpotProof(installedIn: $0.appendingPathComponent(root)) } })
        subtitle = release.isOtherAccount ? Self.otherKeySubtitle
            : !programs.isEmpty ? "Holds a program that you cannot read" : primary.subtitle ?? (runs.isEmpty ? quiet : "Runs by itself")
        let uses = SpotUse.allCases.filter { use in scan.scripts.contains { $0.uses.contains(use) } }
        self.uses = uses
        let present = folder.map { folder in spot.files.map { ($0.path, folder.appendingPathComponent($0.path)) }.filter { FileManager.default.fileExists(atPath: $0.1.path) } } ?? []
        let manifests = present.compactMap { path, url in (try? Manifest(beside: url).script(path)).map { (path, $0) } }
        let replaced = folder.map(spot.replaced(in:)) ?? []
        let installed = Set(manifests.flatMap { path, manifest in (try? SpotUse.set(manifest.uses, of: path)) ?? [] })
        let installedHosts = Set(manifests.flatMap { $0.1.authorizedHosts.keys })
        let authorizedHosts = scan.scripts.reduce(into: [AuthorizedHost: String]()) { all, script in all.merge(script.authorizedHosts) { kept, _ in kept } }
        let hosts = authorizedHosts.keys.sorted()
        let isUnchecked = lacksTools && !spot.needsCompile
        let reach = SpotReach(joining: scan.scripts.map { SpotReach(spot: $0, drawsUnchecked: isUnchecked) })
        level = reach.level
        let listed = scan.scripts.compactMap { $0.listed[.network] }
        let sites = listed.isEmpty ? nil : listed.reduce(into: [String: String]()) { all, own in all.merge(own) { kept, _ in kept } }
        let installedSites = Set(manifests.flatMap { ($0.1.listed[.network] ?? [:]).keys })
        let installedRemoteHosts = Set(manifests.compactMap { $0.1.remoteSpot?.host })
        let remoteSpots = scan.scripts.compactMap(\.remoteSpot)
        let added = replaced.isEmpty ? [] : uses.filter { !installed.contains($0) }.map(\.rawValue) + hosts.filter { !installedHosts.contains($0) }.map(\.addition) + (sites ?? [:]).keys.sorted().filter { !installedSites.contains($0) }.map { "sends to \($0)" } + remoteSpots.filter { !installedRemoteHosts.contains($0.host) }.map { "runs on \($0.host)" }
        let found = Self.canAlso(spot, uses: Set(uses), id: primary.id)
        let marked = found.map(\.line)
        let canAlso = marked.map { $0.replacingOccurrences(of: "`", with: "") }
        let bindings = Self.bindings(in: scan, folder: folder, core: core)
        let readme = spot.readme
        let rows = spot.sampleText.map { Frame(text: $0, kinds: primary.kinds).items.map(\.title) } ?? []
        canDo = canAlso.map { "Can also: \($0)" } + remoteSpots.map(\.deed) + hosts.map(\.deed) + (sites ?? [:]).keys.sorted().map { "Sends to \($0)" } + reach.folders.map { "Reads and changes \(($0 as NSString).abbreviatingWithTildeInPath)" } + runs.map { "Runs by itself: \($0)" } + bindings.map { "Binds \($0.binding.line)" }
        trust = [
            Self.section(Self.serverTitle, remoteSpots.map(\.host)),
            Self.section("Uses", uses.isEmpty ? [] : [uses.map(\.rawValue).joined(separator: ", ")]),
            Self.section(Self.authorizesTitle, hosts.map(\.text)),
            Self.section("Binds", bindings.map(\.shown)),
            Self.section("Can also", canAlso),
            Self.section("Runs by itself", runs)
        ].compactMap { $0 }.joined()
        let needs = lacksTools && spot.needsCompile ? ["The Command Line Tools, to build its views. Run `xcode-select --install`."] : []
        let switches = MacAccess.allCases.filter { access in scan.scripts.contains { $0.needs.contains { $0.access == access } } }
        let drawing = scan.scripts.allSatisfy(\.views.isEmpty) ? [] : [isUnchecked ? "Its own view, which Openspot can't check" : "Its own view, checked to draw and do nothing else"]
        let asks = switches.isEmpty ? [] : [MacAccess.names(switches)]
        lines = [
            ReviewLine(title: ReviewLine.needsTitle, words: needs),
            ReviewLine(title: Self.serverTitle, words: remoteSpots.map(\.host)),
            ReviewLine(title: ReviewLine.usesTitle, words: [uses.isEmpty ? (canAlso.isEmpty ? "No Mac features" : "None declared") : uses.map(\.rawValue).joined(separator: ", ")]),
            ReviewLine(title: ReviewLine.asksTitle, words: asks),
            ReviewLine(title: Self.sendsTitle, words: (sites ?? [:]).keys.sorted()),
            ReviewLine(title: Self.authorizesTitle, words: hosts.map(\.text)),
            ReviewLine(title: Self.drawsTitle, words: drawing),
            ReviewLine(title: Self.runsTitle, words: runs.isEmpty ? [quiet] : runs),
            ReviewLine(title: "Can also", words: marked),
            ReviewLine(title: "Binds", words: bindings.map(\.shown)),
            ReviewLine(title: ReviewLine.filesTitle, words: spot.files.map(\.path)),
            ReviewLine(title: Self.levelTitle, words: [reach.level.title])
        ].filter { !$0.words.isEmpty }
        let reasons = scan.scripts.reduce(into: [SpotUse: String]()) { all, script in all.merge(script.reasons) { kept, _ in kept } }
        warnings = uses.filter { $0 == .fullAccess }.map { ReviewSentence(use: $0, reason: reasons[$0]) } + ran.compactMap(\.warning)
        let isFull = uses.contains(.fullAccess) || reach.isFull
        let shown = isFull ? [] : Self.folders(reach.folders) + uses.filter { $0.row == .reads }.map { ReviewSentence(use: $0, reason: reasons[$0]) }
        let reached = isFull ? [] : remoteSpots.map { ReviewSentence(symbol: "server.rack", words: $0.host, detail: "Runs this spot, and gets what you give it.", row: .sends) }
            + uses.filter { $0.row == .sends }.flatMap { use in
                use == .network && sites != nil
                    ? (sites ?? [:]).sorted { $0.key < $1.key }.map { ReviewSentence(symbol: "network", words: $0.key, detail: $0.value.isEmpty ? nil : $0.value, row: .sends) }
                    : [ReviewSentence(use: use, reason: reasons[use])]
            }
            + hosts.map { ReviewSentence(symbol: "person.badge.key", words: "\($0.text), signed in as you", detail: authorizedHosts[$0].flatMap { $0.isEmpty ? nil : $0 }, row: .sends) }
        let everything = isFull ? [
            ReviewSentence(symbol: SpotLevel.fullAccess.symbol, words: "Everything you can", detail: reasons[.fullAccess].flatMap { $0.isEmpty ? nil : $0 }, row: .reads),
            ReviewSentence(symbol: SpotLevel.fullAccess.symbol, words: "Anywhere", row: .sends),
        ] : []
        let running = ran.isEmpty ? [ReviewSentence(symbol: "hand.tap", words: quiet, row: .runs)] : ran.map { ReviewSentence(symbol: "clock.arrow.circlepath", words: $0.sentence, row: .runs) }
        let also = uses.filter { $0.row == .also && $0 != .fullAccess }.map { ReviewSentence(use: $0, reason: reasons[$0]) }
            + (needs.isEmpty ? [] : [ReviewSentence(symbol: "shippingbox", words: "Needs the Command Line Tools to build its views")])
            + (drawing.isEmpty || !isUnchecked || isFull ? [] : [ReviewSentence(symbol: "paintbrush", words: "Draws its own view, which Openspot can't check")])
            + bindings.map { ReviewSentence(symbol: "link", words: "Calls the spot \($0.binding.spot)" + ($0.isMissing ? Self.missing : "")) }
        let findings = found.filter { $0.isShown(with: Set(uses)) }.map { ReviewSentence(symbol: $0.symbol, words: $0.sentence, row: $0.row) }
        whatItCanDo = SpotCanDo(everything + shown + reached + running + also + findings)
        text = [
            ([primary.name, reach.line] + release.lines + (added.isEmpty ? [] : ["This version adds: \(added.joined(separator: ", "))"])).joined(separator: "\n") + "\n\n",
            programs.isEmpty ? nil : Self.section(
                "Program that Openspot cannot show",
                programs + ["It can do all that you can. Add it only if you trust the sender."]
                    + (programs.contains(where: SpotFiles(package: spot).isBuilt) ? ["The source beside it may not match the program."] : [])
            ),
            Self.section("Needs", needs),
            Self.section(Self.serverTitle, remoteSpots.map(\.host)),
            uses.isEmpty ? "Uses nothing\n\n" : Self.section("Uses", [uses.map(\.rawValue).joined(separator: ", ")]),
            Self.section(ReviewLine.asksTitle, asks),
            Self.section(Self.authorizesTitle, hosts.map(\.text)),
            Self.section(Self.drawsTitle, drawing),
            Self.section("Binds", bindings.map(\.shown)),
            Self.section("Can also", canAlso),
            runs.isEmpty ? "\(quiet)\n\n" : Self.section("Runs by itself", runs),
            Self.section("Replaces, and moves the old file to the Trash", replaced),
            Self.section("Changes what other spots call", folder.map { BoundChange.lines(of: scan.scripts, in: $0) } ?? []),
            Self.section("Will not load", scan.refused.map { "\($0.file): \($0.reason)" }),
            readme.map { "\(Readme.review($0))\n\n" },
            Self.section("Preview", rows)
        ].compactMap { $0 }.joined() + spot.files.map(Self.shown).joined(separator: "\n")
    }

    public var summary: String {
        "\(name)\n\n\(trust)" + (Self.section("Files", shared.files.map(\.path)) ?? "")
    }

    public var spot: Spot {
        Spot(id: Self.id, name: name, url: folder ?? FileManager.default.temporaryDirectory, kind: .list, symbol: symbol, subtitle: subtitle, triggers: .sheet, order: .max, host: .review(self), growsFromField: true)
    }

    public func answer(_ arguments: [String]) throws -> String {
        switch arguments.first {
        case "show":
            return sheet
        default:
            throw SpotError.failed(1, "This sheet cannot do that.")
        }
    }

    private var sheet: String {
        let root = RootKey.block([.init(key: "class", value: "gap-section")]).text
        return [root, reviewPart.text].joined(separator: "\n")
    }

    private var reviewPart: TextBlock {
        TextBlock(fields: [
            .init(key: "field", value: "review"),
            .init(key: "variant", value: "multiline"),
            .init(key: "class", value: "grow"),
            .init(key: "readonly", value: "true"),
            .init(key: "value", value: text)
        ])
    }

    private static func scan(of spot: SpotPackage) throws -> ScanResult {
        let place = FileManager.default.temporaryDirectory.appendingPathComponent("openspot-review-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: place) }
        try spot.add(to: place)
        return try SpotsFolder(url: place).scan()
    }

    static let sendsTitle = "Sends to"
    static let levelTitle = "Level"
    static let authorizesTitle = "Authorizes as you to"

    private static let drawsTitle = "Draws"

    static let serverTitle = "Runs on"

    static let otherKeySubtitle = "Signed by another account"

    static let quiet = "Runs only when you use it"
    private static let missing = ", which is not installed"
    private static let inUse = "keeps running while it is in use"
    static let runsTitle = "Runs by itself"

    private static func release(_ proof: SpotProof?, over installed: SpotProof?) -> (lines: [String], isOtherAccount: Bool) {
        guard let proof else { return ([], false) }
        let lines = proof.authors().enumerated().map { index, author in
            "\(index == 0 ? "Signed by" : author.isForkSource ? "Forked from" : "Also signed by") \(author.name) · \(author.signed)"
        }
        guard let mine = installed?.last else { return (lines, false) }
        let isOtherAccount = mine.account != proof.last.account
        switch proof.relation(to: mine.id, of: mine.account) {
        case .next: return (lines, false)
        case .fork: return (lines + ["Another account signed this version than the one you have. Add it only if you trust the sender."], true)
        case .unrelated: return (lines + ["This version does not follow the one you have. Add it only if you trust the sender."], isOtherAccount)
        }
    }

    private static func selfRuns(in scan: ScanResult) -> [(line: String, sentence: String, warning: ReviewSentence?)] {
        let runs: [(name: String, moments: [String])] = scan.scripts.compactMap { script in
            var moments: [String] = switch script.mode {
            case .stay: [script.showsAtLaunch ? "keeps running while Openspot runs" : inUse]
            case .once, .inline, .remoteSpot: []
            }
            for event in script.triggers.events where SpotEvent.named(event).map({ $0.words != nil }) ?? true {
                if event == EventName.appLaunch, script.mode == .stay, script.showsAtLaunch { continue }
                moments.append(SpotEvent.named(event)?.words ?? "on \(event)")
            }
            moments += script.triggers.aloneEvents.map { SpotEvent.named($0)?.words ?? "on \($0)" }
            if let every = script.triggers.every { moments.append("every \(every) seconds") }
            return moments.isEmpty ? nil : (script.name, moments)
        }
        return runs.map { run in
            let said = run.moments.joined(separator: ", ")
            let sentence = said.hasPrefix("keeps") ? said : "runs by itself \(said)"
            let alone = run.moments.filter { !$0.hasPrefix("keeps") }.joined(separator: ", ")
            let words = alone.isEmpty ? said : "runs by itself"
            let warning = run.moments == [inUse] ? nil : ReviewSentence(
                symbol: "clock.arrow.circlepath", words: runs.count > 1 ? "\(run.name) \(words)" : words.prefix(1).uppercased() + words.dropFirst(),
                detail: alone.isEmpty ? nil : alone.prefix(1).uppercased() + alone.dropFirst()
            )
            return runs.count > 1
                ? ("\(run.name): \(said)", "\(run.name) \(sentence)", warning)
                : (said.prefix(1).uppercased() + said.dropFirst(), sentence.prefix(1).uppercased() + sentence.dropFirst(), warning)
        }
    }

    private static func bindings(in scan: ScanResult, folder: URL?, core: URL?) -> [(binding: Manifest.Binding, shown: String, isMissing: Bool)] {
        let own = Set(scan.scripts.map(\.id))
        var seen: [Manifest.Binding] = []
        for binding in scan.scripts.flatMap(\.bindings) where !seen.contains(binding) { seen.append(binding) }
        return seen.map { binding in
            let isMissing = folder != nil && !own.contains(binding.spot) && ![folder, core].compactMap { $0 }.contains { SpotID(binding.spot).file(in: $0) != nil }
            return (binding, binding.line + (isMissing ? missing : ""), isMissing)
        }
    }

    private static let removal = try! NSRegularExpression(pattern: #"(?<![\w./-])rm(?![\w-])([^;&|')\n]*)"#)
    private static let assignment = try! NSRegularExpression(pattern: #"(?<![\w$])(\w+)=("[^"]*"|'[^']*'|[^\s;]*)"#)
    private static let reference = try! NSRegularExpression(pattern: #"^\$(?:\{(\w+)(?::[^}]*)?\}|(\w+))([/.].*)?$"#)

    private static func removesOnlyOwnData(_ text: String, inFolder: Bool) -> Bool {
        func groups(of match: NSTextCheckingResult) -> [String] {
            (1..<match.numberOfRanges).map { Range(match.range(at: $0), in: text).map { String(text[$0]) } ?? "" }
        }
        let whole = NSRange(text.startIndex..., in: text)
        var values: [String: [String]] = [:]
        for match in assignment.matches(in: text, range: whole) {
            let found = groups(of: match)
            values[found[0], default: []].append(found[1])
        }
        var own: Set<String> = ["OPENSPOT_DATA"]
        func isOwn(_ word: String, also: String? = nil) -> Bool {
            let plain = word.replacingOccurrences(of: "\"", with: "")
            if plain.hasPrefix("$(mktemp") { return true }
            if inFolder, !plain.contains(".."), !"/~$".contains(plain.first ?? "/") { return true }
            guard !plain.contains(".."), let match = reference.firstMatch(in: plain, range: NSRange(plain.startIndex..., in: plain)) else { return false }
            let name = [1, 2].compactMap { Range(match.range(at: $0), in: plain).map { String(plain[$0]) } }.first
            return name.map { own.contains($0) || $0 == also } ?? false
        }
        var grew = true
        while grew {
            let added = values.filter { name, words in !own.contains(name) && words.allSatisfy { isOwn($0, also: name) } }.map(\.key)
            own.formUnion(added)
            grew = !added.isEmpty
        }
        return removal.matches(in: text, range: whole).allSatisfy { match in
            let words = groups(of: match)[0].split(whereSeparator: \.isWhitespace).map(String.init)
                .filter { !$0.hasPrefix("-") && $0.range(of: #"^\d*[<>]"#, options: .regularExpression) == nil }
            return !words.isEmpty && words.allSatisfy { isOwn($0) }
        }
    }

    private static func canAlso(_ spot: SpotPackage, uses: Set<SpotUse>, id: String) -> [CodeFind] {
        let shipped = spot.files.filter(\.runs)
        let texts = shipped.compactMap(\.text)
        func has(_ pattern: String) -> Bool {
            let found = try? NSRegularExpression(pattern: pattern)
            return texts.contains { found?.firstMatch(in: $0, range: NSRange($0.startIndex..., in: $0)) != nil }
        }
        func found(_ tools: [String]) -> [String] {
            tools.filter { tool in
                let word = try? NSRegularExpression(pattern: "(?<![\\w./-])\(tool)(?![\\w-])")
                return texts.contains { word?.firstMatch(in: $0, range: NSRange($0.startIndex..., in: $0)) != nil }
            }
        }
        var lines: [CodeFind] = []
        let network = found(["curl", "wget", "nc"])
        if !network.isEmpty, !uses.contains(.network) { lines.append(CodeFind(line: "Reach the network with \(listed(network.map { "`\($0)`" }))", sentence: "Any site", symbol: "network", row: .sends)) }
        if !found(["rm"]).isEmpty {
            let own = shipped.allSatisfy { file in file.text.map { removesOnlyOwnData($0, inFolder: file.path.hasSuffix("/\(Manifest.fileName)")) } ?? true }
            lines.append(own ? CodeFind(line: "Delete only its own files with `rm`", sentence: "Deletes only its own files", symbol: "trash", isQuiet: true) : CodeFind(line: "Delete files with `rm`", sentence: "Deletes files", symbol: "trash"))
        }
        if !found(["screencapture"]).isEmpty { lines.append(CodeFind(line: "Take screenshots with `screencapture` in place of `openspot screen`", sentence: "Your screen", symbol: "camera.viewfinder", coveredBy: .screen, row: .reads)) }
        if !found(["pbcopy"]).isEmpty { lines.append(CodeFind(line: "Copy with `pbcopy` in place of `openspot clipboard`", sentence: "Fills your clipboard", symbol: "doc.on.clipboard", coveredBy: .clipboard)) }
        if !found(["pbpaste"]).isEmpty { lines.append(CodeFind(line: "Read the clipboard with `pbpaste` in place of `openspot clipboard`", sentence: "Your clipboard", symbol: "doc.on.clipboard", coveredBy: .clipboardRead, row: .reads)) }
        if has(#"\bAV(AudioEngine|AudioRecorder|CaptureDevice|CaptureSession)\b"#) { lines.append(CodeFind(line: "Record from the microphone or camera", sentence: "The microphone or camera", symbol: "mic", row: .reads)) }
        if has(#"\bProcess\(\)|\bNSTask\b|\bposix_spawn\b"#) { lines.append(CodeFind(line: "Start other programs", sentence: "Starts other programs", symbol: "terminal")) }
        if !found(["osascript"]).isEmpty { lines.append(CodeFind(line: "Control other apps with `osascript`", sentence: "Controls your other apps", symbol: "applescript")) }
        for arguments in texts.flatMap(WrittenCalls.calls) {
            guard let needed = SpotUseCall(arguments: arguments, of: id), !uses.contains(needed.use) else { continue }
            let line = "Call `openspot \(arguments.prefix(2).joined(separator: " "))` without `\(needed.use.rawValue)` in the uses of its `spot.toml`"
            if !lines.contains(where: { $0.line == line }) { lines.append(CodeFind(line: line, sentence: "\(needed.use.deed) without saying so", symbol: "exclamationmark.triangle", isUndeclared: true)) }
        }
        return lines
    }

    private static func folders(_ folders: [String]) -> [ReviewSentence] {
        let shown = folders.map { $0 == Sandbox.anywhere ? "Your home folder" : ($0 as NSString).abbreviatingWithTildeInPath }
        guard shown.count > SpotCanDo.foldersShown else { return shown.map { ReviewSentence(symbol: "folder", words: $0, row: .reads) } }
        let named = shown.prefix(SpotCanDo.foldersShown) + ["and \(shown.count - SpotCanDo.foldersShown) more"]
        return [ReviewSentence(symbol: "folder", words: "\(shown.count) folders", detail: named.joined(separator: "\n"), row: .reads)]
    }

    private static func listed(_ words: [String]) -> String {
        words.count < 2 ? words.joined() : "\(words.dropLast().joined(separator: ", ")) and \(words.last ?? "")"
    }

    private static func section(_ title: String, _ lines: [String]) -> String? {
        lines.isEmpty ? nil : "\(title)\n\(lines.joined(separator: "\n"))\n\n"
    }

    private static func canShow(_ file: SpotPackage.File) -> Bool {
        file.text != nil && file.contents.count <= textLimit
    }

    private static func shown(_ file: SpotPackage.File) -> String {
        if canShow(file), let text = file.text { return "\(file.path)\n\(text)" }
        let reason = file.text == nil ? "Not text, so Openspot cannot show it." : "Too long to show."
        return "\(file.path)\n\(reason) \(file.contents.count) bytes.\n"
    }
}
