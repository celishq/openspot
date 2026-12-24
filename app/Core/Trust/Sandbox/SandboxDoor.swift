import Foundation

struct SandboxDoor: @unchecked Sendable {
    struct Call {
        let name: String
        let pattern: Regex<Substring>
        var instead: String?
        var use: SpotUse?

        init(_ name: String, pattern: Regex<Substring>, instead: String? = nil, use: SpotUse? = nil) {
            self.name = name
            self.pattern = pattern
            self.instead = instead
            self.use = use
        }
    }

    private static let network = SandboxDoor(
        rules: ["(deny network-outbound (remote ip))", "(deny network-inbound (local ip))", "(deny network-outbound (remote unix-socket (path-literal \"/private/var/run/mDNSResponder\")))"],
        opening: [.network],
        calls: [
            Call("curl", pattern: /(?:^|[^\w.\/-])curl(?![\w-])/),
            Call("wget", pattern: /(?:^|[^\w.\/-])wget(?![\w-])/),
            Call("nc", pattern: /(?:^|[^\w.\/-])nc(?![\w-])/)
        ]
    )

    private static let launch = SandboxDoor(
        rules: ["(deny process-exec (literal \"/usr/bin/open\"))", "(deny lsopen)", "(deny mach-lookup (global-name-prefix \"com.apple.lsd.\"))"],
        opening: [.network, .open],
        calls: [
            Call("/usr/bin/open", pattern: /\/usr\/bin\/open\b/, instead: "open"),
            Call("shortcuts view", pattern: /\bshortcuts view\b|["']shortcuts["'], \[?["']view["']/, use: .open),
            Call("open with a link", pattern: /(?:[\n;&|(){]|\b(?:then|do|else|exec))[ \t]*open[ \t]+["']?(?!x-apple\.systempreferences:|file:)[a-z][a-z0-9+.\-]*:/, use: .open)
        ]
    )

    private static let registration = SandboxDoor(
        rules: ["(deny mach-lookup (global-name \"com.apple.coreservices.launchservicesd\"))"],
        opening: [.overlay],
        calls: [Call("lsappinfo", pattern: /(?:^|[^\w.\/-])lsappinfo(?![\w-])/, instead: "openspot apps list")]
    )

    private static let clipboard = SandboxDoor(
        rules: ["(deny mach-lookup (global-name \"com.apple.pasteboard.1\"))"],
        opening: [],
        calls: [
            Call("NSPasteboard", pattern: /\bNSPasteboard(?:\.general|\(name:)/, instead: "openspot clipboard"),
            Call("/usr/bin/pbcopy", pattern: /\/usr\/bin\/pbcopy\b/, instead: "pbcopy"),
            Call("/usr/bin/pbpaste", pattern: /\/usr\/bin\/pbpaste\b/, instead: "pbpaste")
        ]
    )

    private static let clipboardRead = SandboxDoor(
        rules: [],
        opening: [.clipboardRead],
        calls: [Call("pbpaste", pattern: /(?:^|[^\w.\/-])pbpaste(?![\w-])/, use: .clipboardRead)]
    )

    private static let bluetooth = SandboxDoor(
        rules: ["(deny mach-lookup (global-name \"com.apple.server.bluetooth.le.att.xpc\") (global-name \"com.apple.server.bluetooth.le.pipe.xpc\"))"],
        opening: [.bluetooth],
        calls: []
    )

    private static let appleEvents = SandboxDoor(
        rules: [],
        opening: [.fullAccess],
        calls: [Call("osascript", pattern: /osascript[\s\S]*?(?:tell app|\bApplication\()|(?:tell app|\bApplication\()[\s\S]*?osascript/)]
    )

    static let all = [network, launch, registration, clipboard, clipboardRead, bluetooth, appleEvents]

    let rules: [String]
    let opening: Set<SpotUse>
    let calls: [Call]

    static func shut(for uses: Set<SpotUse>) -> [SandboxDoor] {
        all.filter { $0.opening.isDisjoint(with: uses) }
    }

    static func opens(with uses: Set<SpotUse>) -> Bool {
        !launch.opening.isDisjoint(with: uses)
    }

    static func refusing(_ spot: Spot) -> [SandboxDoor] {
        shut(for: spot.unlimitedUses).filter { $0.opening != [.network] || !spot.uses.contains(.network) }
    }

    func faults(in code: String) -> [String] {
        calls.filter { code.contains($0.pattern) }.map { call in
            let way = call.instead.map { "Call `\($0)` in its place." } ?? call.use.map { "Add \($0.rawValue) to its uses, or make no such call." } ?? "Add \(opening.map(\.rawValue).sorted().joined(separator: " or ")) to its uses, or make no such call."
            return "calls \(call.name), which its sandbox refuses. \(way)"
        }
    }
}
