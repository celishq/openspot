import Foundation

struct SandboxCommands {
    static let folderName = "SandboxCommands"
    static let macPath = "OPENSPOT_MAC_PATH"

    let uses: Set<SpotUse>

    func environment(over base: [String: String]) -> [String: String] {
        var environment = base
        environment[Self.macPath] = SandboxDoor.opens(with: uses) ? base["PATH"] : nil
        if let shell = base["OPENSPOT_SH"] {
            let folder = URL(fileURLWithPath: shell).deletingLastPathComponent().appendingPathComponent(Self.folderName).path
            environment["PATH"] = "\(folder):\(base["PATH"] ?? "")"
        }
        return environment
    }
}
