import Foundation

enum ReservedWord {
    static let prefix = "openspot"
    static let handlers: Set<String> = ["show", "press", "search", "every", "schedule", "drag", "command"]
    static let keys: Set<String> = [prefix, "data"]
    static let settings: Set<String> = ["open", "files"]

    static func isReserved(_ name: String) -> Bool {
        handlers.contains(name) || keys.contains(name) || name.hasPrefix(prefix + ".")
    }
}
