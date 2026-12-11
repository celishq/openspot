import Foundation

struct MovieFragments {
    enum Fault: Error, Equatable {
        case tooLarge
        case unknown
        case codec(String?)
    }

    private struct Box {
        let type: String
        let body: Range<Int>
    }

    private struct Defaults {
        var duration: UInt64 = 0
        var size: UInt64 = 0
        var flags: UInt64 = 0
    }

    private struct Plan {
        let start: Int
        let size: Int
        let isKey: Bool
        let decodeTime: Int64
        let duration: Int64
        let compositionOffset: Int64
    }

    private static let codecs: [String: MovieTrack.Codec] = ["avc1": .h264, "avc3": .h264, "hvc1": .hevc, "hev1": .hevc]
    private static let sampleLimit = 1 << 16

    let limit: Int
    private(set) var track: MovieTrack?
    private var trackID: UInt64 = 0
    private var defaults = Defaults()
    private var bytes: [UInt8] = []
    private var position = 0
    private var isStarted = false
    private var plans: [Plan] = []
    private var nextTime: Int64 = 0

    init(limit: Int) {
        self.limit = limit
    }

    mutating func take(_ chunk: Data) throws(Fault) -> [MovieSample] {
        bytes.append(contentsOf: chunk)
        var samples: [MovieSample] = []
        while let (type, header, size) = try head(), size <= bytes.count {
            samples += try read(type, body: header..<size)
            bytes.removeFirst(size)
            position += size
        }
        return samples
    }

    private mutating func head() throws(Fault) -> (String, Int, Int)? {
        guard bytes.count >= 8 else { return nil }
        let type = String(decoding: bytes[4..<8], as: UTF8.self)
        guard isStarted || type == "ftyp" else { throw .unknown }
        var size = try number(0, 4, in: 0..<8)
        var header = 8
        if size == 1 {
            guard bytes.count >= 16 else { return nil }
            size = try number(8, 8, in: 0..<16)
            header = 16
        }
        guard size >= header else { throw .unknown }
        guard size <= limit else { throw .tooLarge }
        isStarted = true
        return (type, header, Int(size))
    }

    private mutating func read(_ type: String, body: Range<Int>) throws(Fault) -> [MovieSample] {
        switch type {
        case "moov":
            try take(movie: body)
        case "moof":
            try take(fragment: body)
        case "mdat":
            return samples(in: body)
        default:
            break
        }
        return []
    }

    private mutating func take(movie body: Range<Int>) throws(Fault) {
        var refused: String?
        track = nil
        for trak in try boxes(in: body) where trak.type == "trak" {
            let parts = try boxes(in: trak.body)
            guard let tkhd = parts.first(where: { $0.type == "tkhd" }), let mdia = parts.first(where: { $0.type == "mdia" }) else { continue }
            let media = try boxes(in: mdia.body)
            guard let mdhd = media.first(where: { $0.type == "mdhd" }), let hdlr = media.first(where: { $0.type == "hdlr" }),
                  try text(hdlr.body.lowerBound + 8, in: hdlr.body) == "vide",
                  let minf = media.first(where: { $0.type == "minf" }),
                  let stbl = try boxes(in: minf.body).first(where: { $0.type == "stbl" }),
                  let stsd = try boxes(in: stbl.body).first(where: { $0.type == "stsd" }),
                  let entry = try boxes(in: stsd.body.lowerBound + 8..<stsd.body.upperBound).first else { continue }
            guard let codec = Self.codecs[entry.type], entry.body.count >= 78 else {
                refused = refused ?? entry.type
                continue
            }
            guard let config = try boxes(in: entry.body.lowerBound + 78..<entry.body.upperBound).first(where: { $0.type == codec.configBox }) else {
                refused = refused ?? entry.type
                continue
            }
            let isLong = try number(tkhd.body.lowerBound, 1, in: tkhd.body) == 1
            trackID = try number(tkhd.body.lowerBound + (isLong ? 20 : 12), 4, in: tkhd.body)
            let timescale = try number(mdhd.body.lowerBound + (try number(mdhd.body.lowerBound, 1, in: mdhd.body) == 1 ? 20 : 12), 4, in: mdhd.body)
            track = MovieTrack(
                codec: codec,
                config: Data(bytes[config.body]),
                width: Int(try number(entry.body.lowerBound + 24, 2, in: entry.body)),
                height: Int(try number(entry.body.lowerBound + 26, 2, in: entry.body)),
                timescale: Int32(clamping: timescale)
            )
            break
        }
        guard track != nil else { throw .codec(refused) }
        defaults = Defaults()
        for mvex in try boxes(in: body) where mvex.type == "mvex" {
            for trex in try boxes(in: mvex.body) where trex.type == "trex" {
                let start = trex.body.lowerBound
                guard try number(start + 4, 4, in: trex.body) == trackID else { continue }
                defaults = Defaults(
                    duration: try number(start + 12, 4, in: trex.body),
                    size: try number(start + 16, 4, in: trex.body),
                    flags: try number(start + 20, 4, in: trex.body)
                )
            }
        }
    }

