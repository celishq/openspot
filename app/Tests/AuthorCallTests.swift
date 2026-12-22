import XCTest
@testable import OpenspotCore

@MainActor
final class AuthorCallTests: XCTestCase {
    private var root: URL!
    private var places: AppPlaces!
    private var bob: AccountChain!

    private var folder: URL { root.appendingPathComponent("spots/cups.spot", isDirectory: true) }
    private var manifest: String { (try? String(contentsOf: folder.appendingPathComponent("spot.toml"), encoding: .utf8)) ?? "" }

    override func setUp() async throws {
        FakeWeb.answers.withLock { $0 = [:] }
        FakeWeb.asked.withLock { $0 = [] }
        root = try temporaryFolder()
        places = AppPlaces(
            environment: ["OPENSPOT_CONFIG": root.appendingPathComponent("config").path, "OPENSPOT_SPOTS": root.appendingPathComponent("spots").path, "OPENSPOT_REGISTRIES": "handles.test"],
            home: root, defaults: UserDefaults(suiteName: "openspot-authors-\(UUID().uuidString)") ?? .standard, defaultConfig: nil,
            fetch: Fetch(configuration: FakeWeb.configuration)
        )
        bob = try AccountChain.begin(with: DemoAccount.bob.key())
        try places.account.keep(AccountRecord(key: DemoAccount.alice.key(), isBackedUp: true, handle: "alice"))
        try "#!/bin/sh\necho 'title=Cups'\n".writeScript(to: folder.appendingPathComponent("cups.sh"), toml: "title = 'Cups'\n\n[on]\nevery = 60\n")
        let entry = "{\"names\":{\"bob\":\"\(bob.current)\"},\"accounts\":{\"bob\":[\(bob.events.map(\.line).joined(separator: ","))]}}"
        for query in ["name=bob", "account=\(bob.id)"] {
            FakeWeb.answers.withLock { $0["https://handles.test/.well-known/nostr.json?\(query)"] = .init(status: 200, body: Data(entry.utf8), headers: [:]) }
        }
        FakeWeb.answers.withLock { $0["https://handles.test/.well-known/nostr.json?name=nobody"] = .init(status: 404, body: Data(), headers: [:]) }
    }

    private func call(_ words: String...) async throws -> CommandAnswer {
        let api = CommandAPI(mac: Mac(), places: places, app: FakeRunningApp())
        return await (try XCTUnwrap(api.work(for: CommandRequest(arguments: ["author"] + words, folder: root.path))))()
    }

    func testAddSaysWhoseAccountAHandleIsAndWritesItsIDOnlyWithYes() async throws {
        let before = manifest

        let asked = try await call("add", "cups", "@bob")
        XCTAssertEqual(asked.code, 1)
        XCTAssertEqual(asked.errors, "@bob, account \(bob.id), could publish updates of Cups without you. Run `openspot author add cups @bob --yes` to add them.\n")
        XCTAssertEqual(manifest, before)

        let added = try await call("add", "cups", "@bob", "--yes")
        XCTAssertEqual(added.code, 0, added.errors)
        XCTAssertEqual(Manifest(folder: folder).authors, ["bob": bob.id])
        XCTAssertEqual(manifest, before + "\n[authors]\nbob = \"\(bob.id)\"\n")
    }

    func testListSaysWhetherASignedReleaseNamesTheAuthor() async throws {
        _ = try await call("add", folder.path, bob.id, "--yes")

        let before = try await call("list", "cups")
        _ = try await Publication(places: places, account: Account(store: places.account, allows: { _ in true })).sign("cups", into: root.appendingPathComponent("signed"))
        let after = try await call("list", "cups")

        XCTAssertEqual(before.output, "item=\(bob.id)\ntitle=bob\nsigned=false\n\n")
        XCTAssertEqual(after.output, "item=\(bob.id)\ntitle=bob\nsigned=true\n\n")
    }

    func testRemoveLeavesTheFileAsItWasBeforeTheAuthor() async throws {
        let before = manifest
        _ = try await call("add", "cups", "bob", "--yes")

        let removed = try await call("remove", "cups", "@bob")
        let again = try await call("remove", "cups", "@bob")

        XCTAssertEqual(removed.code, 0, removed.errors)
        XCTAssertEqual(manifest, before)
        XCTAssertEqual(again.errors, "Cups has no author @bob. Run `openspot author list` to see each one.\n")
    }

    func testRemoveKeepsTheOtherAuthorsAndTheTablesAfterThem() throws {
        let (one, two) = (String(repeating: "a", count: 64), String(repeating: "b", count: 64))
        try Data("title = \"Cups\"\n\n[authors]\none = \"\(one)\"\ntwo = \"\(two)\"\n\n[on]\nevery = 60\n".utf8).write(to: folder.appendingPathComponent("spot.toml"))

        try Manifest.remove(author: one, in: folder)
        XCTAssertEqual(manifest, "title = \"Cups\"\n\n[authors]\ntwo = \"\(two)\"\n\n[on]\nevery = 60\n")
        try Manifest.remove(author: two, in: folder)
        XCTAssertEqual(manifest, "title = \"Cups\"\n\n[on]\nevery = 60\n")
    }

    func testAnUnknownHandleYourOwnAccountAndATwiceNamedAuthorAreRefused() async throws {
        let mine = try XCTUnwrap(places.account.record()?.account)
        _ = try await call("add", "cups", "bob", "--yes")

        let nobody = try await call("add", "cups", "@nobody", "--yes")
        let me = try await call("add", "cups", mine, "--yes")
        let twice = try await call("add", "cups", "bob", "--yes")

        XCTAssertEqual(nobody.errors, "No account holds the handle nobody@handles.test.\n")
        XCTAssertTrue(me.errors.hasSuffix("is your account, so it can publish Cups already.\n"), me.errors)
        XCTAssertEqual(twice.errors, "@bob is an author of Cups already.\n")
    }

    func testASpotWhoseAuthorsAreNoAccountIDsDoesNotLoad() {
        for text in ["[authors]\nbob = \"@bob\"\n", "authors = \"bob\"\n"] {
            XCTAssertEqual(Manifest(text: text, folder: "cups").fault, Manifest.authorsFault)
        }
    }
}
