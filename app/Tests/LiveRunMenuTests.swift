import XCTest
@testable import OpenspotCore

@MainActor
final class LiveRunMenuTests: PanelCase {
    private var rows: [String] {
        model.menu?.shown.map(\.title) ?? []
    }

    func testTheCardMenuShowsEachLiveRunAndItsStopEndsThatRunAlone() async throws {
        try script("work", toml: "title = 'Work'\n[actions.work]\ntitle = 'Sum up'", """
        trap 'touch "\(path("term"))-$$"; exit 0' TERM
        echo $$ >> '\(path("pids"))'
        printf 'out=\\n\\n---\\nend=\\n---\\n'
        n=0; while [ ! -f '\(path("release"))' ] && [ $n -lt 1500 ]; do sleep 0.02; n=$((n + 1)); done
        """)
        await model.reload()
        let run = try XCTUnwrap(model.runsByID["work"])
        let action = CommandAction(id: "work", title: "Sum up", scope: .spot)
        run.run(action, item: nil)
        run.run(action, item: nil)
        try await wait("two live runs past their calls") { self.log("pids").count == 2 && run.processes.filter(\.isAct).count == 2 && run.calls.isEmpty }
        let entry = try XCTUnwrap(model.entries.first { $0.id == "work" })

        model.openMenu(on: SpotsModel.Target(entry: entry, item: nil))
        XCTAssertEqual(rows.filter { $0 == "Stop Sum up" }.count, 2)
        let first = try XCTUnwrap(rows.firstIndex(of: "Stop Sum up"))
        let stopped = try XCTUnwrap(run.processes.filter(\.isAct).first?.script)
        model.pressMenu(row: first)

        try await wait("the stop of one run") { run.processes.filter(\.isAct).count == 1 && !stopped.isRunning }
        XCTAssertEqual((try? FileManager.default.contentsOfDirectory(atPath: folder.path))?.filter { $0.hasPrefix("term-") }.count, 1)
        FileManager.default.createFile(atPath: path("release"), contents: Data())
        try await wait("the end of the other run") { run.processes.filter(\.isAct).isEmpty }
    }

    func testAnOpenCardMenuDropsTheStopRowOfARunThatEnds() async throws {
        try script("work", toml: "title = 'Work'\n[actions.work]\ntitle = 'Sum up'", """
        echo $$ >> '\(path("pids"))'
        printf 'out=\\n\\n---\\nend=\\n---\\n'
        n=0; while [ ! -f '\(path("release"))'-$$ ] && [ $n -lt 1500 ]; do sleep 0.02; n=$((n + 1)); done
        """)
        await model.reload()
        let run = try XCTUnwrap(model.runsByID["work"])
        let action = CommandAction(id: "work", title: "Sum up", scope: .spot)
        run.run(action, item: nil)
        run.run(action, item: nil)
        try await wait("two live runs past their calls") { self.log("pids").count == 2 && run.processes.filter(\.isAct).count == 2 && run.calls.isEmpty }
        let entry = try XCTUnwrap(model.entries.first { $0.id == "work" })
        model.openMenu(on: SpotsModel.Target(entry: entry, item: nil))
        XCTAssertEqual(rows.filter { $0 == "Stop Sum up" }.count, 2)

        FileManager.default.createFile(atPath: path("release") + "-" + (log("pids").first ?? ""), contents: Data())

        try await wait("one stop row") { self.rows.filter { $0 == "Stop Sum up" }.count == 1 }
        for pid in log("pids") { FileManager.default.createFile(atPath: path("release") + "-" + pid, contents: Data()) }
        try await wait("the end of the other run") { run.processes.filter(\.isAct).isEmpty }
    }

    func testTheCardMenuStopsAServerWhoseFirstWordWasARead() async throws {
        let client = folder.appendingPathComponent("A.app/Contents/Helpers/openspot")
        try BuiltClient.copy(to: client)
        takeCalls()
        try script("trend", toml: "title = 'Trend'\n[on]\n\"openspot.panel.open\" = true", """
        PATH='\(client.deletingLastPathComponent().path)':$PATH
        echo $$ >> '\(path("pids"))'
        . "$OPENSPOT_SH"
        main() { printf 'text=t\\nvalue=1\\n'; }
        openspot_calls main "$@"
        """)
        await model.reload()
        let run = try XCTUnwrap(model.runsByID["trend"])
        model.panelWillShow()
        try await wait("the server past its first word") { run.serving != nil && run.calls.isEmpty }
        let pid = try XCTUnwrap(Int32(log("pids").first ?? ""))
        let entry = try XCTUnwrap(model.entries.first { $0.id == "trend" })

        model.openMenu(on: SpotsModel.Target(entry: entry, item: nil))
        let stop = try XCTUnwrap(rows.firstIndex(of: "Stop Trend"))
        model.pressMenu(row: stop)

        try await wait("the end of the server") { kill(pid, 0) != 0 && run.serving == nil }
    }
}
