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
    public let uses: [SpotUse]
    public let lines: [ReviewLine]
    public let level: SpotLevel
    public let sentence: String
    public let canDo: SpotCanDo
    public let warnings: [CanDoFact]
    private let text: String

    public init(spot: SpotPackage, scan: ScanResult? = nil, folder: URL?, core: URL? = nil, lacksTools: Bool = false, chains: KnownChains? = nil) throws {
        if let clash = folder.flatMap(spot.clash(in:)) { throw SpotError.fault(clash) }
        let proof = try spot.proof == nil ? nil : spot.checkedProof(by: chains)
        let scan = try scan ?? Self.scan(of: spot)
        let spots = scan.files.flatMap(\.spots)
        let primary = spot.files.lazy.compactMap { file in spots.first { $0.url.path.hasSuffix("/\(file.path)") } }.first
        guard let primary else { throw SpotError.fault("This file holds no spot.") }
        let ran = SelfRun.all(in: scan)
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
        let uses = SpotUse.allCases.filter { !SpotUse.free.contains($0) }.filter { use in scan.scripts.contains { $0.uses.contains(use) } }
        self.uses = uses
        let present = folder.map { folder in spot.files.map { ($0.path, folder.appendingPathComponent($0.path)) }.filter { FileManager.default.fileExists(atPath: $0.1.path) } } ?? []
        let manifests = present.compactMap { path, url in (try? Manifest(beside: url).script(path)).map { (path, $0) } }
        let replaced = folder.map(spot.replaced(in:)) ?? []
        let installed = Set(manifests.flatMap { path, manifest in (try? manifest.uses.uses(of: path)) ?? [] })
        let installedHosts = Set(manifests.flatMap { $0.1.authorizedHosts.keys })
        let authorizedHosts = scan.scripts.reduce(into: [AuthorizedHost: String]()) { all, script in all.merge(script.authorizedHosts) { kept, _ in kept } }
        let hosts = authorizedHosts.keys.sorted()
        let isUnchecked = lacksTools && !spot.needsCompile
        let reach = SpotReach(joining: scan.scripts.map { SpotReach(spot: $0, drawsUnchecked: isUnchecked) })
        level = reach.level
        sentence = reach.line(runsByItself: !ran.isEmpty)
        let sites = Self.listed(.network, in: scan.scripts)
        let pages = Self.listed(.open, in: scan.scripts)
        let installedSites = Set(manifests.flatMap { ($0.1.listed[.network] ?? [:]).keys })
        let installedPages = Set(manifests.flatMap { ($0.1.listed[.open] ?? [:]).keys })
        let installedRemoteHosts = Set(manifests.compactMap { $0.1.remoteSpot?.host })
        let remoteSpots = scan.scripts.compactMap(\.remoteSpot)
        let added = replaced.isEmpty ? [] : uses.filter { !installed.contains($0) }.map(\.rawValue) + hosts.filter { !installedHosts.contains($0) }.map(\.addition) + (sites ?? [:]).keys.sorted().filter { !installedSites.contains($0) }.map { "sends to \($0)" } + (pages ?? [:]).keys.sorted().filter { !installedPages.contains($0) }.map { "opens pages of \($0)" } + remoteSpots.filter { !installedRemoteHosts.contains($0.host) }.map { "runs on \($0.host)" }
        let found = CodeFind.finds(in: spot, id: primary.id) { call in scan.scripts.contains { $0.grants(call) } }
        let canAlso = found.map { $0.line.replacingOccurrences(of: "`", with: "") }
        let bindings = Self.bindings(in: scan, folder: folder, core: core)
        let readme = spot.readme
        let rows = spot.sampleText.map { Frame(text: $0, kinds: primary.kinds).items.map(\.title) } ?? []
        let needs = lacksTools && spot.needsCompile ? ["The Command Line Tools, to build its views. Run `xcode-select --install`."] : []
        let switches = MacAccess.allCases.filter { access in scan.scripts.contains { $0.needs.contains { $0.access == access } } }
        let drawing = scan.scripts.allSatisfy(\.views.isEmpty) ? [] : [isUnchecked ? "Its own view, which Openspot can't check" : "Its own view, checked to draw and do nothing else"]
        let asks = switches.isEmpty ? [] : [MacAccess.names(switches)]
        lines = [
            ReviewLine(section: .needs, words: needs),
            ReviewLine(section: .runsOn, words: remoteSpots.map(\.host)),
            ReviewLine(section: .uses, words: uses.isEmpty ? [] : [uses.map(\.rawValue).joined(separator: ", ")]),
            ReviewLine(section: .permissions, words: asks),
            ReviewLine(section: .sendsTo, words: Set((sites ?? [:]).keys).union((pages ?? [:]).keys).sorted()),
            ReviewLine(section: .authorizes, words: hosts.map(\.text)),
            ReviewLine(section: .draws, words: drawing),
            ReviewLine(section: .binds, words: bindings.map(\.shown)),
            ReviewLine(section: .canAlso, words: canAlso),
            ReviewLine(section: .runs, words: runs),
            ReviewLine(section: .files, words: spot.files.map(\.path)),
            ReviewLine(section: .level, words: [reach.level.title])
        ].filter { !$0.words.isEmpty }
        trust = Self.sections(of: lines, in: ReviewSection.confirmed)
        let reasons = scan.scripts.reduce(into: [SpotUse: String]()) { all, script in all.merge(script.reasons) { kept, _ in kept } }
        warnings = uses.filter { $0 == .fullAccess }.map { CanDoFact(use: $0, reason: reasons[$0]) }
            + (level == .sharesYourData ? [CanDoFact("shares", symbol: level.symbol, words: level.title, detail: sentence)] : []) + ran.compactMap(\.warning)
        let isFull = uses.contains(.fullAccess) || reach.isFull
        let shown = isFull ? [] : Self.folders(reach.folders) + uses.filter { $0.row == .reads && ($0 != .clipboardRead || reach.readUses.contains($0)) }.map { CanDoFact(use: $0, reason: reasons[$0]) }
            + (reach.readsChannels ? [CanDoFact("channels", symbol: "paperplane", words: "Messages of the channels you pick", row: .reads)] : [])
        let reached = isFull ? [] : remoteSpots.map { CanDoFact("remote.\($0.host)", symbol: "server.rack", words: $0.host, detail: "Runs this spot, and gets what you give it.", row: .sends) }
            + uses.filter { $0.row == .sends }.flatMap { use in
                switch use {
                case .network where sites != nil: Self.sites(sites, as: "site", symbol: "network")
                case .open where pages != nil: Self.sites(pages, as: "page", symbol: use.symbol)
                default: [CanDoFact(use: use, reason: reasons[use])]
                }
            }
            + hosts.map { CanDoFact("signed-in.\($0.text)", symbol: "person.badge.key", words: "\($0.text), signed in as you", detail: authorizedHosts[$0].flatMap { $0.isEmpty ? nil : $0 }, row: .sends) }
        let everything = isFull ? [
            CanDoFact("full", symbol: SpotLevel.fullAccess.symbol, words: "Everything you can", detail: reasons[.fullAccess].flatMap { $0.isEmpty ? nil : $0 }, row: .reads),
            CanDoFact("full", symbol: SpotLevel.fullAccess.symbol, words: "Anywhere", row: .sends),
        ] : []
        let running = ran.map { CanDoFact($0.subject, symbol: "clock.arrow.circlepath", words: $0.line, row: .runs) }
        let handed = scan.scripts.filter(\.handsClipboard).map(\.clipboardPress)
        let also = handed.map { CanDoFact("handed.clipboard", symbol: SpotUse.clipboardRead.symbol, words: "Gets your clipboard when you press \($0)", detail: reasons[.clipboardRead]) }
            + uses.filter { $0.row == .also && $0 != .fullAccess }.map { CanDoFact(use: $0, reason: reasons[$0]) }
            + (reach.readsChannels && !isFull ? [CanDoFact("channels.answer", symbol: "arrowshape.turn.up.left", words: "Answers the messages of those channels")] : [])
            + (needs.isEmpty ? [] : [CanDoFact("needs-tools", symbol: "shippingbox", words: "Needs the Command Line Tools to build its views")])
            + (drawing.isEmpty || !isUnchecked || isFull ? [] : [CanDoFact("draws-unchecked", symbol: "paintbrush", words: "Draws its own view, which Openspot can't check")])
            + bindings.map { CanDoFact("binds.\($0.binding.spot)", symbol: "link", words: "Calls the spot \($0.binding.spot)" + ($0.isMissing ? Self.missing : "")) }
        let findings = found.filter { $0.isShown(with: Set(uses)) }.map { CanDoFact("code.\($0.subject)", symbol: $0.symbol, words: $0.sentence, row: $0.row) }
        canDo = SpotCanDo(everything + shown + reached + running + also + findings, besides: uses.map { CanDoFact(use: $0, reason: reasons[$0]) })
        text = [
            ([primary.name, sentence] + release.lines + (added.isEmpty ? [] : ["This version adds: \(added.joined(separator: ", "))"])).joined(separator: "\n") + "\n\n",
            programs.isEmpty ? nil : Self.section(
                "Program that Openspot cannot show",
                programs + ["It can do all that you can. Add it only if you trust the sender."]
                    + (programs.contains(where: SpotFiles(package: spot).isBuilt) ? ["The source beside it may not match the program."] : [])
            ),
            Self.sections(of: lines, in: ReviewSection.reach),
            uses.isEmpty ? "Uses nothing\n\n" : nil,
            Self.sections(of: lines, in: ReviewSection.powers),
            runs.isEmpty ? "\(quiet)\n\n" : nil,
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

    static func scan(of spot: SpotPackage) throws -> ScanResult {
        let place = FileManager.default.temporaryDirectory.appendingPathComponent("openspot-review-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: place) }
        try spot.add(to: place)
        return try SpotsFolder(url: place).scan()
    }

    static let otherKeySubtitle = "Signed by another account"

    static let quiet = "Runs only when you use it"
    private static let missing = ", which is not installed"

    private static func release(_ proof: SpotProof?, over installed: SpotProof?) -> (lines: [String], isOtherAccount: Bool) {
        guard let proof else { return ([], false) }
        let lines = proof.authors().enumerated().map { index, author in
            "\(index == 0 ? "Signed by" : author.isForkSource ? "Forked from" : "Also signed by") \(author.name) · \(author.signed)"
        }
        guard let installed else { return (lines, false) }
        let isOtherAccount = installed.owner.id != proof.owner.id
        switch proof.relation(to: installed.last.id, of: installed.owner.id) {
        case .next: return (lines, false)
        case .fork: return (lines + ["Another account signed this version than the one you have. Add it only if you trust the sender."], true)
        case .unrelated: return (lines + ["This version does not follow the one you have. Add it only if you trust the sender."], isOtherAccount)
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

    private static func listed(_ use: SpotUse, in scripts: [Spot]) -> [String: String]? {
        let listed = scripts.compactMap { $0.listed[use] }
        return listed.isEmpty ? nil : listed.reduce(into: [:]) { all, own in all.merge(own) { kept, _ in kept } }
    }

    private static func sites(_ sites: [String: String]?, as subject: String, symbol: String) -> [CanDoFact] {
        (sites ?? [:]).sorted { $0.key < $1.key }.map { CanDoFact("\(subject).\($0.key)", symbol: symbol, words: $0.key, detail: $0.value.isEmpty ? nil : $0.value, row: .sends) }
    }

    private static func folders(_ folders: [String]) -> [CanDoFact] {
        folders.map { folder in
            let words = SpotReach.words(of: folder)
            return CanDoFact("folder.\(folder)", symbol: SpotCanDo.folder, words: words.prefix(1).uppercased() + words.dropFirst(), row: .reads)
        }
    }

    private static func sections(of lines: [ReviewLine], in sections: [ReviewSection]) -> String {
        lines.filter { sections.contains($0.section) }.compactMap { section($0.title, $0.words) }.joined()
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
