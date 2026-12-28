import Foundation

enum SoundAsk: Equatable, Sendable {
    static let standardWord = "default"

    case standard
    case certain(Sound)

    static func read(_ text: String, in context: CallContext) throws -> SoundAsk {
        if let caller = context.caller, !caller.takesSound {
            throw SpotError.fault("\(caller.name) needs `sound = {}` under `[settings]` in its spot.toml to play a sound, so that people can choose it.")
        }
        if text == standardWord { return .standard }
        if text.contains("/") || text.contains(".") { return .certain(.file(try file(text, in: context).path)) }
        if case .system(let name)? = Sound(text: text) { return .certain(.system(name)) }
        let names = Sound.systemNames.map { "`\($0)`" }.joined(separator: ", ")
        throw SpotError.fault("Openspot has no sound `\(text)`. `--sound` takes `\(standardWord)`, an audio file, or \(names).")
    }

    private static func file(_ text: String, in context: CallContext) throws -> URL {
        let folder = text.hasPrefix("/") ? nil : context.caller.map { SpotPath(typed: $0.folder.appendingPathComponent(text).path, in: context) }
        let places = [SpotPath(typed: text, in: context)] + [folder].compactMap(\.self)
        guard let found = places.first(where: { FileManager.default.fileExists(atPath: $0.url.path) }) else { throw SpotError.fault(places[0].missing) }
        return try found.readable()
    }
}
