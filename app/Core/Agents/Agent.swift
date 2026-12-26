import Foundation

public enum Agent: String, CaseIterable, Identifiable, Sendable {
    case claude, codex, openCode = "opencode", pi, gemini

    static let skillsName = "skills"

    public var id: Self {
        self
    }

    public var logo: Logo? {
        Logo(name: rawValue)
    }

    private var folder: String {
        switch self {
        case .claude: ".claude"
        case .codex: ".codex"
        case .openCode: ".config/opencode"
        case .pi: ".pi"
        case .gemini: ".gemini"
        }
    }

    func isFound(in home: URL) -> Bool {
        let kept = (try? FileManager.default.contentsOfDirectory(atPath: home.appendingPathComponent(folder).path)) ?? []
        return kept.contains { $0 != Self.skillsName }
    }

    static func found(in home: URL) -> [Agent] {
        allCases.filter { $0.isFound(in: home) }
    }
}
