import Foundation

public enum RenderCall: NounCall {
    case sheet(String, view: String?)
    case card(SpotSize, String)
    case spot(id: String, size: SpotSize?, sample: String? = nil, path: String, isLight: Bool = false)
    case panel(String, scene: PanelScene = PanelScene())
    case store(String, scene: StoreScene)
    case settings(at: String?, path: String, isLight: Bool, isSmallest: Bool = false)
    case playground(at: PlaygroundPlace?, path: String, isLight: Bool)

    private static let rule = CallRule(flags: .ownProcess)

    static let noun = CommandNoun("render", group: .build, verbs: [
        CommandVerb("sheet", "[--view file] <file.png>", "Draws the sheet on stdin to a picture, with its view from a Swift file.", rule: rule) { words in
            guard let fit = words.fit, fit.rest.count == 1, !fit.rest[0].hasPrefix("-") else { return nil }
            return Self.sheet(fit.rest[0], view: fit.value("--view"))
        },
        CommandVerb("card", "<size> <file.png>", "Draws the card of the sheet on stdin at a size, such as wide, to a picture.", rule: rule) { words in
            guard words.rest.count == 2, let size = SpotSize(name: words.rest[0]) else { return nil }
            return Self.card(size, words.rest[1])
        },
        CommandVerb("spot", "<id> [--sample <name>] [--card <size>] [--light] <file.png>", "Draws the sheet of an installed spot, or its card at a size, dark or light, from what it shows or from one of its samples.", rule: rule) { words in
            guard let fit = words.fit, fit.rest.count == 2 else { return nil }
            let size = fit.value("--card").map { SpotSize(name: $0) }
            guard size != .some(nil) else { return nil }
            return Self.spot(id: fit.rest[0], size: size ?? nil, sample: fit.value("--sample"), path: fit.rest[1], isLight: fit.has("--light"))
        },
        CommandVerb("panel", "[--arrange] [--at <id>] [--view <view>] [--group <grouping>] [--tab <tab>] [--hide-pane] [--hide-list] [--signers] [--menu-at <x,y>] [--actions-at <x,y>] [--drag <id,x,y>] [--from <x,y>] [--place <place>] [--fold <groups>] [--point <row,column>] [--zoom <zoom>] [--smallest] [--search <text>] [--hold] [--light] <file.png>", "Draws the panel with each installed spot on it, dark or light; with --arrange, the Library window with the words of --search in its search, at the item that --at names, such as clock, at none of them with none or at several with a list such as clock,notes, in the view that --view names, icon or list, grouped as --group names, none, location or panel, at the tab of the list that --tab names, library or store, without its panel pane with --hide-pane, without its list with --hide-list, with the sheet of who signed the spot that --at names with --signers, with the menu that a right click opens at the point of the window that --menu-at names, with the ⋯ menu of the details that a click at the point of the window that --actions-at names opens, with its first submenu open, with the spot that --drag names picked up from the pane or the list, or from a tile at the point of the window that --from names, and held at its point of the window, with the sections that --fold names folded, such as Featured,New, with the pointer on the empty slot of the pane at the row and column that --point names, such as 3,1, with the panel in the pane at the size that --zoom names, fit, half, threeQuarters or full, with the preview of the place of Open It that --place names, such as search or search-items, under the pointer, and at its smallest width with --smallest; with --hold, the panel while ⌘ is held; with only --search, what the search finds.", rule: rule) { words in
            guard let fit = words.fit, fit.rest.count == 1 else { return nil }
            guard !(fit.has("--arrange") && fit.has("--hold")) else { return nil }
            let arranging: ArrangeMode? = fit.has("--arrange") ? .library : fit.has("--hold") ? .quick : nil
            let view = fit.value("--view").map { LibraryLayout(rawValue: $0) }
            let grouping = fit.value("--group").map { LibraryGrouping(rawValue: $0) }
            let tab = fit.value("--tab").map { LibraryTab(rawValue: $0) }
            let place = fit.value("--place").map { SpotPlace(rawValue: $0) }
            let zoom = fit.value("--zoom").map { LibraryZoom(rawValue: $0) }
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
            guard view != .some(nil), zoom != .some(nil), grouping != .some(nil), tab != .some(nil), place != .some(nil), menuAt != .some(nil), actionsAt != .some(nil), from != .some(nil), pointed != .some(nil), drag.map({ $0 != nil }) != false else { return nil }
            let scene = PanelScene(arranging: arranging, search: fit.value("--search"), isLight: fit.has("--light"), at: fit.value("--at"), tab: tab ?? nil, view: view ?? nil, grouping: grouping ?? nil, hidesPane: fit.has("--hide-pane"), hidesList: fit.has("--hide-list"), showsSigners: fit.has("--signers"), menuAt: menuAt ?? nil, actionsAt: actionsAt ?? nil, isSmallest: fit.has("--smallest"), dragged: drag??.0, dragAt: drag??.1, place: place ?? nil, folded: fit.value("--fold").map { $0.split(separator: ",").map(String.init) } ?? [], dragFrom: from ?? nil, point: pointed ?? nil, zoom: zoom ?? nil)
            return Self.panel(fit.rest[0], scene: scene)
        },
        CommandVerb("store", "[--place <name>] [--sample <id>] [--sheet] [--light] <id> <file.png>", "Draws the page of a spot of the Store as the Library window shows it, dark or light, at My spots or at the place --place names, such as Openspot, at the sample that --sample names and as its sheet with --sheet.", rule: rule) { words in
            guard let fit = words.fit, fit.rest.count == 2 else { return nil }
            let scene = StoreScene(spot: fit.rest[0], place: fit.value("--place"), sample: fit.value("--sample"), isSheet: fit.has("--sheet"), isLight: fit.has("--light"))
            return Self.store(fit.rest[1], scene: scene)
        },
        CommandVerb("settings", "[--at <where>] [--light] [--smallest] <file.png>", "Draws a page of Settings as the Library window shows it, opened at a place as `app settings --at` opens it, dark or light; with --smallest, at its smallest width.", rule: rule) { words in
            guard let fit = words.fit, fit.rest.count == 1 else { return nil }
            return Self.settings(at: fit.value("--at"), path: fit.rest[0], isLight: fit.has("--light"), isSmallest: fit.has("--smallest"))
        },
        CommandVerb("playground", "[--at <page>] [--light] <file.png>", "Draws the Playground window, opened at a page as `playground open` opens it, dark or light.", rule: rule) { words in
            let at = words.fit?.value("--at")
            guard let fit = words.fit, fit.rest.count == 1, at == nil || at.flatMap(PlaygroundPlace.init(place:)) != nil else { return nil }
            return Self.playground(at: at.flatMap(PlaygroundPlace.init(place:)), path: fit.rest[0], isLight: fit.has("--light"))
        }
    ])

    func work(in context: CallContext) -> CommandAPI.Work? {
        nil
    }
}
