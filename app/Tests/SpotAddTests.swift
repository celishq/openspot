import XCTest
@testable import OpenspotCore

final class SpotAddTests: XCTestCase {
    private var root: URL!
    private var spots: URL!

    private var environment: [String: String] {
        ["OPENSPOT_CONFIG": root.path, "OPENSPOT_SPOTS": spots.path, "OPENSPOT_CORE": root.appendingPathComponent("core").path, "PWD": root.path, "PATH": "/usr/bin:/bin", "GIT_CONFIG_GLOBAL": "/dev/null", "GIT_CONFIG_NOSYSTEM": "1"]
    }

    private var lock: SpotLock {
        SpotLock(url: root.appendingPathComponent("spots.lock"))
    }

    override func setUpWithError() throws {
        root = try temporaryFolder(named: "spot-add-\(UUID().uuidString.prefix(8))")
        spots = root.appendingPathComponent("spots")
        try FileManager.default.createDirectory(at: spots, withIntermediateDirectories: true)
    }

    private func answer(_ arguments: [String]) async throws -> CommandAnswer {
        let call = try XCTUnwrap(CommandLineCall(arguments: arguments, environment: environment))
        let work = try XCTUnwrap(CommandAPI(mac: Mac(), places: .test(environment, trash: { try FileManager.default.removeItem(at: $0) })).work(for: call, request: .test(arguments, in: environment)))
        return await work()
    }

    private func repo(_ name: String = "coffee") throws -> GitRepo {
        let repo = try GitRepo(at: root.appendingPathComponent("sources/\(name)"))
        try repo.commit(["coffee.sh": "#!/bin/sh\necho one\n", "spot.toml": "main = 'coffee.sh'\ntitle = 'Coffee'", "README.md": "Coffee\n"])
        return repo
    }

    private func ids() throws -> [String] {
        try SpotsFolder(url: spots).scan().spots.map(\.id)
    }

    private func tea() async throws {
        let folder = root.appendingPathComponent("sources/tea")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try "#!/bin/sh\n".writeScript(to: folder.appendingPathComponent("tea.sh"))
        let added = try await answer(["spot", "add", "sources/tea"])
        XCTAssertEqual(added.code, 0, added.errors)
    }

    func testAllowRecordsTheUseInSpotsLockAndTheScanGivesItToTheSpot() async throws {
        try await tea()

        let answer = try await answer(["spot", "allow", "tea", "clipboard"])

        XCTAssertEqual(answer.code, 0, answer.errors)
        XCTAssertEqual(answer.output, "Allowed tea to use clipboard.\n")
        let entries = try SpotLock.standard(environment: environment).entries()
        XCTAssertEqual(entries.map(\.uses), [[.clipboard]])
        XCTAssertEqual(try SpotsFolder(url: spots).scan().allowing(entries).scripts.map(\.uses), [[.clipboard]])
    }

    func testAnUpdateKeepsAnAllowedUseOutOfWhatItAdds() async throws {
        try await tea()
        _ = try await answer(["spot", "allow", "tea", "clipboard"])
        try "main = 'tea.sh'\nuses = { clipboard = '' }\n".write(to: root.appendingPathComponent("sources/tea/spot.toml"), atomically: true, encoding: .utf8)

        let update = try await answer(["spot", "add", "sources/tea"])

        XCTAssertEqual(update.code, 0, update.errors)
    }

    func testAllowOfASpotThatSpotAddDidNotAddSaysToDeclareTheUse() async throws {
        let answer = try await answer(["spot", "allow", "mint", "clipboard"])

        XCTAssertEqual(answer.code, 1)
        XCTAssertEqual(answer.errors, "`openspot spot add` did not add mint, so spots.lock holds no record of it. Add `clipboard` to `uses` in its spot.toml.\n")
    }

    func testAllowOfASpotThatComesWithOpenspotSaysAnUpdateFixesIt() async throws {
        let core = root.appendingPathComponent("core/mint.spot")
        try FileManager.default.createDirectory(at: core, withIntermediateDirectories: true)
        try "main = 'mint.sh'\n".write(to: core.appendingPathComponent("spot.toml"), atomically: true, encoding: .utf8)
        try "#!/bin/sh\n".writeScript(to: core.appendingPathComponent("mint.sh"))

        let answer = try await answer(["spot", "allow", "mint", "clipboard"])

        XCTAssertEqual(answer.code, 1)
        XCTAssertEqual(answer.errors, "mint comes with Openspot, so its uses change only with an update of Openspot.\n")
    }

    func testAllowNamesAnUnknownUseAndAGrantNeedsTheApp() async throws {
        let unknown = try await answer(["spot", "allow", "tea", "camera"])
        let none = try await answer(["access", "grant", "tea"])

        XCTAssertEqual(unknown.code, 1)
        XCTAssertEqual(unknown.errors, "tea has an unknown use in its uses: camera. Use app, spots, screen, record, windows, paste, calendar, reminders, power, network, context, open, bluetooth, display, apps, overlay, full-access or clipboard-read\n")
        XCTAssertEqual(none.code, 3)
        XCTAssertTrue(none.errors.hasPrefix("`openspot access grant tea` needs the Openspot app"), none.errors)
    }

    func testAGitRepositoryIsClonedIntoAFolderOfItsOwnWithNoGitFolder() async throws {
        let repo = try repo()

        let answer = try await answer(["spot", "add", repo.url.path])

        XCTAssertEqual(answer.code, 0, answer.errors)
        XCTAssertTrue(answer.output.hasPrefix("Added coffee at "), answer.output)
        XCTAssertEqual(try ids(), ["coffee"])
        XCTAssertTrue(FileManager.default.isExecutableFile(atPath: spots.appendingPathComponent("coffee.spot/coffee.sh").path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: spots.appendingPathComponent("coffee.spot/.git").path))
    }

