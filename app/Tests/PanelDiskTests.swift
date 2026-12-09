import Synchronization
import XCTest
@testable import OpenspotCore

@MainActor
final class PanelDiskTests: PanelCase {
    private final class Reads: Sendable {
        private let counts = Mutex<(all: Int, onMain: Int)>((0, 0))

        var count: Int {
            counts.withLock { $0.all }
        }

        var countOnMain: Int {
            counts.withLock { $0.onMain }
        }

        func add() {
            let isMain = Thread.isMainThread
            counts.withLock {
                $0.all += 1
                if isMain { $0.onMain += 1 }
            }
        }
    }

    private let reads = Reads()
    private let discards = Reads()

    override func places() -> AppPlaces {
        let reads = reads
        let discards = discards
        let trash = folder.appendingPathComponent("trash", isDirectory: true)
        return AppPlaces(
            environment: environment,
            home: folder,
            defaults: defaults,
            trash: { url in
                discards.add()
                try FileManager.default.moveItem(at: url, to: trash.appendingPathComponent(url.lastPathComponent))
            },
            kinds: { paths in
                reads.add()
                return FileKinds.Disk().read(paths)
            }
        )
    }

    override func setUp() async throws {
        try await super.setUp()
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("trash", isDirectory: true), withIntermediateDirectories: true)
    }

    private func file(_ name: String) -> String {
        let path = folder.appendingPathComponent(name).path
        FileManager.default.createFile(atPath: path, contents: Data())
        return path
    }

    func testADragReadsItsFilesOnceAwayFromTheMainThreadAndEachTickReadsNone() async throws {
        try script("shelf", toml: "title = 'Shelf'\n[actions.drop]\ntakes = ['mov']\ninputs.file = { type = '[file]', required = true }", "true")
        try script("notes", toml: "title = 'Notes'\n[actions.drop]\ntakes = ['txt']\ninputs.file = { type = '[file]', required = true }", "true")
        await model.reload()
        model.isShown = true
        model.panelWillShow()
        let movie = file("a.mov")
        host.draggedPaths = [movie]
        host.isMouseDown = true

        model.followDrag()

        XCTAssertEqual(reads.count, 0)
        XCTAssertFalse(model.acceptsDrop([movie], on: "shelf"))
        XCTAssertFalse(model.drop([movie], on: "shelf"))
        XCTAssertEqual(reads.count, 0)
        try await wait("the cards that take the drag") { self.model.takesDrag("shelf") }
        for _ in 0..<5 {
            model.followDrag()
            XCTAssertTrue(model.acceptsDrop([movie], on: "shelf"))
            XCTAssertFalse(model.acceptsDrop([movie], on: "notes"))
            XCTAssertFalse(model.takesDrag("notes"))
        }
        XCTAssertTrue(model.drop([movie], on: "shelf"))
        host.isMouseDown = false

        XCTAssertEqual(reads.count, 1)
        XCTAssertEqual(reads.countOnMain, 0)
    }

    func testACheckOfADropThatNoDragBroughtReadsNothingAndTellsNoReader() async throws {
        try script("shelf", toml: "title = 'Shelf'\n[actions.drop]\ntakes = ['mov']\ninputs.file = { type = '[file]', required = true }", "true")
        await model.reload()
        model.isShown = true
        model.panelWillShow()
        let movie = file("a.mov")
        nonisolated(unsafe) var told = false
        withObservationTracking { _ = (model.incomingDrop.spot, model.incomingDrop.paths, model.takesDrag("shelf")) } onChange: { told = true }

        XCTAssertFalse(model.acceptsDrop([movie], on: "shelf"))
        XCTAssertFalse(model.drop([movie], on: "shelf"))

        XCTAssertFalse(told)
        XCTAssertNil(model.incomingDrop.read)
        XCTAssertEqual(reads.count, 0)
    }

    func testAPastedSpotFileOpensTheStoreAtIt() async throws {
        await model.reload()
        model.isShown = true
        let file = folder.appendingPathComponent("Tea.spot")
        try SpotPackage(naming: [.init(path: "tea.spot/tea.sh", isExecutable: true, contents: Data("#!/bin/sh\n".utf8))]).proven().zip(to: file)
        host.pastedPaths = [file.path]

        XCTAssertTrue(model.pasteSpot())

        XCTAssertEqual(host.openedStores, [file])
        XCTAssertFalse(model.isReviewing)
    }

    func testADroppedSpotFileOpensTheStoreAndNoPanelReview() async throws {
        await model.reload()
        model.isShown = true
        let package = folder.appendingPathComponent("drop/tea.spot")

        model.openInStore([package])

        XCTAssertEqual(host.openedStores, [package])
        XCTAssertFalse(model.isReviewing)
        XCTAssertNil(model.flow.current)
    }

    func testAWriteOfTheDraggedSpotOrOfThePointerMakesNoChangeOfItsOwn() async throws {
        await model.reload()
        model.isShown = true
        model.panelWillShow()
        let drop = SpotDrop(paths: [file("broken.spot")], folder: folder)
        let changes = host.motions.count

        model.incomingDrop.isPointerOver = true
        model.incomingDrop.spot = drop
        model.incomingDrop.isPointerOver = false
        model.incomingDrop.spot = nil

        XCTAssertEqual(host.motions.count, changes)
    }

    func testASpotFileOverThePanelGrowsItsDropAndShrinksItWhenThePointerLeaves() async throws {
        await model.reload()
        model.isShown = true
        model.panelWillShow()
        let package = folder.appendingPathComponent("broken.spot").path
        FileManager.default.createFile(atPath: package, contents: Data("no zip".utf8))
        host.draggedPaths = [package]
        host.isMouseDown = true
        host.isPointerOverDrop = true

        model.followDrag()
        try await wait("the drop") { self.model.incomingDrop.showsField }
        host.isPointerOverDrop = false
        try await wait("the drop gone") { !self.model.incomingDrop.showsField }
        host.isMouseDown = false

        XCTAssertEqual(host.fieldDropWrites.map(\.motion), [.grow(isOpen: true), .grow(isOpen: false)])
        XCTAssertEqual(host.fieldDropWrites.map(\.depth), [0, 0])
    }

    func testAPanelThatTheKeyOpenedAndADragFollowsHidesWhenTheDragEndsWithNoDrop() async throws {
        await model.reload()
        model.isShown = true
        model.panelWillShow()
        host.draggedPaths = [file("a.txt")]

        model.prepareForDrag()

        try await wait("the panel hidden") { self.host.dismissals == 1 }
    }

    func testASpotFileOverThePanelIsOpenedAwayFromThePress() async throws {
        await model.reload()
        model.isShown = true
        model.panelWillShow()
        let package = folder.appendingPathComponent("broken.spot").path
        FileManager.default.createFile(atPath: package, contents: Data("no zip".utf8))
        host.draggedPaths = [package]
        host.isMouseDown = true
        host.isPointerOverDrop = true

        model.followDrag()

        XCTAssertNil(model.incomingDrop.spot)
        try await wait("the words of the drop") { self.model.spotDrop?.title == "Cannot open broken" }
        host.isMouseDown = false
        XCTAssertEqual(reads.count, 0)
    }

    func testAZipThatHoldsASpotIsDroppedAsThatSpot() async throws {
        await model.reload()
        model.isShown = true
        model.panelWillShow()
        let sent = try temporaryFolder()
        try "#!/bin/sh\n".writeScript(to: sent.appendingPathComponent("weather.spot/weather.sh"))
        let zip = try temporaryFolder().appendingPathComponent("weather.spot.zip").path
        _ = try await ScriptProcess.output(url: URL(fileURLWithPath: "/usr/bin/ditto"), arguments: ["-c", "-k", sent.path, zip])
        host.draggedPaths = [zip]
        host.isMouseDown = true
        host.isPointerOverDrop = true

        model.followDrag()

        try await wait("the words of the drop") { self.model.spotDrop?.detail == "Drop to open it in the Store" }
        XCTAssertTrue(model.dropsSpot([zip]))
        host.isMouseDown = false
    }

    func testASpotFileDraggedOverTheLibraryShowsItsSpotOnlyWhileThePointerIsOverIt() async throws {
        await model.reload()
        let sent = try temporaryFolder()
        try "#!/bin/sh\n".writeScript(to: sent.appendingPathComponent("tide.spot/tide.sh"), toml: "title = 'Tide'\ndetail = 'Tells the tide'")
        let file = try temporaryFolder().appendingPathComponent("Tide.spot")
        try SpotPackage(paths: ["tide.spot"], in: sent).zip(to: file)
        host.draggedPaths = [file.path]
        host.isMouseDown = true

        model.followDrag()
        try await wait("the spot of the drag") { self.model.incomingDrop.spot != nil }
        XCTAssertNil(model.libraryDrop)

        model.dragOverLibrary(true)
        XCTAssertEqual(model.libraryDrop?.title, "Tide")

        model.dragOverLibrary(false)
        XCTAssertNil(model.libraryDrop)

        model.dragOverLibrary(true)
        model.openInStore([file])
        XCTAssertNil(model.libraryDrop)
        XCTAssertEqual(host.openedStores, [file])
        host.isMouseDown = false
    }

    func testAZipWithNoSpotIsDroppedAsAFile() async throws {
        await model.reload()
        model.isShown = true
        model.panelWillShow()
        let photos = try temporaryFolder()
        FileManager.default.createFile(atPath: photos.appendingPathComponent("beach.png").path, contents: Data("png".utf8))
        let zip = try temporaryFolder().appendingPathComponent("photos.zip").path
        _ = try await ScriptProcess.output(url: URL(fileURLWithPath: "/usr/bin/ditto"), arguments: ["-c", "-k", photos.path, zip])
        host.draggedPaths = [zip]
        host.isMouseDown = true

        model.followDrag()

        try await wait("the kinds of the drag") { self.model.runs.dragged != FileKinds() }
        XCTAssertNil(model.incomingDrop.spot)
        XCTAssertFalse(model.dropsSpot([zip]))
        host.isMouseDown = false
    }

    func testDeleteMovesTheFilesAwayFromTheMainThread() async throws {
        try script("gone", toml: "title = 'Gone'", "true")
        await model.reload()
        model.isShown = true
        model.panelWillShow()
        XCTAssertNotNil(model.card(id: "gone"))

        XCTAssertTrue(model.act(.delete, on: "gone"))

        XCTAssertNil(model.card(id: "gone"))
        model.toasts.dismiss(try XCTUnwrap(model.toasts.queue.first { $0.note.fix == .undo }).id)
        XCTAssertEqual(discards.count, 0)
        try await wait("the discard") { self.discards.count > 0 }
        XCTAssertEqual(discards.countOnMain, 0)
    }
}
