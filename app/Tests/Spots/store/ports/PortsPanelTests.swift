import XCTest
@testable import OpenspotCore

@MainActor
final class PortsPanelTests: PanelCase {
    private var started: [Process] = []

    private var tools: URL {
        folder.appendingPathComponent("tools")
    }

    override func setUpFolder() throws {
        try FileManager.default.createDirectory(at: tools, withIntermediateDirectories: true)
        let tool = { (name: String, body: String) in try "#!/bin/sh\n\(body)\n".writeScript(to: self.tools.appendingPathComponent(name)) }
        try tool("lsof", "case \"$*\" in *cwd*) cat '\(folder.path)/folders' ;; *) cat '\(folder.path)/listens' ;; esac")
        try tool("ps", "case \"$*\" in -xo*) cat '\(folder.path)/processes' ;; -ww*) cat '\(folder.path)/commands' ;; *) exec /bin/ps \"$@\" ;; esac")
        try tool("docker", "case $1 in stop) echo \"$*\" > '\(folder.path)/stopped'; : > '\(folder.path)/containers' ;; *) cat '\(folder.path)/containers' ;; esac")
        for name in ["listens", "processes", "commands", "folders", "containers"] { try write([], to: name) }
    }

    override func runs(files: AppPlaces) -> SpotRuns {
        let host = host!
        let environment = runEnvironment.merging(["PATH": tools.path + ":/usr/bin:/bin:/usr/sbin"]) { _, new in new }
        return SpotRuns(environment: environment, clock: runClock, stopPause: stopPause, prepare: { await host.prepare($0, glyphs: $1) }, timers: folder.appendingPathComponent("config/timers.json"))
    }

    override func tearDown() async throws {
        for process in started where process.isRunning {
            kill(process.processIdentifier, SIGKILL)
            process.waitUntilExit()
        }
        try await super.tearDown()
    }

    private func write(_ lines: [String], to name: String) throws {
        try lines.map { $0 + "\n" }.joined().write(to: folder.appendingPathComponent(name), atomically: true, encoding: .utf8)
    }

    private func listen(_ servers: [(pid: Int32, port: String, path: String, command: String, folder: String)]) throws {
        try write(servers.flatMap { ["p\($0.pid)", "n\($0.port)"] }, to: "listens")
        try write(servers.map { "\($0.pid) 1 1.0 2048 01:00:00 \($0.path)" }, to: "processes")
        try write(servers.map { "\($0.pid) \($0.command)" }, to: "commands")
        try write(servers.flatMap { ["p\($0.pid)", "n\($0.folder)"] }, to: "folders")
    }

    private func start(_ script: String) throws -> Process {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/sh")
        process.arguments = ["-c", script]
        let ready = Pipe()
        process.standardOutput = ready
        try process.run()
        _ = ready.fileHandleForReading.readData(ofLength: 1)
        started.append(process)
        return process
    }

    private func install() async throws {
        try FileManager.default.copyItem(at: Repo.spot("ports"), to: spots.appendingPathComponent("ports.spot"))
        takeCalls()
        await openPanel()
    }

    private func open() async throws {
        try await install()
        model.press("ports")
        try await wait("the ports") { !self.titles.isEmpty && self.model.runsByID["ports"]?.calls.isEmpty == true && !self.model.runs.isShowing }
    }

    private func stop(_ title: String) throws {
        let entry = try XCTUnwrap(model.openEntry)
        let item = try XCTUnwrap(model.openItems?.shown.first { $0.title == title })
        model.run(try XCTUnwrap(entry.spot.frameActions.first { $0.id == "stop" }), on: SpotsModel.Target(entry: entry, item: item))
        model.toasts.dismiss(try XCTUnwrap(model.toasts.queue.first { $0.note.fix == .wait }).id)
    }

