import Foundation

struct MachProgram: Equatable, Sendable {
    static let arm64: UInt32 = 0x0100_000c
    static let x86_64: UInt32 = 0x0100_0007

    let cpus: Set<UInt32>

    init?(_ data: Data) {
        let bytes = [UInt8](data.prefix(4096))
        func word(_ at: Int, big: Bool) -> UInt32? {
            guard at + 4 <= bytes.count else { return nil }
            let four = bytes[at..<at + 4].map(UInt32.init)
            return big ? four[0] << 24 | four[1] << 16 | four[2] << 8 | four[3] : four[3] << 24 | four[2] << 16 | four[1] << 8 | four[0]
        }
        switch word(0, big: true) {
        case 0xcafe_babe, 0xcafe_babf:
            let size = word(0, big: true) == 0xcafe_babe ? 20 : 32
            guard let count = word(4, big: true), count > 0, count < 32 else { return nil }
            let cpus = (0..<Int(count)).compactMap { word(8 + $0 * size, big: true) }
            guard cpus.count == Int(count) else { return nil }
            self.cpus = Set(cpus)
        case 0xcffa_edfe, 0xcefa_edfe:
            guard let cpu = word(4, big: false) else { return nil }
            cpus = [cpu]
        default:
            return nil
        }
    }

    init?(contentsOf url: URL) {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? handle.close() }
        guard let data = try? handle.read(upToCount: 4096) else { return nil }
        self.init(data)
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
        return nil
    }
}
