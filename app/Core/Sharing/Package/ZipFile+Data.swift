import Compression
import Foundation

extension ZipFile {
    private static let version: UInt16 = 20
    private static let names: UInt16 = 1 << 11
    private static let firstYear = 1980

    static func data(of files: [SpotPackage.File], at date: Date = Date()) throws -> Data {
        guard files.count < Int(UInt16.max) else { throw SpotError.fault("This spot holds too many files for one file.") }
        var data = Data(), list = Data()
        let (day, time) = stamp(date)
        for file in files {
            let squeezed = try deflated(file.contents)
            let isSqueezed = squeezed.count < file.contents.count
            let contents = isSqueezed ? squeezed : file.contents
            let name = Data(file.path.utf8)
            let offset = data.count
            var facts = Data()
            for value in [version, names, isSqueezed ? 8 : 0, time, day] { facts.add(value) }
            for value in [Int(checksum(of: file.contents)), contents.count, file.contents.count] { facts.add(UInt32(value)) }
            facts.add(UInt16(name.count))
            facts.add(UInt16(0))
            data += start + facts + name + contents
            list += listed
            list.add(unixMark << 8 | version)
            list += facts
            for value in [UInt16(0), 0, 0] { list.add(value) }
            list.add(UInt32(S_IFREG | (file.isExecutable ? 0o755 : 0o644)) << 16)
            list.add(UInt32(offset))
            list += name
        }
        var foot = end
        for value in [UInt16(0), 0, UInt16(files.count), UInt16(files.count)] { foot.add(value) }
        foot.add(UInt32(list.count))
        foot.add(UInt32(data.count))
        foot.add(UInt16(0))
        return data + list + foot
    }

    private static func deflated(_ contents: Data) throws -> Data {
        var squeezed = Data()
        let filter = try OutputFilter(.compress, using: .zlib) { if let part = $0 { squeezed += part } }
        try filter.write(contents)
        try filter.finalize()
        return squeezed
    }

    private static func stamp(_ date: Date) -> (day: UInt16, time: UInt16) {
        let parts = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
        let day = max(0, (parts.year ?? firstYear) - firstYear) << 9 | (parts.month ?? 1) << 5 | (parts.day ?? 1)
        let time = (parts.hour ?? 0) << 11 | (parts.minute ?? 0) << 5 | (parts.second ?? 0) / 2
        return (UInt16(truncatingIfNeeded: day), UInt16(time))
    }
}

private extension Data {
    mutating func add(_ value: some FixedWidthInteger) {
        Swift.withUnsafeBytes(of: value.littleEndian) { append(contentsOf: $0) }
    }
}
