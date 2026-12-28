import Foundation

public enum AppValue: Equatable, Sendable {
    case restore(String)
    case undo(String)
    case sound(Sound)
    case soundRepeat(Chime.Repeat)
    case registries([String])
    case stores([StoreAddress])
    case channelsServer(String?)

    init?(_ text: String?, of setting: AppSetting) {
        switch setting {
        case .restore:
            guard let text, Config.restoreTimes.contains(where: { $0.name == text }) else { return nil }
            self = .restore(text)
        case .undo:
            guard let text, Config.undoTimes.contains(where: { $0.name == text }) else { return nil }
            self = .undo(text)
        case .sound:
            guard let sound = text.flatMap(Sound.init(text:)) else { return nil }
            self = .sound(sound)
        case .soundRepeat:
            guard let repeats = text.flatMap(Chime.Repeat.init(rawValue:)) else { return nil }
            self = .soundRepeat(repeats)
        case .registries:
            let domains = (text ?? "").split(whereSeparator: { $0 == "," || $0.isWhitespace }).map(String.init)
            guard domains.allSatisfy(AccountHandle.isDomain) else { return nil }
            self = .registries(domains)
        case .stores:
            let texts = (text ?? "").split(whereSeparator: { $0 == "," || $0.isNewline }).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
            let stores = texts.compactMap(StoreAddress.init(text:))
            guard stores.count == texts.count else { return nil }
            self = .stores(stores)
        case .channelsServer:
            let address = text.flatMap { $0.isEmpty ? nil : $0 }
            let api = address.flatMap(ServerAddress.api)
            guard address == nil || api != nil else { return nil }
            self = .channelsServer(api)
        default: return nil
        }
    }

    static func rule(of setting: AppSetting) -> (takes: String, example: String)? {
        func names(_ times: [(name: String, seconds: TimeInterval)]) -> String {
            times.map { "`\($0.name)`" }.joined(separator: ", ")
        }
        return switch setting {
        case .restore: (names(Config.restoreTimes), "\"5 minutes\"")
        case .undo: (names(Config.undoTimes), "\"20 seconds\"")
        case .sound: ("the full path of an audio file, or \(Sound.names.map { "`\($0)`" }.joined(separator: ", "))", "Glass")
        case .soundRepeat: (Chime.Repeat.allCases.map { "`\($0.rawValue)`" }.joined(separator: " or "), "\"Until Clicked\"")
        case .registries: ("domains split by commas", "\"openspot.sh, example.com\"")
        case .stores: ("stores split by commas, each a relay and a Blossom server", "\"wss://relay.example.com https://blossom.example.com\"")
        case .channelsServer: ("an https address, or an http address on localhost", "api.example.com")
        default: nil
        }
    }

    var text: String? {
        switch self {
        case .restore(let name), .undo(let name): name
        case .sound(let sound): sound.text
        case .soundRepeat(let repeats): repeats.rawValue
        case .registries(let domains): domains.joined(separator: ", ")
        case .stores(let stores): stores.map(\.text).joined(separator: ", ")
        case .channelsServer(let address): address
        }
    }

    var act: String {
        switch self {
        case .restore: "changes how the panel opens"
        case .undo: "changes how long an action waits for Undo"
        case .sound, .soundRepeat: "changes the sound of notifications"
        case .registries: "changes where handles are checked"
        case .stores: "changes where the Store finds spots"
        case .channelsServer: "changes where new channels take messages"
        }
    }

    var used: String? {
        switch self {
        case .restore, .undo: nil
        case .sound, .soundRepeat: "changed the sound of notifications"
        case .registries: "changed the handle registries"
        case .stores: "changed the stores"
        case .channelsServer: "changed where new channels take messages"
        }
    }
}