    func testTheSheetGroupsPortsByProjectAndHidesThoseOfMacOS() async throws {
        let site = homeFolder.appendingPathComponent("Developer/site")
        try FileManager.default.createDirectory(at: site.appendingPathComponent(".git"), withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: site.appendingPathComponent("web"), withIntermediateDirectories: true)
        try listen([
            (41, "127.0.0.1:3000", "/opt/tools/bin/node", "node \(site.path)/node_modules/.bin/next dev --turbo", site.path + "/web"),
            (42, "*:6379", "/opt/tools/bin/redis-server", "redis-server *:6379", "/opt/tools/var"),
            (43, "*:5000", "/System/Library/CoreServices/ControlCenter.app/Contents/MacOS/ControlCenter", "ControlCenter", "/")
        ])

        try await open()

        XCTAssertEqual(titles, [":3000", ":6379"])
        XCTAssertEqual(model.openItems?.shown.map(\.subtitle), ["next dev", "redis-server, Network"])
        XCTAssertEqual(model.runsByID["ports"]?.state.subtitle, "2 open")
        XCTAssertEqual(model.openItems.map { Set($0.sectionStarts.values) }, ["site", "Other"])
    }

    func testWorkersThatShareAPortAreOneRow() async throws {
        try listen([
            (51, "*:8000", "/opt/tools/bin/gunicorn", "gunicorn app", "/"),
            (52, "*:8000", "/opt/tools/bin/gunicorn", "gunicorn app", "/")
        ])
        try write(["51 1 1.0 2048 01:00 /opt/tools/bin/gunicorn", "52 51 1.0 2048 01:00 /opt/tools/bin/gunicorn"], to: "processes")

        try await open()

        XCTAssertEqual(titles, [":8000"])
        XCTAssertEqual(model.openItems?.shown.first?.number?.text, "1 min, 4 MB")
    }

    func testAColonAndDigitsFindAPortInTheSearch() async throws {
        try listen([
            (41, "127.0.0.1:3000", "/opt/tools/bin/node", "node server.js", "/"),
            (42, "127.0.0.1:8080", "/opt/tools/bin/node", "node api.js", "/")
        ])
        try await install()

        model.search(":3000")
        try await wait("the port") { self.model.visible.first?.id == "ports\n3000-41" }
        XCTAssertFalse(model.visible.contains { $0.id == "ports\n8080-42" })

        model.search(":4000")
        try await wait("the free port") { self.model.visible.first?.id == "ports\nnone" }
    }

    private func listenWithMacOS() throws {
        try listen([
            (41, "127.0.0.1:5173", "/opt/tools/bin/node", "node server.js", "/"),
            (43, "*:5000", "/System/Library/CoreServices/ControlCenter.app/Contents/MacOS/ControlCenter", "ControlCenter", "/")
        ])
    }

    private var found: [String] {
        model.visible.map(\.id).filter { $0.hasPrefix("ports\n") }
    }

    func testTheSearchShowsAPortOfMacOSOnlyByItsWholeNumber() async throws {
        try listenWithMacOS()
        try await install()

        model.search(":")
        try await wait("your port alone") { self.found == ["ports\n5173-41"] }

        model.search(":5000")
        try await wait("the port of macOS") { self.found == ["ports\n5000-43"] }

        model.search(":50")
        try await wait("no port") { self.found == ["ports\nnone"] }
    }

    func testTheSettingShowsThePortsOfMacOSInTheSearch() async throws {
        try listenWithMacOS()
        try await install()
        let set = try await callApp(["setting", "set", "--spot", "ports", "macos", "true"])
        XCTAssertEqual(set, CommandAnswer())

        model.search(":")

        try await wait("both ports") { self.found == ["ports\n5000-43", "ports\n5173-41"] }
    }

    func testTheActionTurnsTheSettingOnAndOff() async throws {
        try BuiltClient.copy(to: tools.appendingPathComponent("openspot"))
        try listenWithMacOS()
        try await open()
        XCTAssertEqual(titles, [":5173"])
        let turn = {
            let entry = try XCTUnwrap(self.model.openEntry)
            self.model.run(try XCTUnwrap(entry.spot.frameActions.first { $0.id == "macos" }), on: SpotsModel.Target(entry: entry, item: nil))
        }

        try turn()
        try await wait("the port of macOS") { self.titles == [":5173", ":5000"] && self.model.runsByID["ports"]?.calls.isEmpty == true }
        let on = try await callApp(["setting", "get", "--spot", "ports", "macos"])
        XCTAssertEqual(on.output.trimmingCharacters(in: .whitespacesAndNewlines), "true")

        try turn()
        try await wait("your port alone") { self.titles == [":5173"] }
    }

