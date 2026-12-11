import CoreGraphics
import ImageIO
import UniformTypeIdentifiers
import XCTest
@testable import OpenspotCore

@MainActor
final class LiveMediaTests: XCTestCase {
    private final class Seen: @unchecked Sendable {
        private let lock = NSLock()
        private var kept: [Int?] = []

        var widths: [Int?] { lock.withLock { kept } }

        func keep(_ frame: LiveFrame?) {
            guard case .picture(let image) = frame else { return lock.withLock { kept.append(nil) } }
            lock.withLock { kept.append(image.width) }
        }
    }

    private actor Input: ByteStream {
        private var chunks: AsyncStream<Data>.Iterator
        private(set) var taken = 0

        init(_ stream: AsyncStream<Data>) {
            chunks = stream.makeAsyncIterator()
        }

        func next() async -> Data? {
            var reader = chunks
            let chunk = await reader.next(isolation: self)
            chunks = reader
            if chunk != nil { taken += 1 }
            return chunk
        }
    }

    private let runs = SpotRuns()
    private let spot = Spot(id: "cam", name: "Cam", url: URL(fileURLWithPath: "/spots/cam.spot/cam.sh"), views: ["feed": "/spots/cam.spot/feed.swift"])
    private let key = LiveMediaShelf.Key(spot: "cam", name: "live")

    private func picture(width: Int, as type: UTType = .png) throws -> Data {
        let context = try XCTUnwrap(CGContext(data: nil, width: width, height: 1, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue))
        context.setFillColor(CGColor(red: 1, green: 0.5, blue: 0, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width, height: 1))
        let image = try XCTUnwrap(context.makeImage())
        let data = NSMutableData()
        let destination = try XCTUnwrap(CGImageDestinationCreateWithData(data, type.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(destination, image, nil)
        XCTAssertTrue(CGImageDestinationFinalize(destination))
        return data as Data
    }

    private func live(_ arguments: [String] = ["live"], input: Input) throws -> Task<CommandAnswer, Never> {
        let api = CommandAPI(mac: Mac(), places: .test([:]), runs: runs)
        let request = CommandRequest(arguments: ["media", "play"] + arguments, folder: "/", caller: runs.callers.issue(for: spot))
        let parsed = api.admit(try XCTUnwrap(api.call(of: request)), request: request)
        let work = try XCTUnwrap(api.work(for: parsed, request: request, stdin: input))
        return Task.detached { await work() }
    }

    func testAStreamPipedInReachesTheNamedMediaOfTheSpot() async throws {
        let (stream, feed) = AsyncStream.makeStream(of: Data.self)
        let first = try picture(width: 1)
        let seen = Seen()
        _ = runs.media.watch(LiveMediaShelf.Key(spot: "cam", name: "camera")) { seen.keep($0) }

        let call = try live(["camera"], input: Input(stream))
        feed.yield(first.prefix(10))
        feed.yield(first.dropFirst(10) + (try picture(width: 2, as: .jpeg)))
        feed.yield(try picture(width: 3))
        feed.finish()
        let answer = await call.value

        XCTAssertEqual(answer.code, 0, answer.errors)
        XCTAssertEqual(seen.widths, [2, 3, nil])
    }

    func testPlayNeedsTheNameThatTheViewDraws() {
        let api = CommandAPI(mac: Mac(), places: .test([:]), runs: runs)

        let play = { (words: [String]) in api.call(of: CommandRequest(arguments: ["media"] + words, folder: "/"))?.call as? MediaCall }

        XCTAssertNil(play(["play"]))
        XCTAssertEqual(play(["play", "screen"]), .play("screen"))
        XCTAssertNil(play(["live"]))
    }

    func testAViewFindsTheSpotOfItsMediaByItsSource() {
        runs.media.take(views: [spot])

        XCTAssertEqual(runs.media.spot(ofView: "/spots/cam.spot/feed.swift"), "cam")
    }

    func testAStreamPastItsByteLimitIsCut() async throws {
        let (stream, feed) = AsyncStream.makeStream(of: Data.self)
        let input = Input(stream)
        let seen = Seen()
        _ = runs.media.watch(key) { seen.keep($0) }
        let call = try live(input: input)

        feed.yield(try picture(width: 1))
        feed.yield(Data([0xFF, 0xD8, 0xFF, 0xDA, 0x00, 0x02]))
        let chunk = Data(count: 1 << 20)
        for _ in 0..<(LiveMediaShelf.frameLimit >> 20) + 4 { feed.yield(chunk) }
        let answer = await call.value
        feed.finish()

        XCTAssertEqual(answer.code, 1)
        XCTAssertEqual(answer.errors, "A part of the stream is over 16 MB, so Openspot cut the stream.\n")
        XCTAssertEqual(seen.widths, [1, nil])
        let taken = await input.taken
        XCTAssertLessThan(taken, (LiveMediaShelf.frameLimit >> 20) + 6)
    }

    func testBytesThatAreNoPictureEndTheStream() async throws {
        let (stream, feed) = AsyncStream.makeStream(of: Data.self)
        _ = runs.media.watch(key) { _ in }
        let call = try live(input: Input(stream))

        feed.yield(Data("hello".utf8))
        let answer = await call.value
        feed.finish()

        XCTAssertEqual(answer.code, 1)
        XCTAssertEqual(answer.errors, "The stream is not fragmented MP4, nor PNG or JPEG pictures one after another.\n")
    }

    func testTheMediaEndsWhenItsRunEnds() async throws {
        let (stream, feed) = AsyncStream.makeStream(of: Data.self)
        let seen = Seen()
        _ = runs.media.watch(key) { seen.keep($0) }
        let call = try live(input: Input(stream))
        feed.yield(try picture(width: 1))
        try await wait("the first picture") { seen.widths == [1] }

        call.cancel()
        _ = await call.value

        XCTAssertEqual(seen.widths, [1, nil])
        let late = Seen()
        _ = runs.media.watch(key) { late.keep($0) }
        XCTAssertEqual(late.widths, [])
    }

    func testAViewThatIsNotShownDoesNotAdvance() async throws {
        let (stream, feed) = AsyncStream.makeStream(of: Data.self)
        let input = Input(stream)
        let shown = Seen()
        let watch = runs.media.watch(key) { shown.keep($0) }
        let call = try live(input: input)
        feed.yield(try picture(width: 1))
        try await wait("the first picture") { shown.widths == [1] }

        runs.media.unwatch(key, watch)
        feed.yield(try picture(width: 2))
        feed.yield(try picture(width: 3))
        feed.finish()
        try await wait("the read of the second picture") { await input.taken == 2 }
        let back = Seen()
        _ = runs.media.watch(key) { back.keep($0) }
        _ = await call.value

        XCTAssertEqual(shown.widths, [1])
        XCTAssertEqual(back.widths, [1, 2, 3, nil])
    }
}
