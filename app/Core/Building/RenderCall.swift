import Foundation

public enum RenderCall: NounCall {
    case sheet(String, view: String?)
    case card(SpotSize, String)
    case spot(id: String, size: SpotSize?, sample: String? = nil, path: String, isLight: Bool = false)
    case panel(String, scene: PanelScene = PanelScene())
    case store(String, place: String?, spot: String?, review: String?, sample: String? = nil, isSheet: Bool = false, add: String? = nil, link: String? = nil, isLight: Bool = false)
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
        CommandVerb("panel", "[--arrange] [--search <text>] [--swap <id>] [--hold] [--light] <file.png>", "Draws the panel with each installed spot on it, dark or light; with --arrange, Arrange over the screen with the words of --search in its field and the spot of --swap lifted over the last card; with --hold, the panel while ⌘ is held; with only --search, what the search finds.", rule: rule) { words in
            guard let fit = words.fit, fit.rest.count == 1 else { return nil }
            guard !(fit.has("--arrange") && fit.has("--hold")) else { return nil }
            let arranging: ArrangeMode? = fit.has("--arrange") ? .full : fit.has("--hold") ? .quick : nil
            let scene = PanelScene(arranging: arranging, search: fit.value("--search"), swap: fit.value("--swap"), isLight: fit.has("--light"))
            guard arranging == .full || scene.swap == nil else { return nil }
            return Self.panel(fit.rest[0], scene: scene)
        },
        CommandVerb("store", "[--place <name>] [--spot <id>] [--sample <id>] [--sheet] [--review <id>] [--add choice|folder|github] [--link <text>] [--light] <file.png>", "Draws the window of the Store, dark or light, at My spots, or at the place --place names, such as Openspot, with the page of --spot open, at the sample that --sample names and as its sheet with --sheet, or the review of an install of --review over it. --add draws the sheet of Add Store at its choice of kind or at the form of one kind, and --link types a link into the GitHub form.", rule: rule) { words in
            guard let fit = words.fit, fit.rest.count == 1, fit.value("--spot") != nil || !(fit.has("--sheet") || fit.value("--sample") != nil),
                  fit.value("--add").map({ ["choice", "folder", "github"].contains($0) }) ?? true else { return nil }
            return Self.store(
                fit.rest[0], place: fit.value("--place"), spot: fit.value("--spot"), review: fit.value("--review"), sample: fit.value("--sample"), isSheet: fit.has("--sheet"), add: fit.value("--add"),
                link: fit.value("--link"), isLight: fit.has("--light")
            )
        },
        CommandVerb("settings", "[--at <where>] [--light] [--smallest] <file.png>", "Draws the Settings window, opened at a place as `app settings --at` opens it, dark or light; with --smallest, at its smallest size with its widest sidebar.", rule: rule) { words in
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
