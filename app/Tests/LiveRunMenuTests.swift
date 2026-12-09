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
        try await wait("two live runs past their calls") { self.log("pids").count == 2 && run.calls.filter { $0.isLive && $0.isAct }.count == 2 && run.calls.filter(\.isRunning).isEmpty }
        let entry = try XCTUnwrap(model.entries.first { $0.id == "work" })

        model.openMenu(on: SpotsModel.Target(entry: entry, item: nil))
        XCTAssertEqual(rows.filter { $0 == "Stop Sum up" }.count, 2)
        let first = try XCTUnwrap(rows.firstIndex(of: "Stop Sum up"))
        let stopped = try XCTUnwrap(run.calls.filter { $0.isLive && $0.isAct }.first?.process)
        model.pressMenu(row: first)

        try await wait("the stop of one run") { run.calls.filter { $0.isLive && $0.isAct }.count == 1 && !stopped.isRunning }
        XCTAssertEqual((try? FileManager.default.contentsOfDirectory(atPath: folder.path))?.filter { $0.hasPrefix("term-") }.count, 1)
        FileManager.default.createFile(atPath: path("release"), contents: Data())
        try await wait("the end of the other run") { run.calls.filter { $0.isLive && $0.isAct }.isEmpty }
    }
}
