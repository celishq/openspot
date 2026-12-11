import AVFoundation
import CoreMedia
import XCTest
@testable import OpenspotCore

@MainActor
final class LiveMovieTests: XCTestCase {
    private final class Seen: @unchecked Sendable {
        private let lock = NSLock()
        private var kept: [MovieSample] = []
        private var ends = 0

        var samples: [MovieSample] { lock.withLock { kept } }
        var ended: Bool { lock.withLock { ends > 0 } }

        func keep(_ frame: LiveFrame?) {
            lock.withLock {
                switch frame {
                case .movie(let sample): kept.append(sample)
                case .picture: XCTFail("A movie showed a picture.")
                case nil: ends += 1
                }
            }
        }
    }

    private final class Frames: @unchecked Sendable {
        private let lock = NSLock()
        private var kept: [(width: Int, height: Int, time: CMTime)] = []

        var all: [(width: Int, height: Int, time: CMTime)] { lock.withLock { kept } }

        func keep(_ pixels: CVPixelBuffer, _ time: CMTime) {
            lock.withLock { kept.append((CVPixelBufferGetWidth(pixels), CVPixelBufferGetHeight(pixels), time)) }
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
    private let key = LiveMediaShelf.Key(spot: "cam", name: "screen")

    private func input(_ data: Data, chunk: Int = 1000, isOpen: Bool = false) -> (Input, AsyncStream<Data>.Continuation) {
        let (stream, feed) = AsyncStream.makeStream(of: Data.self)
        for start in stride(from: 0, to: data.count, by: chunk) {
            feed.yield(data.subdata(in: start..<min(start + chunk, data.count)))
        }
        if !isOpen { feed.finish() }
        return (Input(stream), feed)
    }

    private func live(_ input: Input) throws -> Task<CommandAnswer, Never> {
        let api = CommandAPI(mac: Mac(), places: .test([:]), runs: runs)
        let request = CommandRequest(arguments: ["media", "live", key.name], folder: "/", caller: runs.callers.issue(for: spot))
        let parsed = api.admit(try XCTUnwrap(api.call(of: request)), request: request)
        let work = try XCTUnwrap(api.work(for: parsed, request: request, stdin: input))
        return Task.detached { await work() }
    }

    private func shown(_ data: Data) async throws -> [MovieSample] {
        let seen = Seen()
        _ = runs.media.watch(key) { seen.keep($0) }
        let answer = try await live(input(data).0).value
        XCTAssertEqual(answer.code, 0, answer.errors)
        XCTAssertTrue(seen.ended)
        return seen.samples
    }

    private func decoded(_ samples: [MovieSample]) async -> [(width: Int, height: Int, time: CMTime)] {
        let session = SpotMovieSession()
        let frames = Frames()
        for sample in samples {
            session.take(sample) { frames.keep($0, $1) }
        }
        await withCheckedContinuation { (done: CheckedContinuation<Void, Never>) in session.end { done.resume() } }
        return frames.all
    }

    private func refusal(of data: Data) async throws -> CommandAnswer {
        _ = runs.media.watch(key) { _ in }
        return try await live(input(data).0).value
    }

    func testARecordedH264MovieReachesTheNamedMediaAsFrames() async throws {
        let movie = try await MovieFixture.recorded(.h264, frames: 25)

        let samples = try await shown(movie)

        XCTAssertEqual(samples.count, 25)
        XCTAssertEqual(samples.first?.track.codec, .h264)
        XCTAssertEqual(samples.first?.isKey, true)
        let frames = await decoded(samples)
        XCTAssertEqual(frames.count, 25)
        XCTAssertTrue(frames.allSatisfy { $0.width == MovieFixture.width && $0.height == MovieFixture.height })
    }

    func testARecordedHEVCMovieReachesTheNamedMediaAsFrames() async throws {
        let movie = try await MovieFixture.recorded(.hevc, frames: 25)

        let samples = try await shown(movie)

        XCTAssertEqual(samples.count, 25)
        XCTAssertEqual(samples.first?.track.codec, .hevc)
        let frames = await decoded(samples)
        XCTAssertEqual(frames.count, 25)
        XCTAssertTrue(frames.allSatisfy { $0.width == MovieFixture.width && $0.height == MovieFixture.height })
    }

    func testAMovieInTheLayoutOfFfmpegShowsItsVideoTrackInOrder() async throws {
        let encoded = try MovieFixture.encoded(frames: 20)

        let samples = try await shown(MovieFixture.fragmented(encoded))

        XCTAssertEqual(samples.map(\.bytes), encoded.samples.map(\.bytes))
        XCTAssertEqual(samples.map(\.isKey), encoded.samples.map(\.isKey))
        let frames = await decoded(samples)
        XCTAssertEqual(frames.count, 20)
        XCTAssertEqual(frames.map(\.time.value), encoded.samples.map(\.presentationTime).sorted())
    }

    func testAMovieOfAnotherCodecIsRefused() async throws {
        let movie = MovieFixture.fragmented(try MovieFixture.encoded(frames: 2), entry: "vp09")

        let answer = try await refusal(of: movie)

        XCTAssertEqual(answer.code, 1)
        XCTAssertEqual(answer.errors, "The stream's video is `vp09`. Openspot shows H.264 or HEVC.\n")
    }

    func testBytesThatAreNeitherMovieNorPicturesAreRefused() async throws {
        let answer = try await refusal(of: MovieFixture.box("free", Data(count: 8)))

        XCTAssertEqual(answer.code, 1)
        XCTAssertEqual(answer.errors, "The stream is not fragmented MP4, nor PNG or JPEG pictures one after another.\n")
    }

    func testAMovieBoxPastTheByteLimitIsCut() async throws {
        var movie = MovieFixture.box("ftyp", Data("iso5".utf8) + Data(count: 4))
        movie += Data([0x02, 0, 0, 0]) + Data("mdat".utf8) + Data(count: 4 << 20)
        let (input, _) = input(movie, chunk: 1 << 20)
        _ = runs.media.watch(key) { _ in }

        let answer = try await live(input).value

        XCTAssertEqual(answer.code, 1)
        XCTAssertEqual(answer.errors, "A part of the stream is over 16 MB, so Openspot cut the stream.\n")
        let taken = await input.taken
        XCTAssertEqual(taken, 1)
    }

    func testAViewThatWatchesLateStartsAtTheLastKeyFrame() async throws {
        let movie = try await MovieFixture.recorded(.h264, frames: 25)
        let first = Seen()
        let watch = runs.media.watch(key) { first.keep($0) }
        let (input, feed) = input(movie, isOpen: true)
        let call = try live(input)
        try await wait("all frames") { first.samples.count == 25 }
        runs.media.unwatch(key, watch)

        let late = Seen()
        _ = runs.media.watch(key) { late.keep($0) }

        let lastKey = try XCTUnwrap(first.samples.lastIndex { $0.isKey })
        XCTAssertGreaterThan(lastKey, 0)
        XCTAssertEqual(late.samples.map(\.bytes), first.samples[lastKey...].map(\.bytes))
        feed.finish()
        _ = await call.value
    }
}
