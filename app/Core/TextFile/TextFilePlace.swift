import Foundation

struct TextFilePlace: Sendable {
    struct Stamp: Equatable, Sendable {
        let inode: UInt64
        let size: Int64
        let seconds: Int
        let nanoseconds: Int

        init(_ facts: stat) {
            inode = facts.st_ino
            size = facts.st_size
            seconds = facts.st_mtimespec.tv_sec
            nanoseconds = facts.st_mtimespec.tv_nsec
        }
    }

    enum Reading: Sendable {
        case text(StillText, Stamp)
        case missing
        case failed(String)
    }

    static let limit = 32 << 20
    static let copies = 14

    let url: URL
    let conflictsFolder: URL
    let allowed: @Sendable () -> String?

    var name: String {
        url.lastPathComponent
    }

    func read() -> Reading {
        guard let path = allowed() else { return .failed("Openspot keeps this spot from \(name). Choose the file in its Settings.") }
        let descriptor = open(path, O_RDONLY | O_NOFOLLOW | O_NONBLOCK)
        guard descriptor >= 0 else { return errno == ENOENT ? .missing : .failed("Openspot can't read \(name). \(Self.reason())") }
        let file = FileHandle(fileDescriptor: descriptor, closeOnDealloc: true)
        guard let stamp = Self.stamp(of: descriptor) else { return .failed("\(name) is no text file.") }
        guard stamp.size <= Self.limit else { return .failed("\(name) is over \(Self.limit >> 20) MB.") }
        guard let data = try? file.readToEnd() ?? Data() else { return .failed("Openspot can't read \(name). \(Self.reason())") }
        guard let text = String(data: data, encoding: .utf8) else { return .failed("\(name) is no UTF-8 text.") }
        return .text(StillText(text as NSString), stamp)
    }

    func readStamp() -> Stamp? {
        guard let path = allowed() else { return nil }
        var facts = stat()
        return lstat(path, &facts) == 0 ? Stamp(facts) : nil
    }

    func write(_ text: StillText) throws -> Stamp? {
        guard let path = allowed() else { throw SpotError.fault("Openspot keeps this spot from \(name). Choose the file in its Settings.") }
        let descriptor = open(path, O_WRONLY | O_CREAT | O_NOFOLLOW | O_NONBLOCK, 0o644)
        guard descriptor >= 0 else { throw SpotError.fault("Openspot can't save \(name). \(Self.reason())") }
        let file = FileHandle(fileDescriptor: descriptor, closeOnDealloc: true)
        guard Self.stamp(of: descriptor) != nil else { throw SpotError.fault("\(name) is no text file.") }
        let data = Data((text.words as String).utf8)
        do {
            try file.write(contentsOf: data)
            try file.truncate(atOffset: UInt64(data.count))
        } catch {
            throw SpotError.fault("Openspot can't save \(name). \(error.localizedDescription)")
        }
        return Self.stamp(of: descriptor)
    }

    func keepCopy(of text: StillText, at date: Date) throws -> String {
        let stamp = date.formatted(.verbatim("\(year: .defaultDigits)-\(month: .twoDigits)-\(day: .twoDigits)-\(hour: .twoDigits(clock: .twentyFourHour, hourCycle: .zeroBased))\(minute: .twoDigits)\(second: .twoDigits)", locale: Locale(identifier: "en_US_POSIX"), timeZone: .current, calendar: Calendar(identifier: .gregorian)))
        let copy = "\(stamp)-\(name)"
        try FileManager.default.createDirectory(at: conflictsFolder, withIntermediateDirectories: true)
        try Data((text.words as String).utf8).write(to: conflictsFolder.appendingPathComponent(copy))
        let kept = try FileManager.default.contentsOfDirectory(atPath: conflictsFolder.path).filter { !$0.hasPrefix(".") }.sorted()
        for old in kept.dropLast(Self.copies) { try? FileManager.default.removeItem(at: conflictsFolder.appendingPathComponent(old)) }
        return copy
    }

    private static func stamp(of descriptor: Int32) -> Stamp? {
        var facts = stat()
        guard fstat(descriptor, &facts) == 0, facts.st_mode & S_IFMT == S_IFREG else { return nil }
        return Stamp(facts)
    }

    private static func reason() -> String {
        String(cString: strerror(errno)) + "."
    }
}
