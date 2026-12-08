import Foundation

extension SpotCheck {
    static let servingMarks = ["openspot_serve", "openspot serve", "\"openspot\", \"serve\""]
    static let sourceKinds: Set<String> = ["js", "sh", "swift"]

    static func idleFault(of script: Spot) -> String? {
        guard !script.showsAtLaunch else { return nil }
        let texts = sources(of: script)
        guard serves(texts), !texts.contains(where: { $0.contains(EventName.panelAway) }) else { return nil }
        return "\(script.name) serves its words but never names \(EventName.panelAway), so its process stays alive while nothing shows it. Exit on that word once it has no work left."
    }

    static func servesFromLaunch(_ script: Spot) -> Bool {
        script.showsAtLaunch && serves(sources(of: script))
    }

    private static func serves(_ texts: [String]) -> Bool {
        texts.contains { text in servingMarks.contains { text.contains($0) } }
    }

    private static func sources(of script: Spot) -> [String] {
        let paths = (try? FileManager.default.subpathsOfDirectory(atPath: script.folder.path)) ?? []
        return paths.map(script.folder.appendingPathComponent).filter { sourceKinds.contains($0.pathExtension) }.compactMap { try? String(contentsOf: $0, encoding: .utf8) }
    }
}
