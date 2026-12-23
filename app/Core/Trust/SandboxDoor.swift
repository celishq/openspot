import Foundation

struct SandboxDoor: @unchecked Sendable {
    struct Call {
        let name: String
        let pattern: Regex<Substring>
        let instead: String
    }

    static let all = [launch, registration, clipboard, bluetooth]

    private static let launch = SandboxDoor(
        rules: ["(deny process-exec (literal \"/usr/bin/open\"))", "(deny lsopen)", "(deny mach-lookup (global-name-prefix \"com.apple.lsd.\"))"],
        opening: [.network, .browser],
        calls: [Call(name: "/usr/bin/open", pattern: /\/usr\/bin\/open\b/, instead: "openspot file open")]
    )

    private static let registration = SandboxDoor(
        rules: ["(deny mach-lookup (global-name \"com.apple.coreservices.launchservicesd\"))"],
        opening: [.overlay],
        calls: [Call(name: "lsappinfo", pattern: /(?:^|[^\w.\/-])lsappinfo(?![\w-])/, instead: "openspot app list")]
    )

    private static let clipboard = SandboxDoor(
        rules: ["(deny mach-lookup (global-name \"com.apple.pasteboard.1\"))"],
        opening: [],
        calls: [
            Call(name: "NSPasteboard", pattern: /\bNSPasteboard(?:\.general|\(name:)/, instead: "openspot clipboard"),
            Call(name: "pbcopy", pattern: /(?:^|[^\w.\/-])pbcopy(?![\w-])/, instead: "openspot clipboard copy"),
            Call(name: "pbpaste", pattern: /(?:^|[^\w.\/-])pbpaste(?![\w-])/, instead: "openspot clipboard read")
        ]
    )

    private static let bluetooth = SandboxDoor(
        rules: ["(deny mach-lookup (global-name \"com.apple.server.bluetooth.le.att.xpc\") (global-name \"com.apple.server.bluetooth.le.pipe.xpc\"))"],
        opening: [.bluetooth],
        calls: []
    )

    let rules: [String]
    let opening: Set<SpotUse>
    let calls: [Call]

    static func shut(for uses: Set<SpotUse>) -> [SandboxDoor] {
        all.filter { $0.opening.isDisjoint(with: uses) }
    }
}
