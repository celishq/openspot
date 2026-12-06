import XCTest
@testable import OpenspotCore

@MainActor
final class SpotTypesTests: SpotRunsCase {
    private func types(_ id: String, in spots: URL) async throws -> CommandAnswer {
        let places = AppPlaces.test(["OPENSPOT_CONFIG": folder.appendingPathComponent("config").path, "OPENSPOT_SPOTS": spots.path])
        let api = CommandAPI(mac: Mac(), places: places, runs: nil)
        let work = try XCTUnwrap(api.work(for: CommandRequest(arguments: ["types", id], folder: spots.path), input: { "" }))
        return await work()
    }

    private func write(_ text: String, to url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try text.write(to: url, atomically: true, encoding: .utf8)
    }

    private var tsc: URL? {
        let paths = ["/opt/homebrew/bin", "/usr/local/bin"] + (TestEnvironment.values["PATH"] ?? "").split(separator: ":").map(String.init)
        return paths.map { URL(fileURLWithPath: $0).appendingPathComponent("tsc") }.first { FileManager.default.isExecutableFile(atPath: $0.path) }
    }

    private func check(_ file: URL, with tsc: URL) async throws -> String {
        let flags = "--noEmit --allowJs --checkJs --strict --target es2022 --module es2022 --moduleResolution bundler --lib es2022"
        return try await ScriptProcess.output(url: URL(fileURLWithPath: "/bin/sh"), arguments: ["-c", "\"$0\" \(flags) \"$1\"; echo \"exit=$?\"", tsc.path, file.path], limit: 300, base: TestEnvironment.values)
    }

    func testTheDeclarationsOfAJSSpotPassItsHandlersAndFailAnUndeclaredInput() async throws {
        guard let tsc else { throw XCTSkip("tsc is not installed on this Mac.") }
        try write(("[actions.pick]\ninputs.when = 'text'\noutputs.until = { type = 'date', required = true }").naming(main: "picker.sh"), to: folder.appendingPathComponent("picker.spot/spot.toml"))
        try "#!/bin/sh\nprintf 'out=\\nuntil=2026-11-23\\n'\n".writeScript(to: folder.appendingPathComponent("picker.spot/picker.sh"))
        let toml = """
        uses = { timer = "", clipboard = "" }
        [settings]
        step = { type = "number", default = "1" }
        [actions.snooze]
        inputs.url = { type = "url", required = true }
        outputs.until = "date"
        [actions.wake]
        inputs.url = "url"
        [events.snoozed]
        url = { type = "url", required = true }
        until = "date"
        [bindings]
        picker = { spot = "picker" }
        [on]
        command = ["snooze"]
        """
        try write((toml).naming(main: "snoozer.js"), to: folder.appendingPathComponent("snoozer.spot/spot.toml"))
        let spot = folder.appendingPathComponent("snoozer.spot/snoozer.js")
        try write("export default {}", to: spot)

        let answer = try await types("snoozer", in: folder)

        XCTAssertEqual(answer.code, 0, answer.errors)
        XCTAssertEqual(answer.output, folder.appendingPathComponent("snoozer.spot/openspot.d.ts").path + "\n")
        try write("""
        export default /** @satisfies {import("./openspot").Handlers} */ ({
          async snooze({ url }, env) {
            const picked = await env.picker.pick({ when: "soon" })
            if (!picked) return
            await env.timer.add(picked.until, "wake", { url })
            await env.emit("snoozed", { url, until: picked.until })
            await env.clipboard.read()
            return { until: picked.until }
          },
          async wake({ url }) { return `text=${url}\\nvalue=${url}\\n` },
          async command({ "openspot.name": name, "openspot.text": text }, env) { return `text=${name}\\nvalue=${text} ${env.settings.step + 1}\\n` },
          async show(input, env) { return [...env.words("w", "Words", "Detail", { parent: "list" }), ...env.group("g", "Group"), ...env.item({ item: "a", title: "A" }, "Open")] },
        })
        """, to: spot)
        let wrong = folder.appendingPathComponent("wrong.js")
        try write("""
        export default /** @satisfies {import("./snoozer.spot/openspot").Handlers} */ ({
          async snooze({ uri }) { return { until: uri } },
        })
        """, to: wrong)

        let passed = try await check(spot, with: tsc)
        let failed = try await check(wrong, with: tsc)

        XCTAssertTrue(passed.hasSuffix("exit=0\n"), passed)
        XCTAssertFalse(failed.hasSuffix("exit=0\n"), failed)
        XCTAssertTrue(failed.contains("'uri'"), failed)
    }

