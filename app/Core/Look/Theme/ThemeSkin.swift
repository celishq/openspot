import Foundation

struct ThemeSkin {
    let folder: URL
    let looks: URL

    func worn(leaving old: String, isOwn wasOwn: Bool, for name: String, isOwn: Bool, worn path: String?) -> String?? {
        guard old != name else { return .none }
        var worn = Skin.worn(path)
        if var skin = worn, skin.theme == nil, wasOwn {
            skin.theme = old
            try? skin.write()
            worn = skin
        }
        if let worn, worn.theme == name || worn.theme == nil && isOwn { return .none }
        return .some(isOwn ? skins().first { $0.theme == name }?.folder.path : nil)
    }

    func trash(_ name: String, trash: (URL) throws -> Void) {
        for skin in skins() where skin.theme == name { try? trash(skin.folder) }
    }

    func rename(_ old: String, to name: String) {
        for var skin in skins() where skin.theme == old {
            skin.theme = name
            try? skin.write()
        }
    }

    func copy(_ old: String, to name: String, worn path: String?) {
        let worn = Skin.worn(path)
        guard let source = skins().first(where: { $0.theme == old }) ?? worn.flatMap({ $0.theme == nil ? $0 : nil }) else { return }
        let files = FileManager.default
        let place = Self.free(source.name, kind: Skin.kind, in: folder)
        guard (try? files.copyItem(at: source.folder, to: place)) != nil, var skin = try? Skin(folder: place) else { return }
        skin.theme = name
        for (spot, look) in skin.cardLooks {
            guard case .worn(let look) = look else { continue }
            let from = looks.appendingPathComponent("\(look).look", isDirectory: true)
            let to = Self.free(look, kind: Skin.lookKind, in: looks)
            guard (try? files.copyItem(at: from, to: to)) != nil else { continue }
            skin.cardLooks[spot] = .worn(Skin.name(of: to))
        }
        try? skin.write()
    }

    private static func free(_ base: String, kind: String, in folder: URL) -> URL {
        let stem = base.replacingOccurrences(of: #" \d+$"#, with: "", options: .regularExpression)
        return FreeName(base, stem: stem).first(in: folder, kind: kind, isFolder: true)
    }

    private func skins() -> [Skin] {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        return names.filter { $0.hasSuffix(".\(Skin.kind)") }.sorted().compactMap { try? Skin(folder: folder.appendingPathComponent($0, isDirectory: true)) }
    }
}
