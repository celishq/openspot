import XCTest
@testable import OpenspotCore

@MainActor
class AttachmentCase: PanelCase {
    override func setUp() async throws {
        try await super.setUp()
        try copyClient()
        takeCalls()
        host.frontApp = MacApp(id: "com.apple.Safari", pid: 1)
    }

    func source(_ name: String = "tab", waits: Bool = false, adds words: String?) throws {
        let wait = waits ? releaseWait(steps: nil) + "\n" : ""
        let add = words.map { "'\(client.path)' attachment add \($0) 2>> '\(path("errors"))'; echo $? >> '\(path("done"))'" } ?? "echo 0 >> '\(path("done"))'"
        try TestSpot(toml: "title = '\(name)'\nuses = { attachment = '' }\n\n[on]\n\"openspot.panel.open\" = true", body: """
        case "$1" in
          show) echo show >> '\(path("\(name)-log"))'; \(wait)\(add) ;;
        esac
        """).write(to: spots.spotFile(name))
    }

    var cli: String {
        "'\(client.path)'"
    }

    func pickSource(_ name: String = "tab", app: String = "^com\\.apple\\.Safari$", waits: Bool = false, runs body: String) throws {
        let wait = waits ? releaseWait(steps: nil) + "\n" : ""
        try script(name, toml: "title = '\(name)'\nuses = { attachment = '', context = '' }\n\n[on]\n\"openspot.attachment.pick\" = '\(app)'", """
        case "$1" in
          openspot.attachment.pick) echo pick >> '\(path("\(name)-log"))'; \(wait)\(body); echo $? >> '\(path("done"))' ;;
        esac
        """)
    }

    func taker(_ name: String = "keep", detail: String? = nil, takes kinds: String) throws {
        let words = kinds.split(separator: ",").map { $0.trimmingCharacters(in: CharacterSet(charactersIn: " '")) }
        let values = words.filter { $0 == "url" || $0 == "text" }
        let files = words.filter { !values.contains($0) }.map { "'\($0)'" }
        let actions = values.map { "[actions.\($0)]\ntitle = '\(name)'\noffers = ['attachments']\ninputs.\($0) = { type = '\($0)', required = true }\ninputs.title = 'text'\n" }
        let line = detail.map { "detail = '\($0)'\n" } ?? ""
        let drop = files.isEmpty ? "" : "\n[actions.drop]\ntitle = 'Open in \(name)'\ntakes = [\(files.joined(separator: ", "))]\ninputs.file = { type = '[file]', required = true }"
        try script(name, toml: "title = '\(name)'\n\(line)\n\(actions.joined(separator: "\n"))\(drop)", """
        case "$1" in
          show) printf 'text=x\\nvalue=\(name)\\n' ;;
          drop|url|text) grep '^input\\.' >> '\(path("\(name)-drops"))' ;;
        esac
        """)
    }

    func witness() throws {
        try script("witness", toml: "title = 'Witness'\n\n[on]\n\"openspot.panel.open\" = true", """
        case "$1" in
          show) echo show >> '\(path("witness-log"))'; printf 'text=x\\nvalue=Witness\\n' ;;
        esac
        """)
    }

    var actions: [String] {
        model.menu?.shown.map(\.title) ?? []
    }

    func pressReturn() {
        _ = model.handleKey(ActionKey(name: "return"))
    }

    func pressAction(_ title: String) throws {
        model.pressMenu(row: try XCTUnwrap(model.menu?.shown.firstIndex { $0.title == title }, "no action \(title)"))
    }

    func rows(of words: String, in names: [String]) async throws -> [String] {
        for name in names {
            let copy = spots.appendingPathComponent("\(name).spot")
            try FileManager.default.copyItem(at: Repo.spot(name), to: copy)
            for file in try FileManager.default.contentsOfDirectory(atPath: copy.path) {
                try FileManager.default.setAttributes([.creationDate: Date(timeIntervalSince1970: 1_700_000_000)], ofItemAtPath: copy.appendingPathComponent(file).path)
            }
        }
        try source(adds: words)
        await openPanel()
        try await wait("the value of the chip") { self.chips.first?.value != nil }
        XCTAssertTrue(model.handleKey(ActionKey(name: "tab")))
        return actions
    }

    var chips: [AttachmentChip] {
        model.attachments.stack.chips
    }

}