    func testTheDeclarationsGiveShowTheEventThatAskedForIt() async throws {
        guard let tsc else { throw XCTSkip("tsc is not installed on this Mac.") }
        try write(("[on]\n\"openspot.panel.open\" = true\nsearch = true").naming(main: "warm.js"), to: folder.appendingPathComponent("warm.spot/spot.toml"))
        let spot = folder.appendingPathComponent("warm.spot/warm.js")
        try write("export default {}", to: spot)

        let answer = try await types("warm", in: folder)

        XCTAssertEqual(answer.code, 0, answer.errors)
        try write("""
        export default /** @satisfies {import("./openspot").Handlers} */ ({
          show({ "openspot.event": event }) { return event === "openspot.panel.open" ? "text=warm\\n" : "text=cold\\n" },
          search({ "openspot.query": text, "openspot.alt": alt }) { return [text, ...(alt ?? [])].map((word) => ({ title: word })) },
        })
        """, to: spot)
        let checked = try await check(spot, with: tsc)
        XCTAssertTrue(checked.hasSuffix("exit=0\n"), checked)
    }

    func testTheTypesOfTheCommandsOfEveryUseCompile() async throws {
        let uses = SpotUse.allCases.filter { $0 != .account }.map { "\($0.rawValue) = ''" }.joined(separator: ", ")
        let toml = "uses = { \(uses) }\n[actions.go]\ninputs.when = 'text'\n"
        try write((toml).naming(main: "every.js"), to: folder.appendingPathComponent("every.spot/spot.toml"))
        let script = folder.appendingPathComponent("every.spot/every.js")
        try write("""
        export default /** @satisfies {import("./openspot").Handlers} */ ({
          async go(input, env) {
            await env.window.move(["0", "0", "1/2", 1])
            await env.theme.rename("dark", "night")
            await env.reminders.done("x", "false")
          },
        })
        """, to: script)
        let typed = try await types("every", in: folder)

        XCTAssertEqual(typed.code, 0, typed.errors)
        if let tsc {
            let checked = try await check(script, with: tsc)
            XCTAssertTrue(checked.hasSuffix("exit=0\n"), checked)
        }
    }

    func testTheViewsOfASpotGetTheTypesOfAViewBesideThem() async throws {
        let spot = folder.appendingPathComponent("week.spot")
        try write("views = ['views/week.swift']\n".naming(main: "week.sh"), to: spot.appendingPathComponent("spot.toml"))
        try "#!/bin/sh\n".writeScript(to: spot.appendingPathComponent("week.sh"))
        try write("import SwiftUI\n", to: spot.appendingPathComponent("views/week.swift"))

        let answer = try await types("week", in: folder)

        XCTAssertEqual(answer.code, 0, answer.errors)
        let typed = spot.appendingPathComponent("views/Openspot.swift")
        XCTAssertEqual(answer.output, typed.path + "\n")
        XCTAssertEqual(try String(contentsOf: typed, encoding: .utf8), SpotTypes.views)
    }

    func testASpotThatIsNoJSAndHasNoViewsHasNoTypes() async throws {
        try write("".naming(main: "plain.sh"), to: folder.appendingPathComponent("plain.spot/spot.toml"))
        try "#!/bin/sh\n".writeScript(to: folder.appendingPathComponent("plain.spot/plain.sh"))

        let answer = try await types("plain", in: folder)

        XCTAssertEqual(answer.code, 1)
        XCTAssertTrue(answer.errors.contains("Plain is no .js spot and has no views, so it has no types to write."), answer.errors)
    }
}
