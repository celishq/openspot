import Foundation

struct SpotProgram {
    private let file: String
    private let name: String
    private let manifest: Manifest
    private let program: MachProgram

    init?(contentsOf main: URL, name: String, manifest: Manifest) {
        guard let program = MachProgram(contentsOf: main) else { return nil }
        self.program = program
        self.name = name
        self.manifest = manifest
        file = main.lastPathComponent
    }

    var fault: String? {
        if manifest.build == nil {
            return "\(name) holds the program \(file) and no build that makes it from its source. Name the command that builds it in build of its spot.toml."
        }
        if !program.isUniversal {
            return "The program \(file) of \(name) runs only on Macs with \(program.kinds). Build it for arm64 and x86_64, and join the two with lipo."
        }
        return program.macOS.flatMap { $0 > manifest.neededMacOS ? fault(needing: $0) : nil }
    }

    private func fault(needing macOS: MacVersion) -> String {
        let head = "The program \(file) of \(name) needs macOS \(macOS), and its \(Manifest.fileName)"
        guard let named = manifest.macOS else {
            return "\(head) doesn't say so. Write \(Self.line(macOS)), or build it for an older macOS, \(Self.flag(.oldest))."
        }
        return "\(head) says \(Self.line(named)). Build it for macOS \(named), \(Self.flag(named)), or write \(Self.line(macOS))."
    }

    private static func line(_ macOS: MacVersion) -> String {
        "\(Manifest.macOSKey) = \"\(macOS)\""
    }

    private static func flag(_ macOS: MacVersion) -> String {
        "such as with -target \(macOS.target(cpu: SwiftBuild.kinds[0]))"
    }
}