    func testReturnOpensThePageOfAServerAlsoWithAProjectsFolder() async throws {
        try listen([(41, "127.0.0.1:3000", "/opt/tools/bin/node", "node server.js", "/")])
        try await open()
        let opened = Acts()
        takeCalls(mac: Mac(openFiles: { urls in urls.forEach { opened.keep($0.absoluteString) } }))
        _ = try await callApp(["setting", "set", "projects", homeFolder.path, "--spot", "ports"])

        model.pick(try XCTUnwrap(model.openItems?.shown.first), of: try XCTUnwrap(model.openEntry))

        try await wait("the page") { opened.all == ["http://localhost:3000"] }
    }

    func testStopEndsOnlyTheServerOfItsPortAndForcesAStubbornOne() async throws {
        let stubborn = try start("trap '' TERM; echo; while :; do sleep 1; done")
        let spared = try start("echo; exec sleep 600")
        try listen([
            (stubborn.processIdentifier, "*:3000", "/opt/tools/bin/node", "node a.js", "/"),
            (spared.processIdentifier, "*:3001", "/opt/tools/bin/node", "node b.js", "/")
        ])
        try await open()

        try stop(":3000")

        try await wait("its end") { !stubborn.isRunning }
        XCTAssertTrue(spared.isRunning)
    }

    func testStopLeavesAProcessThatTookThePortSince() async throws {
        let later = try start("echo; exec sleep 600")
        try listen([(99_999_999, "*:3000", "/opt/tools/bin/node", "node a.js", "/")])
        try await open()
        let entry = try XCTUnwrap(model.openEntry)
        let item = try XCTUnwrap(model.openItems?.shown.first)
        try listen([(later.processIdentifier, "*:3000", "/opt/tools/bin/node", "node b.js", "/")])

        model.run(try XCTUnwrap(entry.spot.frameActions.first { $0.id == "stop" }), on: SpotsModel.Target(entry: entry, item: item))
        model.toasts.dismiss(try XCTUnwrap(model.toasts.queue.first { $0.note.fix == .wait }).id)

        try await wait("the end of the stop") { self.model.runsByID["ports"]?.calls.isEmpty == true && self.model.openItems?.shown.first?.subtitle == "node b.js, Network" }
        XCTAssertTrue(later.isRunning)
    }

    func testAContainerShowsInPlaceOfDockerAndStopsByItsID() async throws {
        try listen([(61, "*:5432", "/Applications/Docker.app/Contents/MacOS/com.docker.backend", "com.docker.backend", "/")])
        try write(["4f1c2a\tshop-db\tpostgres:17\tUp 3 days (healthy)\t0.0.0.0:5432->5432/tcp"], to: "containers")
        try await open()
        XCTAssertEqual(model.openItems?.shown.map(\.subtitle), ["shop-db, Network"])

        try stop(":5432")

        try await wait("the stop") { (try? String(contentsOf: self.folder.appendingPathComponent("stopped"), encoding: .utf8)) == "stop -t 2 4f1c2a\n" }
    }

    func testAContainerShowsAndStopsWhereTheStandardDockerIsOff() async throws {
        try """
        #!/bin/sh
        case $DOCKER_HOST in */.orbstack/*) ;; *) echo "Cannot connect" >&2; exit 1 ;; esac
        case $1 in stop) echo "$*" > '\(folder.path)/stopped'; : > '\(folder.path)/containers' ;; *) cat '\(folder.path)/containers' ;; esac

        """.writeScript(to: tools.appendingPathComponent("docker"))
        try write(["9b7e30\tmailpit\taxllent/mailpit\tUp 2 hours\t127.0.0.1:8025->8025/tcp"], to: "containers")
        try await open()
        XCTAssertEqual(model.openItems?.shown.map(\.subtitle), ["mailpit"])

        try stop(":8025")

        try await wait("the stop") { (try? String(contentsOf: self.folder.appendingPathComponent("stopped"), encoding: .utf8)) == "stop -t 2 9b7e30\n" }
    }
}
