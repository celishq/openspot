public struct ScanResult: Equatable, Sendable {
    public struct Refusal: Equatable, Sendable {
        public let file: String
        public let reason: String

        public init(file: String, reason: String) {
            self.file = file
            self.reason = reason
        }
    }

    public var files: [SpotFile]
    public var refused: [Refusal]

    public init(files: [SpotFile], refused: [Refusal]) {
        self.files = files
        self.refused = refused
    }

    public var spots: [Spot] {
        files.flatMap(\.spots).stablySorted(by: \.order)
    }

    public var scripts: [Spot] {
        files.flatMap(\.spots)
    }

    mutating func checkBoundEvents(also unloaded: [Spot]) {
        let declared = Dictionary((scripts + unloaded).map { ($0.id, $0.events.map(\.name)) }) { first, _ in first }
        files = files.compactMap { file in
            let spots = file.spots.filter { spot in
                guard let fault = spot.triggers.unheard(by: spot.name, through: spot.bindings, declared: declared) else { return true }
                refused.append(Refusal(file: file.id, reason: fault))
                return false
            }
            return spots.isEmpty ? nil : SpotFile(id: file.id, spots: spots)
        }
    }

    public var live: ScanResult {
        ScanResult(files: files.compactMap { file in
            let spots = file.spots.filter { !$0.isOff }
            return spots.isEmpty ? nil : SpotFile(id: file.id, spots: spots)
        }, refused: refused)
    }

    public func offered(_ keys: [GlobalKey]) -> [GlobalKey] {
        keys.filter { offers($0.act, of: $0.spot) }
    }

    func shared(_ keys: [GlobalKey]) -> SharedKeys {
        SharedKeys(offered(keys), turning: scripts.map { spot in
            spot.commands.filter(\.takesTurns).map { SettingRow.item(GlobalKey.Act.command($0.id).setting, of: spot.id) }
        })
    }

    func offers(_ act: GlobalKey.Act, of id: String) -> Bool {
        switch act {
        case .open: scripts.contains { $0.id == id && !$0.isOff }
        case .float: scripts.contains { $0.id == id && !$0.isOff && $0.offers(.float) }
        case .command(let command): scripts.contains { $0.id == id && !$0.isOff && $0.pressableCommands.contains { $0.id == command } }
        }
    }

    func desktop(by choices: SpotChoices) -> Set<String> {
        let chosen = choices.desktop
        return Set(scripts.filter { chosen.contains($0.id) && $0.offers(.desktop) }.map(\.id))
    }

    func menuBar(by choices: SpotChoices, over defaults: SpotChoices) -> Set<String> {
        Set(scripts.filter { $0.isInMenuBar(by: choices, over: defaults) }.map(\.id))
    }

    public func allowing(_ entries: [SpotLock.Entry]) -> ScanResult {
        var scan = self
        scan.files = files.map { file in
            SpotFile(id: file.id, spots: file.spots.map { spot in
                guard !spot.isBuiltIn, spot.host == nil, let entry = entries.first(where: { $0.holds(spot.id) }) else { return spot }
                var spot = spot
                spot.uses.formUnion(entry.uses)
                spot.isAdded = true
                return spot
            })
        }
        return scan
    }

    public mutating func addSettings(in config: ConfigFile, read: Config? = nil, defaults: SpotChoices = SpotChoices()) {
        let read = read ?? config.read()
        let hides = { (place: SpotPlace, spot: Spot) in read.arrangement.chosen(place, of: spot.id) == false }
        files = files.map { SpotFile(id: $0.id, spots: $0.spots.map { spot in
            spot.taking(actions: read.actions).takingRows(defaults: defaults.only(spot.id)).withIcon(read.setting(ReservedSetting.icon, of: spot.id)).hidingAttachment(hides(.attachment, spot)).hidingMenu(hides(.menu, spot)).turning(read.setting(ReservedSetting.enabled, of: spot.id))
        }) }
    }
}