    func testAGitURLAddsAsAPathDoes() async throws {
        let repo = try repo()

        let answer = try await answer(["spot", "add", "file://\(repo.url.path)/.git"])

        XCTAssertEqual(answer.code, 0, answer.errors)
        XCTAssertEqual(try ids(), ["coffee"])
    }

    func testAFolderIsCopied() async throws {
        let folder = root.appendingPathComponent("sources/tea")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try "#!/bin/sh\n".writeScript(to: folder.appendingPathComponent("tea.sh"))

        let answer = try await answer(["spot", "add", "sources/tea"])

        XCTAssertEqual(answer.code, 0, answer.errors)
        XCTAssertEqual(answer.output, "Added tea.\n")
        XCTAssertEqual(try ids(), ["tea"])
        XCTAssertTrue(FileManager.default.fileExists(atPath: folder.appendingPathComponent("tea.sh").path))
    }

    func testAnAddedProgramHasNoQuarantine() async throws {
        let program = root.appendingPathComponent("sources/tea/tea.sh")
        try FileManager.default.createDirectory(at: program.deletingLastPathComponent(), withIntermediateDirectories: true)
        try "main = 'tea.sh'\n".write(to: program.deletingLastPathComponent().appendingPathComponent(Manifest.fileName), atomically: true, encoding: .utf8)
        try "#!/bin/sh\n".write(to: program, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: program.path)
        let mark = "0083;00000000;Safari;"
        XCTAssertEqual(setxattr(program.path, "com.apple.quarantine", mark, mark.utf8.count, 0, 0), 0)

        let answer = try await answer(["spot", "add", "sources/tea"])

        XCTAssertEqual(answer.code, 0, answer.errors)
        XCTAssertEqual(getxattr(spots.appendingPathComponent("tea.spot/tea.sh").path, "com.apple.quarantine", nil, 0, 0, 0), -1)
        XCTAssertGreaterThan(getxattr(program.path, "com.apple.quarantine", nil, 0, 0, 0), 0)
    }

    func testASpotFileIsAdded() async throws {
        let file = root.appendingPathComponent("Cups.spot")
        try SpotPackage(naming: [.init(path: "cups.spot/cups.sh", isExecutable: true, contents: Data("#!/bin/sh\n".utf8))]).proven().zip(to: file)

        let answer = try await answer(["spot", "add", file.path])

        XCTAssertEqual(answer.code, 0, answer.errors)
        XCTAssertEqual(answer.output, "Added cups.\n")
        XCTAssertEqual(try ids(), ["cups"])
    }

    func testASpotThatIsThereAlreadyIsAFaultAndStays() async throws {
        let repo = try repo()
        try FileManager.default.createDirectory(at: spots.appendingPathComponent("coffee.spot"), withIntermediateDirectories: true)
        try "#!/bin/sh\necho mine\n".writeScript(to: spots.appendingPathComponent("coffee.spot/coffee.sh"), toml: "title = 'Mine'")

        let answer = try await answer(["spot", "add", repo.url.path])

        XCTAssertEqual(answer.code, 1)
        XCTAssertEqual(answer.errors, "The spots folder has coffee already. Add `--replace` to move yours to the Trash and take this one.\n")
        XCTAssertEqual(try ids(), ["coffee"])
        XCTAssertEqual(try String(contentsOf: spots.appendingPathComponent("coffee.spot/coffee.sh"), encoding: .utf8), "#!/bin/sh\necho mine\n")
    }

