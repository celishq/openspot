import Foundation

struct AgentSkill: Equatable, Sendable {
    static let name = "openspot"
    static let fileName = "SKILL.md"
    private static let harmless = ["guide *", "prompt *", "check spot *", "spot list", "spot log *", "spot new *", "spot open *", "panel top *"]

    let folder: URL
    let spots: URL
    let checks: URL
    let core: URL?
    let command: String

    init(places: AppPlaces, command: String) {
        folder = places.skills.appendingPathComponent(Self.name, isDirectory: true)
        spots = places.spots.url
        checks = places.checks
        core = places.spots.core
        self.command = command
    }

    private var quoted: String {
        AgentPrompt.quoted(command)
    }

    private var tools: [String] {
        ["Edit(/\(spots.path)/**)"] + ([spots, checks] + [core].compactMap { $0 }).map { "Read(/\($0.path)/**)" } + Self.harmless.map { "Bash(\(quoted) \($0))" } + ["Bash(chmod +x *)"]
    }

    var text: String {
        """
        ---
        name: \(Self.name)
        description: Builds, changes and fixes spots, the small tools on the panel of Openspot, a launcher for the Mac. Use it when the person asks for a spot, names a spot of theirs, or wants something to show or run in Openspot, such as "make a spot that shows my open pull requests". Do not use it for other code, scripts or Mac apps.
        allowed-tools:
        \(tools.map { "  - \($0)" }.joined(separator: "\n"))
        ---

        # Openspot

        A spot is a folder with a `spot.toml` and a program. Openspot runs the program and shows what it prints.

        Run each command on its own, with its full path in quotes as written here, and change files with your file tools, so that none of it needs an approval.

        ## Make a spot

        Run `\(quoted) prompt new "<what the person wants, in their words>"`, and follow what it prints.

        ## Change or fix a spot

        1. Run `\(quoted) spot list` to find its ID.
        2. Run `\(quoted) prompt change <id> "<the change, in their words>"`, and follow what it prints.

        A spot that comes with Openspot takes no change. Offer to make one of the person's own.

        """
    }

    func write() throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try text.write(to: folder.appendingPathComponent(Self.fileName), atomically: true, encoding: .utf8)
    }

    func remove() throws {
        guard FileManager.default.fileExists(atPath: folder.path) else { return }
        try FileManager.default.removeItem(at: folder)
    }
}
