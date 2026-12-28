import Foundation

public struct SpotFile: Equatable, Sendable {
    public static let inlineExtension = "js"
    static let editsSpots = "spots"

    public let id: String
    public let spots: [Spot]

    public init(id: String, spots: [Spot]) {
        self.id = id
        self.spots = spots
    }

    public init?(file url: URL, id: String, manifest: Manifest? = nil, isApp: Bool = false) throws {
        let manifest = manifest ?? Manifest(beside: url)
        guard Self.runs(url, manifest: manifest) else { return nil }
        if manifest.hasScripts, !isApp, !manifest.isTop(url.lastPathComponent) { return nil }
        try self.init(script: url, manifest: manifest.script(url), id: id, isApp: isApp)
    }

    public init(script url: URL, manifest: Manifest, id: String, isApp: Bool = false) throws {
        let name = manifest.title ?? Self.name(of: manifest.remoteSpot == nil ? url : url.deletingLastPathComponent())
        if let version = manifest.protocolVersion {
            guard let number = Double(version), number >= 1 else {
                throw SpotError.fault("\(name) has protocol = \(version). Write the number of the protocol, such as protocol = \(Manifest.protocolMajor).")
            }
            guard Int(number) <= Manifest.protocolMajor else {
                throw SpotError.fault("\(name) is written for protocol \(version), and this Openspot runs protocol \(Manifest.protocolMajor). Update Openspot.")
            }
        }
        let unknownKeys = manifest.unknownKeys(isApp: isApp)
        UnknownKeyLog.shared.tell(unknownKeys + manifest.localKeys, of: id)
        let actions = isApp ? manifest.actions : manifest.actions.map(\.withoutAppKeys)
        for action in actions {
            if let key = action.shortcut.flatMap(ActionKey.init(text:)), let act = KeyMeaning.act(keeping: key, from: action.title) {
                throw SpotError.fault("\(name) gives \(key.label) to \(action.section), and Openspot keeps \(key.label) for \(act). Pick another key.")
            }
        }
        let icon = Icon(text: manifest.icon)?.placed(beside: url)
        try manifest.triggers.check(manifest, name: name)
        let ownUses = try manifest.uses.uses(of: name)
        let actionUses = try Dictionary(actions.filter { !$0.uses.isEmpty }.map { ($0.id, try $0.uses.uses(of: name)) }) { first, _ in first }
        let uses = actionUses.values.reduce(ownUses) { $0.union($1) }.union(manifest.remoteSpot == nil ? [] : [.network]).union(manifest.places?.contains(SpotPlace.attachment.word) == true ? [.attachment] : [])
        let written = actions.map(\.uses).reduce(into: manifest.uses) { $0.add($1) }.reasons
        let reasons = Dictionary(uniqueKeysWithValues: written.compactMap { word, text in SpotUse(word: word).map { ($0, text) } })
        if uses.contains(.attachment), manifest.triggers.filters[EventName.panelOpen] != nil {
            throw SpotError.fault("\(name) uses attachment, so its [on] \"openspot.panel.open\" takes only true. Tie it to an app with \"openspot.attachment.pick\" = \"<regex>\"")
        }
        if manifest.settings.contains(where: \.writes) {
            if manifest.settings.filter({ $0.id == Manifest.filesKey }).count > 1 {
                throw SpotError.fault("\(name) has files = [...] and [settings] files. Give the setting another name.")
            }
            if manifest.stay == true {
                throw SpotError.fault("\(name) has files = [...] and stay = true, so a folder that people remove would stay open to it. Remove one.")
            }
        }
        let isInline = url.pathExtension == Self.inlineExtension && !FileManager.default.isProgram(atPath: url.path)
        if isInline, manifest.stay == true {
            throw SpotError.fault("\(name) is a .js file, which runs inline, so it takes no stay = true")
        }
        let mode = manifest.remoteSpot != nil ? SpotMode.remoteSpot : isInline ? SpotMode.inline : manifest.stay == true ? SpotMode.stay : SpotMode.once
        let places = Set((manifest.places ?? [SpotPlace.panel.word]).compactMap(SpotPlace.init(word:))).intersection(SpotPlace.authored)
        let triggers = manifest.triggers.listing(places)
        if let setting = manifest.settings.first(where: { !$0.writes && ReservedSetting.isReserved($0.id) }) {
            throw SpotError.fault("\(name) has \(setting.section), a key that Openspot keeps for the person. Give the setting another name.")
        }
        let titled = actions.filter { $0.title != nil && !$0.isChipOnly }
        let offeredActions = try OfferedAction.read(titled, owner: id, of: name, isInline: mode == .inline, isApp: isApp)
        let offeredIDs = Set(offeredActions.map(\.action.id))
        let commands = titled.filter { !offeredIDs.contains($0.id) }
        if manifest.views.contains(where: { URL(fileURLWithPath: $0).pathExtension != ViewLibrary.sourceExtension }) {
            throw SpotError.fault("\(name) needs a Swift file for each of its views, such as views = [\"liquid.swift\"]")
        }
        let edits = isApp ? manifest.edits : nil
        guard edits == nil || edits == Self.editsSpots else { throw SpotError.fault("\(name) has an unknown edits: \(edits ?? ""). Use edits = \"spots\".") }
        let startsWord = isApp ? manifest.starts : nil
        let starts = startsWord.flatMap(SpotStart.init(rawValue:))
        guard startsWord == nil || starts != nil else {
            throw SpotError.fault("\(name) has an unknown starts: \(startsWord ?? ""). Use starts = \"first-launch\", starts = \"access\" or starts = \"shortcut\".")
        }
        let sizes = try manifest.sizes.map { written in
            guard let size = SpotSize(name: written) else { throw SpotError.fault("\(name) has size = \"\(written)\". Write one of \(SpotSize.names).") }
            return size
        }
        let isFound = (!triggers.answersOnly || !commands.isEmpty) && (!isApp || offeredActions.isEmpty || places.contains(.search)) && (places.contains(.panel) || !commands.isEmpty)
        var command = Spot(
            id: id,
            name: name,
            url: url,
            kind: .list,
            size: sizes.first ?? .wide,
            icon: icon,
            subtitle: manifest.detail,
            triggers: triggers,
            refusesSheet: manifest.sheet == false,
            isFound: isFound,
            mode: mode,
            dataName: SpotID(id).name,
            isOnPanel: isFound && places.contains(.panel),
            commands: commands,
            offeredActions: offeredActions,
            settings: manifest.settings,
            views: Dictionary(manifest.views.map { (URL(fileURLWithPath: $0).deletingPathExtension().lastPathComponent, Self.path($0, beside: url)) }) { first, _ in first },
            viewDates: Dictionary(manifest.views.map { Self.path($0, beside: url) }.compactMap { view in Self.viewDate(of: view, script: url).map { (view, $0) } }) { first, _ in first },
            uses: uses,
            ownUses: ownUses,
            keywords: manifest.keywords,
            editsSpots: edits == Self.editsSpots,
            starts: starts
        )
        command.actions = actions
        command.actionUses = actionUses
        command.reasons = reasons
        command.authorizedHosts = manifest.authorizedHosts
        command.listed = manifest.listed
        command.bindings = manifest.bindings
        command.events = manifest.events
        command.places = commands.isEmpty && triggers.showsNothing && (triggers.search || !offeredActions.isEmpty) ? places.subtracting([.panel]) : places
        command.manifestNotes = Self.manifestNotes(of: manifest)
        command.unknownKeys = unknownKeys
        command.neededMacOS = manifest.neededMacOS
        command.localKeys = manifest.localKeys
        command.remoteSpot = manifest.remoteSpot
        command.shipsOff = manifest.enabled == false
        command.startsInMenuBar = manifest.menuBar == true
        command.floatsAtTextCursor = manifest.floatAt == "text-cursor"
        command.floatKey = manifest.floatKey
        command.takesSound = manifest.takesSound
        command.floatSize = manifest.floatSize
        if manifest.offersSizes, !sizes.isEmpty { command.sizes = sizes }
        self.init(id: id, spots: [command])
    }

    private static func manifestNotes(of manifest: Manifest) -> [String] {
        let written = SpotPlace.authored.union([.attachment])
        let authored = SpotPlace.allCases.filter(written.contains).map { "\"\($0.word)\"" }
        let list = authored.dropLast().joined(separator: ", ") + " and " + (authored.last ?? "")
        return (manifest.places ?? []).filter { word in !written.contains { $0.word == word } }.map {
            "places takes \(list), so Openspot leaves out \"\($0)\"."
        }
    }

    static func runs(_ url: URL, manifest: Manifest) -> Bool {
        if !manifest.describes(url.lastPathComponent) { return false }
        if manifest.remoteSpot != nil { return manifest.isTop(url.lastPathComponent) }
        if FileManager.default.isProgram(atPath: url.path) { return true }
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
