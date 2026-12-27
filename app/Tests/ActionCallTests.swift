import XCTest
@testable import OpenspotCore

@MainActor
final class ActionCallTests: SpotRunsCase {
    private let marker = "MARKER-a91d"

    private static let toml = """
    [settings]
    token = "secret"
    city = { type = "text", default = "Paris" }

    [actions.make]
    outputs.code = { type = "number", required = true }

    [actions.take]
    outputs.took = "text"
    inputs.code = { type = "number", required = true }
    inputs.size = { type = "choice", options = ["s", "m"], default = "m" }

    [actions.wrong]
    outputs.code = "number"

    [actions.broken]
    """

    private enum Mode: CaseIterable {
        case once, stay, inline
    }

    private func text(_ name: String) -> String {
        (try? String(contentsOfFile: path(name), encoding: .utf8)) ?? ""
    }

    private func spot(_ mode: Mode = .once) throws -> SpotRun {
        switch mode {
        case .once, .stay:
            try script("\(mode)", toml: (mode == .stay ? "stay = true\n" : "") + Self.toml, """
            . "$OPENSPOT_SH"
            main() {
              echo "$1" >> '\(path("called-\(mode)"))'
              openspot_input > '\(path("stdin"))'
              case "$1" in
                make) printf 'out=\\ncode=42\\n' ;;
                take) printf 'out=\\ntook=%s %s\\n' "$(value code)" "$(value size)" ;;
                wrong) printf 'out=\\ncode=many\\n' ;;
                broken) printf 'error=The disk is full\\n' ;;
              esac
            }
            openspot_serve main "$@"
            """)
        case .inline:
            let url = folder.spotFile("\(mode)", extension: "js")
            try """
            export default {
              make() { return { code: 42 } },
              take({ code, size }) { return { took: `${code} ${size}` } },
              wrong() { return { code: "many" } },
              broken() { return "error=The disk is full\\n" },
            }
            """.writeInline(to: url, toml: Self.toml)
        }
        return try sheet("\(mode)")
    }

    func testAnActionTakesAnInputReadFromTheRealOutputOfAnotherInEachMode() async throws {
        for mode in Mode.allCases {
            let sheet = try spot(mode)

            let made = try await sheet.call("make")
            let took = try await sheet.call("take", inputs: made)

            XCTAssertEqual(made, [TextBlock.Field(key: "code", value: "42")], "\(mode)")
            XCTAssertEqual(took, [TextBlock.Field(key: "took", value: "42 m")], "\(mode)")
            if mode == .once { XCTAssertTrue(text("stdin").contains("input.code=42\ninput.size=m\n"), text("stdin")) }
        }
    }

    func testAnInputOfTheWrongTypeOrAMissingRequiredOneFailsBeforeTheCallInEachMode() async throws {
        for mode in Mode.allCases {
            let sheet = try spot(mode)

            for inputs in [[TextBlock.Field(key: "code", value: "many")], [], [.init(key: "code", value: "1"), .init(key: "size", value: "xl")]] {
                do {
                    let took = try await sheet.call("take", inputs: inputs)
                    XCTFail("\(mode) \(inputs) should fail, and gave \(took)")
                } catch {
                    XCTAssertTrue(SpotError.reason(of: error).contains(inputs.last?.key ?? "code"), "\(mode) \(SpotError.reason(of: error))")
                }
            }
            XCTAssertFalse(log("called-\(mode)").contains("take"), "\(mode)")
        }
    }

    func testAnOutputOfTheWrongTypeAndAnErrorInTheRootFailTheCallInEachMode() async throws {
        for mode in Mode.allCases {
            let sheet = try spot(mode)

            for (action, reason) in [("wrong", "code"), ("broken", "The disk is full")] {
                do {
                    let given = try await sheet.call(action)
                    XCTFail("\(mode) \(action) should fail, and gave \(given)")
                } catch {
                    XCTAssertTrue(SpotError.reason(of: error).contains(reason), "\(mode) \(SpotError.reason(of: error))")
                }
            }
        }
    }

