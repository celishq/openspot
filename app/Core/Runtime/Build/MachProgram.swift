import Foundation

struct MachProgram: Equatable, Sendable {
    static let arm64: UInt32 = 0x0100_000c
    static let x86_64: UInt32 = 0x0100_0007
    private static let buildVersion: UInt32 = 0x32
    private static let oldBuildVersion: UInt32 = 0x24
    private static let commandLimit: UInt32 = 4096

    let cpus: Set<UInt32>
    let macOS: MacVersion?

    init?(_ data: Data) {
        let big = { (at: Int) in Self.word(data, at)?.byteSwapped }
        switch big(0) {
        case let magic? where magic == 0xcafe_babe || magic == 0xcafe_babf:
            let isWide = magic == 0xcafe_babf
            guard let count = big(4), count > 0, count < 32 else { return nil }
            let entries = (0..<Int(count)).map { 8 + $0 * (isWide ? 32 : 20) }
            let cpus = entries.compactMap(big)
            guard cpus.count == entries.count else { return nil }
            self.cpus = Set(cpus)
            macOS = entries.compactMap { big($0 + (isWide ? 12 : 8)).flatMap { Self.macOS(of: data, at: Int($0)) } }.max()
        case 0xcffa_edfe, 0xcefa_edfe:
            guard let cpu = Self.word(data, 4) else { return nil }
            cpus = [cpu]
            macOS = Self.macOS(of: data, at: 0)
        default:
            return nil
        }
    }

    init?(contentsOf url: URL) {
        guard let data = try? Data(contentsOf: url, options: .mappedIfSafe) else { return nil }
        self.init(data)
    }

    private static func word(_ data: Data, _ at: Int) -> UInt32? {
        guard at >= 0, at + 4 <= data.count else { return nil }
        return (0..<4).reduce(0) { $0 | UInt32(data[data.startIndex + at + $1]) << (8 * UInt32($1)) }
    }

    private static func macOS(of data: Data, at start: Int) -> MacVersion? {
        guard let magic = word(data, start), let count = word(data, start + 16), count <= commandLimit else { return nil }
        var place = start + (magic == 0xfeed_facf ? 32 : 28)
        for _ in 0..<count {
            guard let command = word(data, place), let size = word(data, place + 4), size >= 8 else { return nil }
            if command == buildVersion || command == oldBuildVersion {
                return word(data, place + (command == buildVersion ? 12 : 8)).map { MacVersion(major: Int($0 >> 16), minor: Int($0 >> 8 & 0xff)) }
            }
            place += Int(size)
        }
        return nil
    }

    var isUniversal: Bool {
        cpus.isSuperset(of: [Self.arm64, Self.x86_64])
    }

    var kinds: String {
        cpus.contains(Self.arm64) ? "Apple chips" : cpus.contains(Self.x86_64) ? "Intel chips" : "one kind of chip"
    }

    static func fault(of main: URL, name: String, manifest: Manifest) -> String? {
        guard let program = MachProgram(contentsOf: main) else { return nil }
        let file = main.lastPathComponent
        if manifest.build == nil {
            return "\(name) holds the program \(file) and no build that makes it from its source. Name the command that builds it in build of its spot.toml."
        }
        if !program.isUniversal {
            return "The program \(file) of \(name) runs only on Macs with \(program.kinds). Build it for arm64 and x86_64, and join the two with lipo."
        }
        guard let macOS = program.macOS, macOS > manifest.neededMacOS else { return nil }
        let target = { (version: MacVersion) in "such as with -target arm64-apple-macos\(version)" }
        let key = { (version: MacVersion) in "\(Manifest.macOSKey) = \"\(version)\"" }
        let head = "The program \(file) of \(name) needs macOS \(macOS), and its \(Manifest.fileName)"
        return manifest.macOS.map { "\(head) says \(key($0)). Build it for macOS \($0), \(target($0)), or write \(key(macOS))." }
            ?? "\(head) doesn't say so. Write \(key(macOS)), or build it for an older macOS, \(target(.oldest))."
    }
}
