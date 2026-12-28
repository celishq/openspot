import Foundation

public enum RenderCall: NounCall {
    case sheet(String, view: String?)
    case card(SpotSize, String)
    case spot(id: String, size: SpotSize?, sample: String? = nil, path: String, isLight: Bool = false)
    case panel(String, scene: PanelScene = PanelScene())
    case float(String, scene: FloatScene)
    case store(String, scene: StoreScene)
    case settings(at: String?, path: String, isLight: Bool, isSmallest: Bool = false)
    case playground(at: PlaygroundPlace?, path: String, isLight: Bool)
    case timeline(path: String, isLight: Bool)

    private static let rule = CallRule(flags: .ownProcess)

    static let noun = CommandNoun("render", verbs: [
        CommandVerb("sheet", "[--view <file>] <file.png>", rule: rule) { words in
            guard let fit = words.fit, fit.rest.count == 1, !fit.rest[0].hasPrefix("-") else { return nil }
            return Self.sheet(fit.rest[0], view: fit.value("--view"))
        },
        CommandVerb("card", "<size> <file.png>", rule: rule) { words in
            guard words.rest.count == 2, let size = SpotSize(name: words.rest[0]) else { return nil }
            return Self.card(size, words.rest[1])
        },
        CommandVerb("spot", "<id> [--sample <name>] [--card <size>] [--light] <file.png>", rule: rule) { words in
            guard let fit = words.fit, fit.rest.count == 2 else { return nil }
            let size = fit.value("--card").map { SpotSize(name: $0) }
            guard size != .some(nil) else { return nil }
            return Self.spot(id: fit.rest[0], size: size ?? nil, sample: fit.value("--sample"), path: fit.rest[1], isLight: fit.has("--light"))
        },
        CommandVerb("panel", "[--arrange] [--at <id>] [--group <grouping>] [--tab <tab>] [--hide-pane] [--hide-list] [--menu-at <x,y>] [--actions-at <x,y>] [--drag <id,x,y>] [--from <x,y>] [--place <place>] [--fold <groups>] [--point <row,column>] [--zoom <zoom>] [--smallest] [--search <query>] [--open <id>] [--peek] [--hold] [--light] <file.png>", rule: rule) { words in
            guard let fit = words.fit, fit.rest.count == 1 else { return nil }
            guard !(fit.has("--arrange") && fit.has("--hold")), !fit.has("--peek") || fit.value("--open") != nil else { return nil }
            let arranging: PanelScene.ArrangeMode? = fit.has("--arrange") ? .hub : fit.has("--hold") ? .quick : nil
            let grouping = fit.value("--group").map { HubGrouping(rawValue: $0) }
            let tab = fit.value("--tab").map { HubTab(rawValue: $0) }
            let place = fit.value("--place").map { SpotPlace(rawValue: $0) }
            let zoom = fit.value("--zoom").map { HubZoom(rawValue: $0) }
            let point = { (words: String) -> CGPoint? in
                let parts = words.split(separator: ",").compactMap { Double($0) }
                return parts.count == 2 ? CGPoint(x: parts[0], y: parts[1]) : nil
            }
            let menuAt = fit.value("--menu-at").map(point)
            let actionsAt = fit.value("--actions-at").map(point)
            let from = fit.value("--from").map(point)
            let pointed = fit.value("--point").map(point).map { $0.map { PanelCell(row: Int($0.x), column: Int($0.y)) } }
            let drag = fit.value("--drag").map { words -> (String, CGPoint)? in
                let parts = words.split(separator: ",").map(String.init)
                guard parts.count == 3, let x = Double(parts[1]), let y = Double(parts[2]) else { return nil }
                return (parts[0], CGPoint(x: x, y: y))
            }
            guard zoom != .some(nil), grouping != .some(nil), tab != .some(nil), place != .some(nil), menuAt != .some(nil), actionsAt != .some(nil), from != .some(nil), pointed != .some(nil), drag.map({ $0 != nil }) != false else { return nil }
            let scene = PanelScene(arranging: arranging, search: fit.value("--search"), isLight: fit.has("--light"), at: fit.value("--at"), tab: tab ?? nil, grouping: grouping ?? nil, hidesPane: fit.has("--hide-pane"), hidesList: fit.has("--hide-list"), menuAt: menuAt ?? nil, actionsAt: actionsAt ?? nil, isSmallest: fit.has("--smallest"), dragged: drag??.0, dragAt: drag??.1, place: place ?? nil, folded: fit.value("--fold").map { $0.split(separator: ",").map(String.init) } ?? [], dragFrom: from ?? nil, point: pointed ?? nil, zoom: zoom ?? nil, opened: fit.value("--open"), showsPeek: fit.has("--peek"))
            return Self.panel(fit.rest[0], scene: scene)
        },
        CommandVerb("float", "<id> [--size <width>x<height>] [--peek] [--light] <file.png>", rule: rule) { words in
            guard let fit = words.fit, fit.rest.count == 2 else { return nil }
            let size = fit.value("--size").map(Manifest.frame(of:))
            guard size != .some(nil) else { return nil }
            return Self.float(fit.rest[1], scene: FloatScene(spot: fit.rest[0], size: size ?? nil, showsPeek: fit.has("--peek"), isLight: fit.has("--light")))
        },
        CommandVerb("store", "[--place <name>] [--sample <id>] [--light] <id> <file.png>", rule: rule) { words in
            guard let fit = words.fit, fit.rest.count == 2 else { return nil }
            let scene = StoreScene(spot: fit.rest[0], place: fit.value("--place"), sample: fit.value("--sample"), isLight: fit.has("--light"))
            return Self.store(fit.rest[1], scene: scene)
        },
        CommandVerb("settings", "[--at <where>] [--light] [--smallest] <file.png>", rule: rule) { words in
            guard let fit = words.fit, fit.rest.count == 1 else { return nil }
            return Self.settings(at: fit.value("--at"), path: fit.rest[0], isLight: fit.has("--light"), isSmallest: fit.has("--smallest"))
        },
        CommandVerb("playground", "[--at <page>] [--light] <file.png>", rule: rule) { words in
            let at = words.fit?.value("--at")
            guard let fit = words.fit, fit.rest.count == 1, at == nil || at.flatMap(PlaygroundPlace.init(place:)) != nil else { return nil }
            return Self.playground(at: at.flatMap(PlaygroundPlace.init(place:)), path: fit.rest[0], isLight: fit.has("--light"))
        },
        CommandVerb("timeline", "[--light] <file.png>", rule: rule) { words in
            guard let fit = words.fit, fit.rest.count == 1 else { return nil }
            return Self.timeline(path: fit.rest[0], isLight: fit.has("--light"))
        }
    ])

    func work(in context: CallContext) -> CommandAPI.Work? {
        nil
    }
}
