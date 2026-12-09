import Foundation

enum TypesCommand: NounCommand {
    case write(spot: String?)

    static let noun = CommandNoun("types", group: .build, verbs: [
        CommandVerb(
            "", "[id]",
            "Writes the types of a .js spot to openspot.d.ts beside it, with each handler, input, output, event, binding and command of its uses typed, and the types of a view to Openspot.swift beside the views of a spot, and prints each file. With no id, it writes them for the spot of the current folder."
        ) { words in
            words.rest.count > 1 ? nil : Self.write(spot: words.rest.first)
        }
    ])

    func work(in context: CallContext) -> CommandAPI.Work? {
        guard case .write(let id) = self else { return nil }
        let folder = context.folder.standardizedFileURL.path + "/"
        return CommandAnswer.work { [places = context.places] in
            let spots = try places.spots.scan().scripts
            let found = id.map { id in spots.first { $0.id == id } } ?? spots.first { folder.hasPrefix($0.url.deletingLastPathComponent().standardizedFileURL.path + "/") }
            guard let spot = found else {
                throw SpotError.failed(1, id.map { "Openspot has no spot \($0). Run `openspot check spots` to see each file that does not load." } ?? "The current folder holds no spot. Run it in a spot's folder, or name the spot, such as openspot types snooze.")
            }
            let bound = Dictionary(spot.bindings.compactMap { binding in spots.first { $0.id == binding.spot }.map { (binding.name, $0) } }) { first, _ in first }
            var written: [URL] = []
            if spot.url.pathExtension == "js" {
                let file = spot.url.deletingLastPathComponent().appendingPathComponent(SpotTypes.scriptFile)
                try SpotTypes(spot: spot, bound: bound).declarations.write(to: file, atomically: true, encoding: .utf8)
                written.append(file)
            }
            if let view = spot.views.values.sorted().first {
                let file = URL(fileURLWithPath: view).deletingLastPathComponent().appendingPathComponent(SpotTypes.swiftFile)
                try SpotTypes.views.write(to: file, atomically: true, encoding: .utf8)
                written.append(file)
            }
            guard !written.isEmpty else {
                throw SpotError.failed(1, "\(spot.name) is no .js spot and has no views, so it has no types to write.")
            }
            return written.map { $0.path + "\n" }.joined()
        }
    }
}