    func testASourceThatGitCannotCloneIsAFaultAndLeavesNothing() async throws {
        let answer = try await answer(["spot", "add", "file://\(root.path)/nothing.git"])

        XCTAssertEqual(answer.code, 1)
        XCTAssertTrue(answer.errors.hasPrefix("Openspot cannot add "), answer.errors)
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: spots.path), [])
    }

    private func remove(_ id: String) throws -> (name: String, discarded: [String]) {
        var discarded: [String] = []
        let trash = root.appendingPathComponent("trash")
        try FileManager.default.createDirectory(at: trash, withIntermediateDirectories: true)
        let entry = try lock.remove(id, from: spots) { url in
            discarded.append(url.lastPathComponent)
            try FileManager.default.moveItem(at: url, to: trash.appendingPathComponent(url.lastPathComponent))
        }
        return (entry.name, discarded)
    }

    func testAStopEndsTheGitOfAnAddAndLeavesNothing() async throws {
        let listener = socket(AF_INET, SOCK_STREAM, 0)
        defer { close(listener) }
        var address = sockaddr_in(sin_len: UInt8(MemoryLayout<sockaddr_in>.size), sin_family: sa_family_t(AF_INET), sin_port: 0, sin_addr: in_addr(s_addr: inet_addr("127.0.0.1")), sin_zero: (0, 0, 0, 0, 0, 0, 0, 0))
        var size = socklen_t(MemoryLayout<sockaddr_in>.size)
        withUnsafeMutablePointer(to: &address) { pointer in
            pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                _ = Darwin.bind(listener, $0, size)
                _ = Darwin.listen(listener, 8)
                _ = getsockname(listener, $0, &size)
            }
        }
        let port = UInt16(bigEndian: address.sin_port)
        let lock = SpotLock(url: root.appendingPathComponent("spots.lock"), environment: environment)
        let adding = Task { [spots] in try await lock.add(.git("git://127.0.0.1:\(port)/coffee"), to: spots!) }
        let connection = await Task.detached { Self.accepted(on: listener) }.value
        XCTAssertGreaterThanOrEqual(connection, 0, "git reached the fake server")

        adding.cancel()

        let isClosed = await Task.detached { Self.closes(connection) }.value
        close(connection)
        XCTAssertTrue(isClosed, "git ended")
        _ = try? await adding.value
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: spots.path), [])
    }

    private static func accepted(on listener: Int32) -> Int32 {
        var watch = pollfd(fd: listener, events: Int16(POLLIN), revents: 0)
        guard poll(&watch, 1, 10_000) == 1 else { return -1 }
        return accept(listener, nil, nil)
    }

    private static func closes(_ connection: Int32) -> Bool {
        var buffer = [UInt8](repeating: 0, count: 4096)
        var watch = pollfd(fd: connection, events: Int16(POLLIN), revents: 0)
        let end = Date().addingTimeInterval(5)
        while Date() < end {
            guard poll(&watch, 1, 100) == 1 else { continue }
            if read(connection, &buffer, buffer.count) <= 0 { return true }
        }
        return false
    }

    func testReplaceTakesAFolderInPlaceOfASpotThatAddDidNotAddAndMovesYoursToTheTrash() async throws {
        try "#!/bin/sh\necho old\n".writeScript(to: spots.appendingPathComponent("tea.spot/tea.sh"), toml: "title = 'Tea'")
        try "mine".write(to: spots.appendingPathComponent("tea.spot/note.txt"), atomically: true, encoding: .utf8)
        try "#!/bin/sh\necho new\n".writeScript(to: root.appendingPathComponent("work/tea.spot/tea.sh"), toml: "title = 'Tea'")

        let refused = try await answer(["spot", "add", "work/tea.spot"])
        let replaced = try await answer(["spot", "add", "work/tea.spot", "--replace", "--yes"])

        XCTAssertEqual(refused.code, 1)
        XCTAssertEqual(refused.errors, "The spots folder has tea already. Add `--replace` to move yours to the Trash and take this one.\n")
        XCTAssertEqual(replaced.code, 0, replaced.errors)
        XCTAssertEqual(try ids(), ["tea"])
        XCTAssertEqual(try String(contentsOf: spots.appendingPathComponent("tea.spot/tea.sh"), encoding: .utf8), "#!/bin/sh\necho new\n")
        XCTAssertFalse(FileManager.default.fileExists(atPath: spots.appendingPathComponent("tea.spot/note.txt").path))
        XCTAssertEqual(try lock.entries().map(\.name), ["tea"])

        try "main = 'tea.sh'\nuses = { network = '' }\n".write(to: root.appendingPathComponent("work/tea.spot/spot.toml"), atomically: true, encoding: .utf8)
        let again = try await answer(["spot", "add", "work/tea.spot", "--replace", "--yes"])

        XCTAssertEqual(again.code, 0, again.errors)
        XCTAssertEqual(try lock.entries().map(\.uses), [[.network]])
    }

    func testReplaceAddsAFolderWhoseIDIsFree() async throws {
        try "#!/bin/sh\n".writeScript(to: root.appendingPathComponent("work/tea.spot/tea.sh"), toml: "title = 'Tea'")

        let added = try await answer(["spot", "add", "work/tea.spot", "--replace", "--yes"])

        XCTAssertEqual(added.code, 0, added.errors)
        XCTAssertEqual(added.output, "Added tea.\n")
        XCTAssertEqual(try ids(), ["tea"])
    }

    func testReplaceNeedsASourceAndKeepBothTakesNoFolder() {
        XCTAssertFalse(CommandLineCall(arguments: ["spot", "add", "--replace"], environment: environment)?.value is SpotCall)
        XCTAssertFalse(CommandLineCall(arguments: ["spot", "add", "work/tea.spot", "--keep-both"], environment: environment)?.value is SpotCall)
    }

    func testRemoveMovesTheWholeFolderOfAnAddedSpotToTheTrash() async throws {
        let repo = try repo()
        _ = try await answer(["spot", "add", repo.url.path])

        let removed = try remove("coffee")

        XCTAssertEqual(removed.name, "coffee")
        XCTAssertEqual(removed.discarded, ["coffee.spot"])
        XCTAssertEqual(try ids(), [])
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: spots.path), [])
        XCTAssertEqual(try lock.entries(), [])
    }

    func testAFolderThatCannotBeCopiedWholeLeavesNothing() async throws {
        let folder = root.appendingPathComponent("sources/tea")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try "#!/bin/sh\n".writeScript(to: folder.appendingPathComponent("a.sh"))
        try "secret".write(to: folder.appendingPathComponent("z.txt"), atomically: true, encoding: .utf8)
        chmod(folder.appendingPathComponent("z.txt").path, 0)
        defer { chmod(folder.appendingPathComponent("z.txt").path, 0o644) }

        let answer = try await answer(["spot", "add", folder.path])

        XCTAssertEqual(answer.code, 1)
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: spots.path), [])
        XCTAssertEqual(try lock.entries(), [])
    }

    func testRemoveLeavesASpotThatAddDidNotAdd() async throws {
        try "#!/bin/sh\n".writeScript(to: spots.spotFile("mine"))

        let answer = try await answer(["spot", "remove", "mine"])

        XCTAssertEqual(answer.code, 1)
        XCTAssertEqual(answer.errors, "`openspot spot add` did not add mine, so Openspot leaves it. Move its file to the Trash to remove it.\n")
        XCTAssertEqual(try ids(), ["mine"])
    }

    func testAddAndRemoveCannotRunInARead() throws {
        let read = environment

        XCTAssertEqual(CommandLineCall(arguments: ["spot", "add", "x"], environment: read, reason: "sheet")?.value as? CallFault, .refused("`openspot spot add` changes your spots folder, so it cannot run in a show. Run it from a pick or an action."))
        XCTAssertEqual(CommandLineCall(arguments: ["spot", "remove", "x"], environment: read, reason: "sheet")?.value as? CallFault, .refused("`openspot spot remove` changes your spots folder, so it cannot run in a show. Run it from a pick or an action."))
    }

    private func files(in folder: URL) throws -> [String: Data] {
        let paths = FileManager.default.subpaths(atPath: folder.path) ?? []
        var files: [String: Data] = [:]
        for path in paths where !path.hasSuffix("/") {
            var isFolder: ObjCBool = false
            FileManager.default.fileExists(atPath: folder.appendingPathComponent(path).path, isDirectory: &isFolder)
            if !isFolder.boolValue { files[path] = try Data(contentsOf: folder.appendingPathComponent(path)) }
        }
        return files
    }

    func testTheLockKeepsTheSourceTheCommitAndThePathsOfEachAddedSpot() async throws {
        let repo = try repo()
        let file = root.appendingPathComponent("Cups.spot")
        try SpotPackage(naming: [.init(path: "cups.spot/cups.sh", isExecutable: true, contents: Data("#!/bin/sh\n".utf8))]).proven().zip(to: file)

        _ = try await answer(["spot", "add", repo.url.path])
        _ = try await answer(["spot", "add", file.path])

        let entries = try lock.entries()
        XCTAssertEqual(entries.map(\.source), [repo.url.standardizedFileURL.path, file.path])
        XCTAssertEqual(entries.map(\.paths), [["coffee.spot"], ["cups.spot/cups.sh", "cups.spot/spot.toml"]])
        XCTAssertEqual(entries.first?.commit?.count, 40)
        XCTAssertNil(entries.last?.commit)
    }

    func testWithNoSourceItAddsTheSameFilesAgainAtTheCommitOfTheLock() async throws {
        let repo = try repo()
        _ = try await answer(["spot", "add", repo.url.path])
        let added = try files(in: spots)
        let commit = try XCTUnwrap(try lock.entries().first?.commit)
        try repo.commit(["coffee.sh": "#!/bin/sh\necho two\n"])
        try FileManager.default.removeItem(at: spots)

        let answer = try await answer(["spot", "add"])

        XCTAssertEqual(answer.code, 0, answer.errors)
        XCTAssertEqual(answer.output, "Added coffee at \(commit.prefix(7)).\n")
        XCTAssertEqual(try files(in: spots), added)
        XCTAssertTrue(FileManager.default.isExecutableFile(atPath: spots.appendingPathComponent("coffee.spot/coffee.sh").path))
    }

    func testWithNoSourceASpotThatIsThereStays() async throws {
        let repo = try repo()
        _ = try await answer(["spot", "add", repo.url.path])

        let answer = try await answer(["spot", "add"])

        XCTAssertEqual(answer.code, 0, answer.errors)
        XCTAssertEqual(answer.output, "Each spot of spots.lock is in the spots folder.\n")
    }

    func testAFirstAddPrintsTheReviewAndNeedsYesWhenItHasAUse() async throws {
        let repo = try repo()
        try repo.commit(["coffee.sh": "#!/bin/sh\ncurl -s https://example.com\n", "spot.toml": "main = 'coffee.sh'\ntitle = 'Coffee'\nuses = { network = '' }\n\n[on]\nevery = 60"])

        let first = try await answer(["spot", "add", repo.url.path])

        XCTAssertEqual(first.code, 1)
        XCTAssertEqual(first.errors, "Coffee\n\nUses\nnetwork\n\nRuns by itself\nEvery 60 seconds\n\nFiles\ncoffee.spot/README.md\ncoffee.spot/coffee.sh\ncoffee.spot/spot.toml\n\nOpenspot added nothing. Run `openspot spot add \(repo.url.standardizedFileURL.path) --yes` to add it.\n")
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: spots.path), [])
        XCTAssertEqual(try lock.entries(), [])
        let confirmed = try await answer(["spot", "add", repo.url.path, "--yes"])
        XCTAssertEqual(confirmed.code, 0, confirmed.errors)
        XCTAssertEqual(try ids(), ["coffee"])
    }

    func testAFirstAddThatCannotBeReviewedNeedsYes() async throws {
        let repo = try GitRepo(at: root.appendingPathComponent("sources/notes"))
        try repo.commit(["README.md": "Notes\n"])

        let first = try await answer(["spot", "add", repo.url.path])

        XCTAssertEqual(first.code, 1)
        XCTAssertEqual(first.errors, "Openspot cannot review it: This file holds no spot.\nOpenspot added nothing. Run `openspot spot add \(repo.url.standardizedFileURL.path) --yes` to add it.\n")
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: spots.path), [])
    }

    func testAnUpdateOfASpotFileFromAnEntryOfItsFolderKeepsItsEqualFiles() async throws {
        let file = root.appendingPathComponent("Foo.spot")
        try SpotPackage(naming: [
            .init(path: "foo.spot/a.sh", isExecutable: true, contents: Data("#!/bin/sh\necho two\n".utf8)),
            .init(path: "foo.spot/b.sh", isExecutable: true, contents: Data("#!/bin/sh\necho b\n".utf8))
        ]).proven().zip(to: file)
        try "#!/bin/sh\necho one\n".writeScript(to: spots.appendingPathComponent("foo.spot/a.sh"))
        try "#!/bin/sh\necho b\n".writeScript(to: spots.appendingPathComponent("foo.spot/b.sh"))
        try "#!/bin/sh\necho mine\n".writeScript(to: spots.appendingPathComponent("foo.spot/mine.sh"))
        try JSONEncoder().encode([SpotLock.Entry(source: file.path, commit: nil, paths: ["foo.spot"], hash: nil, uses: [])]).write(to: lock.url)

        _ = try await lock.add(.file(file), to: spots, isConfirmed: true) { try FileManager.default.removeItem(at: $0) }

        XCTAssertEqual(try String(contentsOf: spots.appendingPathComponent("foo.spot/a.sh"), encoding: .utf8), "#!/bin/sh\necho two\n")
        XCTAssertTrue(FileManager.default.fileExists(atPath: spots.appendingPathComponent("foo.spot/b.sh").path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: spots.appendingPathComponent("foo.spot/mine.sh").path))
    }

    func testRemoveTakesTheEntryOfTheSpotAndNotOneWithTheSameNameInAFolder() throws {
        try "#!/bin/sh\n".writeScript(to: spots.appendingPathComponent("tools.spot/notes.sh"))
        try "#!/bin/sh\n".writeScript(to: spots.spotFile("notes"))
        try JSONEncoder().encode([
            SpotLock.Entry(source: "/a.spot", commit: nil, paths: ["tools.spot/notes.sh"], hash: nil, uses: []),
            SpotLock.Entry(source: "/b.spot", commit: nil, paths: ["notes.spot/notes.sh"], hash: nil, uses: [])
        ]).write(to: lock.url)

        let removed = try lock.remove("notes", from: spots) { try FileManager.default.removeItem(at: $0) }

        XCTAssertEqual(removed.source, "/b.spot")
        XCTAssertTrue(FileManager.default.fileExists(atPath: spots.appendingPathComponent("tools.spot/notes.sh").path))
    }

    func testRemoveOfASpotFileTakesItsWholeFolder() async throws {
        let file = root.appendingPathComponent("Foo.spot")
        try SpotPackage(naming: [
            .init(path: "foo.spot/a.sh", isExecutable: true, contents: Data("#!/bin/sh\n".utf8)),
            .init(path: "foo.spot/parts/b.sh", isExecutable: true, contents: Data("#!/bin/sh\n".utf8))
        ]).proven().zip(to: file)
        _ = try await lock.add(.file(file), to: spots, isConfirmed: true)
        var discarded: [String] = []

        _ = try lock.remove("foo", from: spots) { url in
            discarded.append(url.lastPathComponent)
            try FileManager.default.removeItem(at: url)
        }

        XCTAssertEqual(discarded, ["foo.spot"])
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: spots.path), [])
        XCTAssertEqual(try lock.entries(), [])
    }

    func testRemoveLeavesTheFilesOfAnotherEntryInTheSameFolder() throws {
        try "#!/bin/sh\n".writeScript(to: spots.appendingPathComponent("tools.spot/one.sh"))
        try "#!/bin/sh\n".writeScript(to: spots.appendingPathComponent("tools.spot/two.sh"))
        try JSONEncoder().encode([
            SpotLock.Entry(source: "/a.spot", commit: nil, paths: ["tools.spot/one.sh"], hash: nil, uses: []),
            SpotLock.Entry(source: "/b.spot", commit: nil, paths: ["tools.spot/two.sh"], hash: nil, uses: [])
        ]).write(to: lock.url)

        _ = try lock.remove("tools", from: spots) { try FileManager.default.removeItem(at: $0) }

        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: spots.appendingPathComponent("tools.spot").path), ["two.sh"])
    }

    private func signed(_ script: String, by words: String, over base: SpotProof? = nil) throws -> (SpotPackage, SpotProof) {
        let package = try SpotPackage(naming: [.init(path: "cups.spot/cups.sh", isExecutable: true, contents: Data(script.utf8))])
        let list = words.split(separator: " ").map(String.init)
        let proof = try package.signed(spot: "k3j9", over: base, by: AccountChain.derive(from: list, through: 0), key: AccountKey(words: list), handle: "cups")
        return (package.proving(proof, blob: { _ in nil }), proof)
    }

    func testAnAddOfASignedSpotKeepsItsSpotAccountAndReleaseAndAnUpdateFromAnotherAccountNeedsYes() async throws {
        let alice = DemoAccount.alice.phrase
        let file = root.appendingPathComponent("Cups.spot")
        let (cups, proof) = try signed("#!/bin/sh\n", by: alice)
        try cups.zip(to: file)

        _ = try await lock.add(.file(file), to: spots, isConfirmed: true)

        XCTAssertEqual(try lock.entries().map(\.spot), ["k3j9"])
        XCTAssertEqual(try lock.entries().map(\.account), [proof.accounts[0].id])
        XCTAssertEqual(try lock.entries().map(\.release), [proof.last.id])
        XCTAssertNotNil(SpotProof(installedIn: spots.appendingPathComponent("cups.spot")))

        let (fork, _) = try signed("#!/bin/sh\necho two\n", by: "legal winner thank year wave sausage worth useful legal winner thank yellow", over: proof)
        try fork.zip(to: file)
        do {
            _ = try await lock.add(.file(file), to: spots)
            XCTFail("An update from another account needs --yes.")
        } catch {
            XCTAssertTrue((error as? SpotError)?.reason.hasPrefix("@cups·") == true, "\(error)")
        }
        XCTAssertEqual(try String(contentsOf: spots.appendingPathComponent("cups.spot/cups.sh"), encoding: .utf8), "#!/bin/sh\n")
    }

    private func signedWithChop(swapping isSwapped: Bool = false) throws -> (file: URL, account: String) {
        let words = DemoAccount.alice.words
        let chop = ChopFolder(url: root.appendingPathComponent("own-chop", isDirectory: true))
        try FileManager.default.createDirectory(at: chop.url, withIntermediateDirectories: true)
        try Data("symbol = \"star\"\n".utf8).write(to: chop.url.appendingPathComponent("chop.toml"))
        let travel = try XCTUnwrap(ChopFiles.read(chop))
        let package = try SpotPackage(naming: [.init(path: "cups.spot/cups.sh", isExecutable: true, contents: Data("#!/bin/sh\n".utf8))])
        let account = try AccountChain.derive(from: words, through: 0)
        let proof = try package.signed(spot: "k3j9", over: nil, by: account, key: AccountKey(words: words), handle: "cups", chop: travel.hash)
        let named = Dictionary(travel.blobs.map { (FileHash.name(of: $0), $0) }, uniquingKeysWith: { first, _ in first })
        let file = root.appendingPathComponent("Cups.spot")
        try package.proving(proof, blob: { hash in hash != travel.hash && isSwapped ? Data("symbol = \"bolt\"\n".utf8) : named[hash] }).zip(to: file)
        return (file, account.id)
    }

    func testAnAddKeepsTheChopOfEachAuthorThatMatchesItsRelease() async throws {
        let (file, account) = try signedWithChop()

        _ = try await lock.add(.file(file), to: spots, isConfirmed: true)

        XCTAssertEqual(ChopFolder(url: root.appendingPathComponent("accounts/\(account)/chop")).read().symbol, "star")
    }

    func testAnAddKeepsNoChopWhoseFilesDoNotMatchAndLeavesTheChopOfThisMac() async throws {
        let (file, account) = try signedWithChop(swapping: true)

        _ = try await lock.add(.file(file), to: spots, isConfirmed: true)
        XCTAssertFalse(FileManager.default.fileExists(atPath: root.appendingPathComponent("accounts/\(account)/chop").path))

        let own = root.appendingPathComponent("accounts/\(account)/chop", isDirectory: true)
        try FileManager.default.createDirectory(at: own, withIntermediateDirectories: true)
        try Data("symbol = \"leaf\"\n".utf8).write(to: own.appendingPathComponent("chop.toml"))
        _ = try await lock.add(.file(signedWithChop().file), to: spots, isConfirmed: true)
        XCTAssertEqual(ChopFolder(url: own).read().symbol, "leaf")
    }

    func testAnUpdateThatDoesNotFollowTheInstalledReleaseNeedsYes() async throws {
        let alice = DemoAccount.alice.phrase
        let file = root.appendingPathComponent("Cups.spot")
        try signed("#!/bin/sh\n", by: alice).0.zip(to: file)
        _ = try await lock.add(.file(file), to: spots, isConfirmed: true)

        try signed("#!/bin/sh\necho other\n", by: alice).0.zip(to: file)

        do {
            _ = try await lock.add(.file(file), to: spots)
            XCTFail("An update that does not follow needs --yes.")
        } catch {
            XCTAssertTrue((error as? SpotError)?.reason.hasPrefix("This version does not follow the one you have.") == true, "\(error)")
        }
    }

    func testAFileThatNoOneSignedIsAddedOnceConfirmed() async throws {
        let file = root.appendingPathComponent("Cups.spot")
        try SpotPackage(naming: [.init(path: "cups.spot/cups.sh", isExecutable: true, contents: Data("#!/bin/sh\n".utf8))]).zip(to: file)

        _ = try await lock.add(.file(file), to: spots, isConfirmed: true)

        XCTAssertTrue(FileManager.default.fileExists(atPath: spots.appendingPathComponent("cups.spot/cups.sh").path))
    }

    func testAFolderThatCannotTravelIsStillAddedWithItsHash() async throws {
        let folder = root.appendingPathComponent("sources/odd")
        try "#!/bin/sh\n".writeScript(to: folder.appendingPathComponent("odd.sh"))
        try "safe\u{202E}evil".write(to: folder.appendingPathComponent("notes.txt"), atomically: true, encoding: .utf8)

        let answer = try await answer(["spot", "add", "sources/odd", "--yes"])

        XCTAssertEqual(answer.code, 0, answer.errors)
        XCTAssertNotNil(try lock.entries().first?.hash)
    }

    func testAddsAtTheSameTimeLoseNoEntryOfTheLock() async throws {
        let sources = try (0..<12).map { index in
            let folder = root.appendingPathComponent("sources/s\(index)")
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try "#!/bin/sh\n".writeScript(to: folder.appendingPathComponent("s\(index).sh"))
            return folder
        }

        await withTaskGroup(of: Void.self) { group in
            for source in sources {
                group.addTask { [spots, lock] in _ = try? await lock.add(.folder(source), to: spots!) }
            }
        }

        XCTAssertEqual(Set(try lock.entries().map(\.source)), Set(sources.map(\.path)))
    }

    func testTheLockKeepsAHashOfTheFilesAndTheUses() async throws {
        let repo = try repo()
        try repo.commit(["coffee.sh": "#!/bin/sh\necho one\n", "spot.toml": "main = 'coffee.sh'\ntitle = 'Coffee'\nuses = { network = '', app = '' }"])

        _ = try await answer(["spot", "add", repo.url.path, "--yes"])

        let entry = try XCTUnwrap(try lock.entries().first)
        XCTAssertEqual(entry.hash?.count, 64)
        XCTAssertEqual(entry.uses, [.app, .network])
    }

    func testAnUpdateThatAddsNoUseAppliesQuietly() async throws {
        let repo = try repo()
        _ = try await answer(["spot", "add", repo.url.path])
        let commit = try repo.commit(["coffee.sh": "#!/bin/sh\necho two\n", "spot.toml": "main = 'coffee.sh'\ntitle = 'Coffee'"])

        let answer = try await answer(["spot", "add", repo.url.path])

        XCTAssertEqual(answer.code, 0, answer.errors)
        XCTAssertEqual(answer.output, "Updated coffee to \(commit.prefix(7)).\n")
        XCTAssertEqual(try String(contentsOf: spots.appendingPathComponent("coffee.spot/coffee.sh"), encoding: .utf8), "#!/bin/sh\necho two\n")
        XCTAssertEqual(try lock.entries().map(\.commit), [commit])
    }

    func testAnUpdateThatAddsAUseNeedsYes() async throws {
        let repo = try repo()
        _ = try await answer(["spot", "add", repo.url.path])
        let before = try files(in: spots)
        let commit = try repo.commit(["coffee.sh": "#!/bin/sh\ncurl example.com\n", "spot.toml": "main = 'coffee.sh'\ntitle = 'Coffee'\nuses = { network = '' }"])

        let refused = try await answer(["spot", "add", repo.url.path])

        XCTAssertEqual(refused.code, 1)
        XCTAssertEqual(refused.errors, "This version adds: network.\nOpenspot kept the one you have. Run `openspot spot add \(repo.url.standardizedFileURL.path) --yes` to update it.\n")
        XCTAssertEqual(try files(in: spots), before)
        let accepted = try await answer(["spot", "add", repo.url.path, "--yes"])
        XCTAssertEqual(accepted.code, 0, accepted.errors)
        XCTAssertEqual(try lock.entries().map(\.uses), [[.network]])
        XCTAssertEqual(try lock.entries().map(\.commit), [commit])
    }

    func testAFirstAddOfASpotThatBindsAnotherNeedsYesAndAnUpdateThatAddsABindingNeedsYes() async throws {
        let repo = try repo()
        try repo.commit(["coffee.sh": "#!/bin/sh\necho one\n", "spot.toml": "main = 'coffee.sh'\ntitle = 'Coffee'\n[bindings]\npicker = { spot = 'time-picker' }"])

        let first = try await answer(["spot", "add", repo.url.path])

        XCTAssertEqual(first.code, 1)
        XCTAssertEqual(first.errors, "Coffee\n\nBinds\npicker: time-picker, which is not installed\n\nFiles\ncoffee.spot/README.md\ncoffee.spot/coffee.sh\ncoffee.spot/spot.toml\n\nOpenspot added nothing. Run `openspot spot add \(repo.url.standardizedFileURL.path) --yes` to add it.\n")
        let confirmed = try await answer(["spot", "add", repo.url.path, "--yes"])
        XCTAssertEqual(confirmed.code, 0, confirmed.errors)
        try repo.commit(["coffee.sh": "#!/bin/sh\necho one\n", "spot.toml": "main = 'coffee.sh'\ntitle = 'Coffee'\n[bindings]\npicker = { spot = 'time-picker' }\nmail = { spot = 'mailer' }"])

        let refused = try await answer(["spot", "add", repo.url.path])

        XCTAssertEqual(refused.code, 1)
        XCTAssertEqual(refused.errors, "This version can do more.\nAlso: Calls the spot mailer\nOpenspot kept the one you have. Run `openspot spot add \(repo.url.standardizedFileURL.path) --yes` to update it.\n")
        let accepted = try await answer(["spot", "add", repo.url.path, "--yes"])
        XCTAssertEqual(accepted.code, 0, accepted.errors)
    }

    func testAnUpdateThatRemovesAnActionOrAddsARequiredInputThatAnotherSpotBindsNamesThatSpotAndNeedsYes() async throws {
        let picker = try GitRepo(at: root.appendingPathComponent("sources/picker"))
        try picker.commit(["picker.sh": "#!/bin/sh\n", "spot.toml": "main = 'picker.sh'\n[actions.pick]\ninputs.when = 'text'\n[actions.clear]"])
        _ = try await answer(["spot", "add", picker.url.path])
        try "#!/bin/sh\n".writeScript(to: spots.spotFile("snooze"), toml: "[bindings]\npicker = { spot = 'picker' }")
        try picker.commit(["picker.sh": "#!/bin/sh\n", "spot.toml": "main = 'picker.sh'\n[actions.pick]\ninputs.when = { type = 'text', required = true }\ninputs.zone = { type = 'text', required = true, default = 'UTC' }"])

        let refused = try await answer(["spot", "add", picker.url.path])

        XCTAssertEqual(refused.code, 1)
        XCTAssertEqual(refused.errors, "This version changes what Snooze calls through picker.\nIt removes the action clear.\nIt adds the required input when to pick.\nOpenspot kept the one you have. Run `openspot spot add \(picker.url.standardizedFileURL.path) --yes` to update it.\n")
        let accepted = try await answer(["spot", "add", picker.url.path, "--yes"])
        XCTAssertEqual(accepted.code, 0, accepted.errors)
    }

    func testAnUpdateThatCanDoMoreWithTheSameUsesNeedsYes() async throws {
        let repo = try repo()
        _ = try await answer(["spot", "add", repo.url.path])
        let before = try files(in: spots)
        try repo.commit(["coffee.sh": "#!/bin/sh\nrm -f /tmp/x\n", "spot.toml": "main = 'coffee.sh'\ntitle = 'Coffee'\n\n[on]\nevery = 60"])

        let refused = try await answer(["spot", "add", repo.url.path])

        XCTAssertEqual(refused.code, 1)
        XCTAssertEqual(refused.errors, "This version can do more.\nRuns: Every 60 seconds\nAlso: Deletes files\nOpenspot kept the one you have. Run `openspot spot add \(repo.url.standardizedFileURL.path) --yes` to update it.\n")
        XCTAssertEqual(try files(in: spots), before)
    }

    func testTheLockKeepsEachFactByAKeyOfWhatItIsAndNotByItsWords() async throws {
        let repo = try repo()
        try repo.commit(["coffee.sh": "#!/bin/sh\nrm -f /tmp/x\n", "spot.toml": "main = 'coffee.sh'\ntitle = 'Coffee'\nfiles = ['/tmp/openspot-coffee']\n\n[on]\nevery = 60"])

        _ = try await answer(["spot", "add", repo.url.path, "--yes"])

        let entries = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: root.appendingPathComponent("spots.lock"))) as? [[String: Any]])
        XCTAssertEqual(entries[0]["canDo"] as? [String], ["reads.folder./tmp/openspot-coffee", "runs.coffee:every.60", "also.code.rm"])
    }

    func testAnUpdateOverALockWrittenBeforeTheRowsComparesOnlyItsUses() async throws {
        let repo = try repo()
        _ = try await answer(["spot", "add", repo.url.path])
        let lock = root.appendingPathComponent("spots.lock")
        var entries = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: lock)) as? [[String: Any]])
        entries[0]["canDo"] = ["Can also: Copy to the clipboard"]
        try JSONSerialization.data(withJSONObject: entries).write(to: lock)
        try repo.commit(["coffee.sh": "#!/bin/sh\nrm -f /tmp/x\n", "spot.toml": "main = 'coffee.sh'\ntitle = 'Coffee'\n"])

        let updated = try await answer(["spot", "add", repo.url.path])

        XCTAssertEqual(updated.code, 0, updated.errors)
    }

    func testAnUpdateOverALockThatWordedItsRunsTheOldWayAsksNothingForTheSameRuns() async throws {
        let repo = try repo()
        try repo.commit(["coffee.sh": "#!/bin/sh\n", "spot.toml": "main = 'coffee.sh'\ntitle = 'Coffee'\n\n[on]\nevery = 60"])
        _ = try await answer(["spot", "add", repo.url.path, "--yes"])
        let lock = root.appendingPathComponent("spots.lock")
        var entries = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: lock)) as? [[String: Any]])
        entries[0]["canDo"] = ["Runs: Runs by itself every 60 seconds"]
        try JSONSerialization.data(withJSONObject: entries).write(to: lock)
        try repo.commit(["coffee.sh": "#!/bin/sh\necho\n", "spot.toml": "main = 'coffee.sh'\ntitle = 'Coffee'\n\n[on]\nevery = 60"])

        let updated = try await answer(["spot", "add", repo.url.path])

        XCTAssertEqual(updated.code, 0, updated.errors)
    }

    func testWithNoSourceAFolderThatCanDoMoreNeedsYes() async throws {
        let tea = root.appendingPathComponent("sources/tea")
        try FileManager.default.createDirectory(at: tea, withIntermediateDirectories: true)
        try "#!/bin/sh\n".writeScript(to: tea.appendingPathComponent("tea.sh"))
        _ = try await answer(["spot", "add", tea.path])
        try "#!/bin/sh\nrm -f /tmp/x\n".writeScript(to: tea.appendingPathComponent("tea.sh"))
        try FileManager.default.removeItem(at: spots)

        let refused = try await answer(["spot", "add"])

        XCTAssertEqual(refused.code, 1)
        XCTAssertEqual(refused.errors, "tea: This version can do more.\nAlso: Deletes files\nOpenspot kept the one you have. Run `openspot spot add --yes` to update it.\n")
        XCTAssertEqual(try ids(), [])
    }

    func testAnUpdateMovesTheOldCopyToTheTrashWithEachPathTheNewOneDrops() async throws {
        let tea = root.appendingPathComponent("sources/tea.spot")
        try FileManager.default.createDirectory(at: tea.deletingLastPathComponent(), withIntermediateDirectories: true)
        let first = try SpotPackage(naming: [.init(path: "tea.spot/tea.sh", isExecutable: true, contents: Data("#!/bin/sh\necho one\n".utf8)), .init(path: "tea.spot/old.sh", isExecutable: true, contents: Data("#!/bin/sh\n".utf8))]).proven()
        try first.zip(to: tea)
        var discarded: [String] = []
        let trash = root.appendingPathComponent("trash")
        try FileManager.default.createDirectory(at: trash, withIntermediateDirectories: true)
        let discard: (URL) throws -> Void = { url in
            discarded.append(url.lastPathComponent)
            try FileManager.default.moveItem(at: url, to: trash.appendingPathComponent(url.lastPathComponent))
        }
        _ = try await lock.add(SpotSource(text: tea.path, place: root), to: spots, discard: discard)
        try SpotPackage(naming: [.init(path: "tea.spot/tea.sh", isExecutable: true, contents: Data("#!/bin/sh\necho two\n".utf8))]).proven(over: first.proof).zip(to: tea)

        _ = try await lock.add(SpotSource(text: tea.path, place: root), to: spots, discard: discard)

        XCTAssertEqual(discarded.sorted(), ["old.sh", "tea.sh"])
        XCTAssertEqual(try String(contentsOf: trash.appendingPathComponent("tea.sh"), encoding: .utf8), "#!/bin/sh\necho one\n")
        XCTAssertEqual(try ids(), ["tea"])
    }

    func testWithNoSourceAFolderThatGrewAUseNeedsYes() async throws {
        let tea = root.appendingPathComponent("sources/tea")
        try FileManager.default.createDirectory(at: tea, withIntermediateDirectories: true)
        try "#!/bin/sh\n".writeScript(to: tea.appendingPathComponent("tea.sh"))
        _ = try await answer(["spot", "add", tea.path])
        try "#!/bin/sh\n".writeScript(to: tea.appendingPathComponent("tea.sh"), toml: "uses = { screen = '' }")
        try FileManager.default.removeItem(at: spots)

        let refused = try await answer(["spot", "add"])

        XCTAssertEqual(refused.code, 1)
        XCTAssertEqual(refused.errors, "tea: This version adds: screen.\nOpenspot kept the one you have. Run `openspot spot add --yes` to update it.\n")
        XCTAssertEqual(try ids(), [])
        let accepted = try await answer(["spot", "add", "--yes"])
        XCTAssertEqual(accepted.code, 0, accepted.errors)
        XCTAssertEqual(try ids(), ["tea"])
        XCTAssertEqual(try lock.entries().map(\.uses), [[.screen]])
    }

    func testWithNoSourceASourceThatIsGoneIsAFaultAndTheOthersComeBack() async throws {
        let repo = try repo()
        let tea = root.appendingPathComponent("sources/tea")
        try FileManager.default.createDirectory(at: tea, withIntermediateDirectories: true)
        try "#!/bin/sh\n".writeScript(to: tea.appendingPathComponent("tea.sh"))
        _ = try await answer(["spot", "add", tea.path])
        _ = try await answer(["spot", "add", repo.url.path])
        try FileManager.default.removeItem(at: tea)
        try FileManager.default.removeItem(at: spots)

        let answer = try await answer(["spot", "add"])

        XCTAssertEqual(answer.code, 1)
        XCTAssertEqual(answer.errors, "tea: Openspot cannot find \(tea.standardizedFileURL.path).\n")
        XCTAssertEqual(try ids(), ["coffee"])
        XCTAssertEqual(try lock.entries().count, 2)
    }
}
