enum CommandKind {
    static let live: Set<String> = [
        "batch", "app status", "update check", "update install", "spot open", "spot review", "spot publish", "store proposed", "store releases", "store approve", "store reject", "store remove", "setting change",
        "power lid-closed", "power readings", "notify", "notify --remove", "alert", "alert --remove", "alert list", "alert answer", "alert close", "alert sender add", "alert sender list", "alert sender remove", "alert sender notify", "select", "route push", "route back", "route close",
        "timer add", "timer remove", "attachment add", "attachment add clipboard", "browser tab", "browser tabs", "browser page", "browser open", "browser close", "selection read", "front app", "access list", "access ask", "access grant", "app restart", "app settings", "state restore", "cache get", "cache age", "cache set", "session open", "session back", "session forward", "panel open", "panel close", "panel reset", "panel type", "panel key", "panel press", "panel state", "panel wait",
        "bluetooth devices", "bluetooth read", "bluetooth write", "display list", "display off", "display on", "window list"
    ]
    static let pure: Set<String> = ["date read", "emoji list", "symbols list"]
    static let help: Set<String> = ["--help", "-h"]

    static func needsApp(_ arguments: [String]) -> Bool {
        !arguments.contains(where: help.contains) && holds(arguments, in: live)
    }

    static func isPure(_ arguments: [String]) -> Bool {
        holds(arguments, in: pure)
    }

    private static func holds(_ arguments: [String], in names: Set<String>) -> Bool {
        guard let noun = arguments.first else { return false }
        return names.contains(noun) || (arguments.count > 1 && names.contains(noun + " " + arguments[1]))
    }
}
