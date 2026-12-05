import Foundation

public struct SpotFile: Equatable, Sendable {
    public static let inlineExtension = "js"
    static let editsSpots = "spots"
    static let draft = "draft"

    public let id: String
    public let spots: [Spot]

    public init(id: String, spots: [Spot]) {
        self.id = id
        self.spots = spots
    }

    public init?(file url: URL, id: String, manifest: Manifest? = nil, isApp: Bool = false) throws {
        if SwiftProgram.isProgram(url) { return nil }
        let manifest = manifest ?? Manifest(beside: url)
        guard Self.runs(url, manifest: manifest) else { return nil }
        if manifest.hasScripts, !isApp, !manifest.isTop(url.lastPathComponent) { return nil }
        try self.init(script: url, manifest: manifest.script(url), id: id, isApp: isApp)
    }

    public init(script url: URL, manifest: Manifest, id: String, isApp: Bool = false) throws {
        let name = manifest.title ?? Self.name(of: url)
        if let version = manifest.protocolVersion {
            guard let number = Double(version), number >= 1 else {
                throw SpotError.fault("\(name) has protocol = \(version). Write the number of the protocol, such as protocol = \(Manifest.protocolMajor).")
            }
            guard Int(number) <= Manifest.protocolMajor else {
                throw SpotError.fault("\(name) is written for protocol \(version), and this Openspot runs protocol \(Manifest.protocolMajor). Update Openspot.")
            }
        }
        if let action = manifest.actions.first(where: { !isApp && $0.appKey == "offers" }) {
            throw SpotError.fault("\(name) has offers = [\"\(action.offers.first ?? "")\"] in \(action.section). A spot offers only offers = [\"\(Manifest.Action.attachments)\"]")
        }
        let unknownKeys = manifest.unknownKeys(isApp: isApp)
        UnknownKeyLog.shared.tell(unknownKeys, of: id)
        let actions = isApp ? manifest.actions : manifest.actions.map(\.withoutAppKeys)
        for action in actions {
            if let key = action.shortcut.flatMap(ActionKey.init(text:)), let act = KeyMeaning.act(keeping: key, from: action.title) {
                throw SpotError.fault("\(name) gives \(key.label) to \(action.section), and Openspot keeps \(key.label) for \(act). Pick another key.")
            }
        }
        let icon = Icon(text: manifest.icon)?.placed(beside: url)
        try manifest.triggers.check(manifest, name: name)
        let ownUses = try SpotUse.set(manifest.uses, of: name)
        let actionUses = try Dictionary(actions.filter { !$0.uses.isEmpty }.map { ($0.id, try SpotUse.set($0.uses, of: name)) }) { first, _ in first }
        let uses = actionUses.values.reduce(ownUses) { $0.union($1) }
        let descriptions = try Dictionary(uniqueKeysWithValues: manifest.descriptions.map { word, text in
            guard let use = SpotUse(rawValue: word), uses.contains(use) else {
                throw SpotError.fault("\(name) has [\(Manifest.descriptionsTable)] \(word), which is not one of its uses. Describe only a use it names in uses.")
            }
            return (use, text)
        })
        if uses.contains(.attachment), manifest.triggers.filters[EventName.panelOpen] != nil {
            throw SpotError.fault("\(name) uses attachment, so its [on] \"openspot.panel.open\" takes only true. Tie it to an app with \"openspot.attachment.pick\" = \"<regex>\"")
        }
        if manifest.settings.contains(where: \.writes) {
            if manifest.settings.filter({ $0.id == Manifest.writesKey }).count > 1 {
                throw SpotError.fault("\(name) has writes = [...] and [settings] writes. Give the setting another name.")
            }
            if uses.contains(.files) {
                throw SpotError.fault("\(name) has writes = [...] and files in its uses, which lets it write anywhere. Remove one.")
            }
            if manifest.stay == true {
                throw SpotError.fault("\(name) has writes = [...] and stay = true, so a folder that people remove would stay open to it. Remove one.")
            }
        }
        let isInline = url.pathExtension == Self.inlineExtension && !FileManager.default.isExecutableFile(atPath: url.path)
        if isInline, manifest.stay == true {
            throw SpotError.fault("\(name) is a .js file, which runs inline, so it takes no stay = true")
        }
        let mode = isInline ? SpotMode.inline : manifest.stay == true ? SpotMode.stay : SpotMode.once
        let order = manifest.answers
        guard order == nil || order == "last" || order == "card" else {
            throw SpotError.fault("\(name) has an unknown answers: \(order ?? ""). Use answers = \"last\" or answers = \"card\"")
        }
        guard order == nil || manifest.triggers.search != nil else {
            throw SpotError.fault("\(name) has answers = \"\(order ?? "")\", which needs search in its [on], such as search = \"^[0-9]\"")
        }
        let places = Set((manifest.places ?? [SpotPlace.panel.key]).compactMap(SpotPlace.init(rawValue:))).intersection(SpotPlace.authored)
        let triggers = manifest.triggers.answering(order, places: places).taking(actions)
        if let setting = manifest.settings.first(where: { ReservedSetting.isReserved($0.id) }) {
            throw SpotError.fault("\(name) has \(setting.section), a key that Openspot keeps for the person. Give the setting another name.")
        }
        let titled = actions.filter { $0.title != nil && !$0.isChipOnly }
        let offeredActions = try OfferedAction.read(titled, owner: id, of: name, isInline: mode == .inline)
        let offeredIDs = Set(offeredActions.map(\.action.id))
        let commands = titled.filter { !offeredIDs.contains($0.id) }
        if manifest.views.contains(where: { URL(fileURLWithPath: $0).pathExtension != SwiftProgram.sourceExtension }) {
            throw SpotError.fault("\(name) needs a Swift file for each of its views, such as views = [\"liquid.swift\"]")
        }
        let sources = manifest.source
        if !sources.isEmpty, url.pathExtension != SwiftProgram.sourceExtension {
            throw SpotError.fault("\(name) has source = [\"\(sources[0])\"], which only a Swift spot takes. Remove it, or write the spot in a .swift file")
        }
        if let source = sources.first(where: { !SpotPackage.isSafe(entry: $0) || $0.isEmpty }) {
            throw SpotError.fault("\(name) has source = [\"\(source)\"], which is outside its folder. Name a Swift file or a folder beside the spot, such as source = [\"model\"]")
        }
        if let source = sources.first(where: { $0.split(separator: "/", omittingEmptySubsequences: false).contains { $0.isEmpty || $0 == "." } }) {
            throw SpotError.fault("\(name) has `source = [\"\(source)\"]`, which is not a plain path. Write it with no `.`, no `..` and no `/` at its start or end, such as `source = [\"model\"]`.")
        }
        let edits = isApp ? manifest.edits : nil
        guard edits == nil || edits == Self.editsSpots else { throw SpotError.fault("\(name) has an unknown edits: \(edits ?? ""). Use edits = \"spots\".") }
        let startsWord = isApp ? manifest.starts : nil
        let starts = startsWord.flatMap(SpotStart.init(rawValue:))
        guard startsWord == nil || starts != nil else {
            throw SpotError.fault("\(name) has an unknown starts: \(startsWord ?? ""). Use starts = \"first-launch\" or starts = \"access\".")
        }
        guard manifest.state == nil || manifest.state == Self.draft else {
            throw SpotError.fault("\(name) has an unknown state: \(manifest.state ?? ""). Use state = \"\(Self.draft)\" while it is built, or remove it.")
        }
        let size = try manifest.size.map { written in
            guard let size = SpotSize(name: written) else { throw SpotError.fault("\(name) has size = \"\(written)\". Write one of \(SpotSize.names).") }
            return size
        }
        let isDraft = manifest.state == Self.draft
        let isFound = !isDraft && (!triggers.answersOnly || !commands.isEmpty) && (offeredActions.isEmpty || places.contains(.search)) && (places.contains(.panel) || !commands.isEmpty)
        var command = Spot(
            id: id,
            name: name,
            url: url,
            kind: .list,
            size: size ?? .wide,
            icon: icon,
            subtitle: manifest.detail,
            triggers: isDraft ? Manifest.Triggers() : triggers,
            isFound: isFound,
            mode: mode,
            dataName: SpotID(id).name,
            isOnPanel: isFound && places.contains(.panel),
            commands: isDraft ? [] : commands,
            offeredActions: isDraft ? [] : offeredActions,
            settings: manifest.settings,
            views: Dictionary(manifest.views.map { (URL(fileURLWithPath: $0).deletingPathExtension().lastPathComponent, Self.path($0, beside: url)) }) { first, _ in first },
            viewDates: Dictionary(manifest.views.map { Self.path($0, beside: url) }.compactMap { view in Self.viewDate(of: view, script: url).map { (view, $0) } }) { first, _ in first },
            sources: sources,
            pages: manifest.pages,
            uses: uses,
            ownUses: ownUses,
            keywords: manifest.keywords,
            editsSpots: edits == Self.editsSpots,
            starts: starts
        )
        command.actions = isDraft ? [] : actions
        command.actionUses = actionUses
        command.descriptions = descriptions
        command.bindings = isDraft ? [] : manifest.bindings
        command.events = manifest.events
        command.query = manifest.query
        command.fetchLimit = try Self.fetchLimit(of: manifest, name: name)
        command.isDraft = isDraft
        command.places = places
        if places.contains(.window), !command.hasSheet {
            throw SpotError.fault("\(name) has places = [\"window\"], which needs a sheet to show in the window. Remove \"window\", or give it a sheet, such as [on] \"openspot.sheet.open\" = true.")
        }
        command.manifestNotes = Self.manifestNotes(of: manifest)
        command.unknownKeys = unknownKeys
        self.init(id: id, spots: [command])
    }