    func testAGlobalKeyOnAnActionWithAMissingInputFailsWithALineThatNamesItInEachMode() async throws {
        for mode in Mode.allCases {
            let sheet = try spot(mode)
            var failures: [String] = []
            sheet.onReport = { if case .toast(let note) = $0, note.kind == .failure, note.fix == nil { failures.append(note.words) } }

            sheet.pressKey("take")

            try await wait("the failure of \(mode)") { !failures.isEmpty }
            XCTAssertEqual(failures.count, 1, "\(mode)")
            XCTAssertTrue(failures.first?.hasSuffix("take needs code, which is a number. To ask people for it, \(sheet.spot.name) prints a form when it's missing.") == true, "\(mode) \(failures)")
            XCTAssertFalse(log("called-\(mode)").contains("take"), "\(mode)")
        }
    }

    func testEachCallGetsThePlainSettingsAndNeverASecret() async throws {
        let store = SecretStore(file: folder.appendingPathComponent("secrets.json"))
        try store.keep(marker, key: "token", of: "once")
        runs.secrets = store
        let sheet = try spot()

        _ = try await sheet.call("make")

        XCTAssertTrue(text("stdin").contains("setting.city=Paris\n"), text("stdin"))
        XCTAssertFalse(text("stdin").contains(marker))
        XCTAssertFalse(text("stdin").contains("setting.token"))
    }

    private func pressed(show: String) throws -> SpotRun {
        try script(toml: "[actions.note]\ninputs.value = \"text\"\n\n[actions.join]\ninputs.item = \"text\"", """
        . "$OPENSPOT_SH"
        case "$1" in
          show) printf '\(show)' ;;
          *) printf '%s %s|' "$*" "$(value openspot.value)$(value openspot.item)" >> '\(path("pressed"))' ;;
        esac
        """)
        return try sheet()
    }

    func testAChangeOfAFieldThatNamesAnActionPassesItsValueAsAnInput() async throws {
        let sheet = try pressed(show: "frame=\\nclass=gap-inner\\n\\nfield=note\\nvalue=\\n")
        sheet.open {}
        try await wait("the field") { sheet.panel != nil && !sheet.isShowing }

        sheet.set(try XCTUnwrap(sheet.panel?.parts.first), to: "hello")

        try await wait("the note") { self.text("pressed").contains("note hello|") }
    }

    func testAnActionOnARowThatNamesAnActionPassesTheItemAsAnInput() async throws {
        let sheet = try pressed(show: "text=a\\nvalue=A\\n")
        sheet.open {}
        try await wait("the row") { sheet.list.all.count == 1 && !sheet.isShowing }

        sheet.run(CommandAction(id: "join", title: "Join"), item: try XCTUnwrap(sheet.list.all.first))

        try await wait("the join") { self.text("pressed").contains("join a|") }
    }

    func testAFieldKeepsWhatThePersonTypesWhenThePageIsDrawnAgainAfterItsChange() async throws {
        try script(toml: "", """
        . "$OPENSPOT_SH"
        case "$1" in
          show) echo shown >> '\(path("shows"))'; printf 'frame=\\nclass=gap-inner\\n\\nfield=name\\ntitle=Name\\nvalue=Analytics\\n' ;;
        esac
        """)
        let sheet = try sheet()
        sheet.open {}
        try await wait("the field") { sheet.panel != nil && !sheet.isShowing }

        sheet.set(try XCTUnwrap(sheet.panel?.parts.first { $0.id == "name" }), to: "Home")
        try await wait("the page drawn again") { self.text("shows").split(separator: "\n").count >= 2 && !sheet.isShowing }

        XCTAssertEqual(sheet.panel?.parts.first { $0.id == "name" }?.control, .text("Home", placeholder: nil, isReadOnly: false))
    }
}
