import Foundation

extension Skin {
    public init(worn path: String) throws {
        try self.init(folder: URL(fileURLWithPath: NSString(string: path).expandingTildeInPath))
    }

    public static func worn(_ path: String?) -> Skin? {
        path.flatMap { try? Skin(worn: $0) }
    }

    public static func worn(in config: Config) -> Skin? {
        worn(config.skin)
    }

    public func readCardLooks(in looks: URL) -> [String: Skin?] {
        var skins: [String: Skin?] = [:]
        if let name = cardLook, let worn = Self.look(named: name, in: looks) { skins[LookTarget.everyCardID] = worn }
        for (id, choice) in cardLooks {
            switch choice {
            case .plain: skins[id] = .some(nil)
            case .worn(let name): skins[id] = .some(Self.look(named: name, in: looks))
            }
        }
        return skins
    }

    public static func readCardLooks(of skin: Skin?, in looks: URL) -> [String: Skin?] {
        skin?.readCardLooks(in: looks) ?? [:]
    }

    public static func look(named name: String, in looks: URL) -> Skin? {
        guard holds(name) else { return nil }
        return try? Skin(folder: looks.appendingPathComponent("\(name).\(lookKind)", isDirectory: true))
    }
}
