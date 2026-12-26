import Foundation

public struct SpotPrompt: Equatable, Sendable {
    public let folder: URL
    public let references: [URL]
    public let app: String

    public init(folder: URL, references: [URL], app: String) {
        self.folder = folder
        self.references = references
        self.app = app
    }

    public init(places: AppPlaces) {
        self.init(folder: places.spots.url, references: [places.spots.core].compactMap { $0 }, app: Self.command())
    }

    public static func command(of app: String = Bundle.main.executablePath ?? "openspot") -> String {
        let contents = URL(fileURLWithPath: app).deletingLastPathComponent().deletingLastPathComponent()
        let client = contents.appendingPathComponent("Helpers/openspot").path
        return FileManager.default.isExecutableFile(atPath: client) ? client : app
    }

    public static let copied = "Prompt copied. Paste it into your agent."
    static let wordsNeeded = "Say what the spot should do, such as `openspot prompt new show the weather in Kyiv`."
    static let finishNew = "Choose a short name and sensible defaults yourself, and build it to the end."
    static let finishChange = "Make the change to the end, and keep what already works."
    static let review = "Find what works poorly in this spot, such as a call that fails, a slow answer, work while the panel is hidden or a card that looks wrong, and fix it. If nothing does, change nothing and tell me why."
    static let simplest = "Build it the simplest way that does it, as the guide's Choose how to build it says. If you take a way past a shell script, tell me why."
    static let loadAgain = "Make Openspot load this spot again, and keep what it does."

    public func building(_ description: String) -> String {
        AgentPrompt(
            app: app,
            task: "Build a new spot that does what my request says.",
            place: place + ["Make the spot in a new folder of the spots folder."],
            reading: reading,
            finish: Self.finishNew,
            rules: rules(for: "<id>", opening: "panel top <id> --select"),
            request: description
        ).text
    }

    public func changing(_ file: URL, wish: String? = nil, failure: String? = nil, faults: [String] = [], evidence: SpotEvidence? = nil) -> String {
        let fault = faults.isEmpty ? nil : "Openspot does not load this spot, and says:\n" + faults.joined(separator: "\n") + "\n" + Self.loadAgain
        let facts = [fault, failure.map { "Its last call failed, and said: \($0)" }, evidence?.text].compactMap { $0 }
        return brief(of: file, task: "Change this spot as my request says.", facts: facts, request: wish ?? (fault == nil ? evidence?.goal ?? Self.review : Self.loadAgain))
    }

    func readChange(of file: URL, id: String, wish: String?, failure: String?, faults: [String] = [], runs: SpotRuns?, stats: URL) async -> String {
        changing(file, wish: wish, failure: failure, faults: faults, evidence: await SpotEvidence.read(of: id, runs: runs, stats: stats, app: app))
    }

    private func brief(of file: URL, task: String, facts: [String], request: String) -> String {
        let id = SpotID(file: file, manifest: Manifest(beside: file)).description
        return AgentPrompt(
            app: app,
            task: task,
            place: place + ["The spot \(id) is in \(file.deletingLastPathComponent().path), and its main file is \(file.path)."],
            reading: ["Read each file of the spot.", "Run \(quoted) spot log \(id). It prints the last calls that Openspot made to it."] + facts + reading,
            finish: Self.finishChange,
            rules: rules(for: id, opening: "spot open \(id) --select"),
            request: request
        ).text
    }

    private var quoted: String {
        AgentPrompt.quoted(app)
    }

    private var place: [String] {
        [
            "The spots folder is \(folder.path). Write straight into it. Openspot loads a spot when one of its files changes, checks it and draws it.",
            "A sandbox may stop each command that starts a spot or reaches the app, such as \(quoted) spot run or \(quoted) render. Then work with \(quoted) check spot and \(quoted) spot log, which only read files."
        ]
    }

    private var reading: [String] {
        let close = references.isEmpty ? [] : ["Find a spot that does something close in \(references.map(\.path).joined(separator: " or ")), and read it."]
        return [
            "Run \(quoted) guide build-and-check-a-spot, and follow it.",
            "Run \(quoted) guide for the map of the guide. Print only the parts that the request needs: a page or a page/section by its address, and \(quoted) guide <word> for the row of a key, a block, a class or a command."
        ] + close
    }

    private func rules(for id: String, opening: String) -> [String] {
        [
            Self.simplest,
            "Give it 2 to 4 samples of made-up data, as the guide's Show it in the Store says.",
            "After each change, run \(quoted) check spot \(id). It waits for the check of your last change, then prints each fault and the path of each picture. It's done when that prints No faults, and the card, the sheet and each sample look right in the pictures.",
            "At the end, run \(quoted) \(opening), unless a sandbox stops it, and tell me what the spot runs on my Mac."
        ]
    }

    func copy(_ text: String, base: [String: String]? = nil) async throws -> String {
        _ = try await ScriptProcess.output(url: URL(fileURLWithPath: "/usr/bin/env"), arguments: ["LC_ALL=en_US.UTF-8", "pbcopy"], input: text, base: base)
        return Self.copied
    }
}