    private static func fetchLimit(of manifest: Manifest, name: String) throws -> Int {
        guard let text = manifest.fetchLimit else { return Fetch.byteLimit }
        guard let megabytes = text.wholeMatch(of: /([0-9]+)MB/).flatMap({ Int($0.1) }), (1...Fetch.mostLimit >> 20).contains(megabytes) else {
            throw SpotError.fault("\(name) has fetch-limit = \"\(text)\". Name up to \(Fetch.mostLimit >> 20)MB, such as fetch-limit = \"16MB\".")
        }
        return megabytes << 20
    }

    private static func manifestNotes(of manifest: Manifest) -> [String] {
        let authored = SpotPlace.allCases.filter(SpotPlace.authored.contains).map { "\"\($0.key)\"" }
        let list = authored.dropLast().joined(separator: ", ") + " and " + (authored.last ?? "")
        return (manifest.places ?? []).filter { word in !SpotPlace.authored.contains { $0.key == word } }.map {
            "places takes \(list), so Openspot leaves out \"\($0)\"."
        }
    }

    static func runs(_ url: URL, manifest: Manifest) -> Bool {
        if !manifest.describes(url.lastPathComponent) { return false }
        if FileManager.default.isExecutableFile(atPath: url.path) { return true }
        return url.pathExtension == inlineExtension && manifest.isWritten
    }

    private static func viewDate(of view: String, script: URL) -> Date? {
        let folder = script.deletingLastPathComponent().path
        let isLinked = (try? FileManager.default.destinationOfSymbolicLink(atPath: folder)) != nil
        guard (view as NSString).deletingLastPathComponent == folder, !isLinked else { return nil }
        return try? FileManager.default.attributesOfItem(atPath: view)[.modificationDate] as? Date
    }

    static func path(_ text: String, beside url: URL) -> String {
        text.hasPrefix("/") || WebPictures.isWeb(text) ? text : url.deletingLastPathComponent().appendingPathComponent(text).path
    }

    static func name(of url: URL) -> String {
        let words = url.deletingPathExtension().lastPathComponent
            .replacingOccurrences(of: "-", with: " ")
            .replacingOccurrences(of: "_", with: " ")
        return words.prefix(1).uppercased() + words.dropFirst()
    }
}