    private mutating func take(fragment body: Range<Int>) throws(Fault) {
        plans = []
        let start = position
        var dataEnd = start
        for traf in try boxes(in: body) where traf.type == "traf" {
            let parts = try boxes(in: traf.body)
            guard let tfhd = parts.first(where: { $0.type == "tfhd" }) else { throw .unknown }
            let flags = try number(tfhd.body.lowerBound, 4, in: tfhd.body) & 0xFF_FFFF
            let id = try number(tfhd.body.lowerBound + 4, 4, in: tfhd.body)
            var at = tfhd.body.lowerBound + 8
            var base = flags & 0x2_0000 != 0 ? start : dataEnd
            if flags & 0x1 != 0 {
                base = Int(clamping: try number(at, 8, in: tfhd.body))
                at += 8
            }
            if flags & 0x2 != 0 { at += 4 }
            var given = defaults
            if flags & 0x8 != 0 { given.duration = try number(at, 4, in: tfhd.body); at += 4 }
            if flags & 0x10 != 0 { given.size = try number(at, 4, in: tfhd.body); at += 4 }
            if flags & 0x20 != 0 { given.flags = try number(at, 4, in: tfhd.body) }
            var time = nextTime
            if let tfdt = parts.first(where: { $0.type == "tfdt" }) {
                let isLong = try number(tfdt.body.lowerBound, 1, in: tfdt.body) == 1
                time = Int64(clamping: try number(tfdt.body.lowerBound + 4, isLong ? 8 : 4, in: tfdt.body))
            }
            var runEnd = base
            for trun in parts where trun.type == "trun" {
                let version = try number(trun.body.lowerBound, 1, in: trun.body)
                let runFlags = try number(trun.body.lowerBound, 4, in: trun.body) & 0xFF_FFFF
                let count = Int(try number(trun.body.lowerBound + 4, 4, in: trun.body))
                guard count <= Self.sampleLimit else { throw .unknown }
                at = trun.body.lowerBound + 8
                var offset = runEnd
                if runFlags & 0x1 != 0 {
                    offset = base + Int(Int32(bitPattern: UInt32(try number(at, 4, in: trun.body))))
                    at += 4
                }
                var first: UInt64?
                if runFlags & 0x4 != 0 { first = try number(at, 4, in: trun.body); at += 4 }
                for index in 0..<count {
                    var duration = given.duration
                    var size = given.size
                    var sampleFlags = index == 0 ? first ?? given.flags : given.flags
                    var shift: Int64 = 0
                    if runFlags & 0x100 != 0 { duration = try number(at, 4, in: trun.body); at += 4 }
                    if runFlags & 0x200 != 0 { size = try number(at, 4, in: trun.body); at += 4 }
                    if runFlags & 0x400 != 0 { sampleFlags = try number(at, 4, in: trun.body); at += 4 }
                    if runFlags & 0x800 != 0 {
                        let raw = UInt32(try number(at, 4, in: trun.body))
                        shift = version == 0 ? Int64(raw) : Int64(Int32(bitPattern: raw))
                        at += 4
                    }
                    guard size <= limit else { throw .tooLarge }
                    if id == trackID {
                        plans.append(Plan(start: offset, size: Int(size), isKey: sampleFlags & 0x1_0000 == 0, decodeTime: time, duration: Int64(duration), compositionOffset: shift))
                    }
                    offset += Int(size)
                    time += Int64(duration)
                }
                runEnd = offset
            }
            dataEnd = runEnd
            if id == trackID { nextTime = time }
        }
    }

    private mutating func samples(in body: Range<Int>) -> [MovieSample] {
        defer { plans = [] }
        guard let track else { return [] }
        let payload = position + body.lowerBound..<position + body.upperBound
        return plans.compactMap { plan in
            guard plan.size > 0, plan.start >= payload.lowerBound, plan.start + plan.size <= payload.upperBound else { return nil }
            let at = plan.start - position
            return MovieSample(track: track, bytes: Data(bytes[at..<at + plan.size]), isKey: plan.isKey, decodeTime: plan.decodeTime, duration: plan.duration, compositionOffset: plan.compositionOffset)
        }
    }

    private func boxes(in range: Range<Int>) throws(Fault) -> [Box] {
        var found: [Box] = []
        var at = range.lowerBound
        while at + 8 <= range.upperBound {
            var size = Int(try number(at, 4, in: range))
            var header = 8
            if size == 1 {
                size = Int(clamping: try number(at + 8, 8, in: range))
                header = 16
            } else if size == 0 {
                size = range.upperBound - at
            }
            guard size >= header, at + size <= range.upperBound else { throw .unknown }
            found.append(Box(type: String(decoding: bytes[at + 4..<at + 8], as: UTF8.self), body: at + header..<at + size))
            at += size
        }
        return found
    }

    private func number(_ at: Int, _ count: Int, in range: Range<Int>) throws(Fault) -> UInt64 {
        guard at >= range.lowerBound, at + count <= range.upperBound else { throw .unknown }
        return bytes[at..<at + count].reduce(0) { $0 << 8 | UInt64($1) }
    }

    private func text(_ at: Int, in range: Range<Int>) throws(Fault) -> String {
        guard at >= range.lowerBound, at + 4 <= range.upperBound else { throw .unknown }
        return String(decoding: bytes[at..<at + 4], as: UTF8.self)
    }
}
