import Foundation

public struct Sandbox: Equatable, Sendable {
    private static let program = "/usr/bin/sandbox-exec"
    static let home = "~"
    private static let bluetoothServices = ["com.apple.server.bluetooth.le.att.xpc", "com.apple.server.bluetooth.le.pipe.xpc"]
    private static let names = "(deny network-outbound (remote unix-socket (path-literal \"/private/var/run/mDNSResponder\")))"
    private static let launch = ["(deny process-exec (literal \"/usr/bin/open\"))", "(deny mach-lookup (global-name-prefix \"com.apple.lsd.\") (global-name \"com.apple.coreservices.launchservicesd\"))"]
    private static let pasteboard = "(deny mach-lookup (global-name \"com.apple.pasteboard.1\"))"
    static let vault = [
        "Library/Keychains", ".ssh", ".gnupg",
        ".electrum", ".sparrow", ".walletwasabi", ".bitcoin", ".config/solana", "Library/Ethereum",
        "Library/Application Support/Bitcoin", "Library/Application Support/Electrum", "Library/Application Support/Exodus",
        "Library/Application Support/Ledger Live", "Library/Application Support/@trezor", "Library/Application Support/atomic",
        "Library/Application Support/Sparrow", "Library/Application Support/monero-project",
        "Library/Application Support/Google/Chrome", "Library/Application Support/BraveSoftware", "Library/Application Support/Microsoft Edge",
        "Library/Application Support/Arc", "Library/Application Support/Vivaldi", "Library/Application Support/com.operasoftware.Opera",
        "Library/Application Support/Firefox", "Library/Safari", "Library/Cookies"
    ]

    let uses: Set<SpotUse>
    var folders: [String]?
    var reads: [String] = []
    var sites: [String]?
    var proxy: UInt16?

    func words(data: String, temp: String, home: String, programs: [String] = []) -> [String] {
        var rules = ["(version 1)", "(allow default)", "(allow process-exec (literal \"/bin/ps\") (with no-sandbox))"]
        if !uses.contains(.network) || sites != nil {
            rules += ["(deny network-outbound (remote ip))", "(deny network-inbound (local ip))", Self.names]
        }
        if sites != nil, let proxy {
            rules.append("(allow network-outbound (remote ip \"localhost:\(proxy)\"))")
        }
        if !uses.contains(.network) && !uses.contains(.browser) {
            rules += Self.launch
        }
        rules.append(Self.pasteboard)
        if !uses.contains(.bluetooth) {
            rules.append("(deny mach-lookup \(Self.bluetoothServices.map { "(global-name \"\($0)\")" }.joined(separator: " ")))")
        }
        let folders = writable(data: data, temp: temp, home: home)
        if let folders {
            rules += ["(deny file-write*)", "(allow file-write* \(folders.map { "(subpath (param \"\($0.name)\"))" }.joined(separator: " ")))"]
        }
        let readable = self.readable(data: data, temp: temp, home: home, programs: programs)
        if let readable {
            rules += ["(deny file-read* (subpath (param \"HOME\")) (subpath \"/Volumes\"))", "(allow file-read-metadata (subpath (param \"HOME\")))", "(allow file-read* (literal (param \"PREFERENCES\")) \(readable.map { "(subpath (param \"\($0.name)\"))" }.joined(separator: " ")))"]
        }
        var rooms: [(name: String, path: String)] = []
        if Self.isOwn(temp: temp) {
            rooms = [("DATAROOT", Self.real((data as NSString).deletingLastPathComponent)), ("OWNDATA", Self.real(data)), ("TEMPROOT", Self.real((temp as NSString).deletingLastPathComponent)), ("OWNTEMP", Self.real(temp))]
            rules += ["(deny file-read* file-write* (subpath (param \"DATAROOT\")) (subpath (param \"TEMPROOT\")))", "(allow file-read* file-write* (subpath (param \"OWNDATA\")) (subpath (param \"OWNTEMP\")))", "(allow file-read-metadata (literal (param \"DATAROOT\")) (literal (param \"TEMPROOT\")))"]
        }
        let vault = Self.vault.enumerated().map { ("VAULT\($0.offset)", Self.real(home + "/" + $0.element)) }
        rules.append("(deny file-read* file-write* \(vault.map { "(subpath (param \"\($0.0)\"))" }.joined(separator: " ")))")
        let place = readable.map { [("HOME", Self.real(home)), ("PREFERENCES", Self.real(home + "/Library/Preferences/.GlobalPreferences.plist"))] + $0 } ?? []
        return [Self.program] + ((folders ?? []) + place + rooms + vault).flatMap { ["-D", "\($0.name)=\($0.path)"] } + ["-p", rules.joined(separator: "\n")]
    }

    private static func isOwn(temp: String) -> Bool {
        ((temp as NSString).deletingLastPathComponent as NSString).lastPathComponent.hasPrefix(ScriptProcess.tempPrefix)
    }

    func words(in environment: [String: String]) -> [String] {
        words(data: environment["OPENSPOT_DATA"] ?? NSTemporaryDirectory(), temp: environment["TMPDIR"] ?? NSTemporaryDirectory(), home: environment["HOME"] ?? NSHomeDirectory(), programs: (environment["PATH"] ?? "").split(separator: ":").map(String.init) + Self.app(in: environment))
    }

    private static func app(in environment: [String: String]) -> [String] {
        environment["OPENSPOT_SH"].map { [URL(fileURLWithPath: $0).deletingLastPathComponent().deletingLastPathComponent().path] } ?? []
    }

    func allows(writing file: URL, data: String?, temp: String, home: String) -> Bool {
        let path = Self.real(file.standardizedFileURL.path)
        if Self.isShut(path, data: data, temp: temp, home: home) { return false }
        guard let folders = writable(data: data, temp: temp, home: home) else { return true }
        return folders.contains { Self.holds($0.path, path) }
    }

    func allows(reading file: URL, data: String?, temp: String, home: String) -> Bool {
        let path = Self.real(file.standardizedFileURL.path)
        if Self.isShut(path, data: data, temp: temp, home: home) { return false }
        guard let readable = readable(data: data, temp: temp, home: home) else { return true }
        guard Self.holds(Self.real(home), path) || Self.holds("/Volumes", path) else { return true }
        return readable.contains { Self.holds($0.path, path) }
    }

    private static func holds(_ folder: String, _ path: String) -> Bool {
        path == folder || path.hasPrefix(folder.hasSuffix("/") ? folder : folder + "/")
    }

    private static func isShut(_ path: String, data: String?, temp: String, home: String) -> Bool {
        if vault.contains(where: { holds(real(home + "/" + $0), path) }) { return true }
        let rooms = [data, isOwn(temp: temp) ? temp : nil].compactMap { $0.map(real) }
        return rooms.contains { holds(($0 as NSString).deletingLastPathComponent, path) } && !rooms.contains { holds($0, path) }
    }

    private func readable(data: String?, temp: String, home: String, programs: [String] = []) -> [(name: String, path: String)]? {
        guard self.folders?.contains(Self.home) != true else { return nil }
        let infos = programs.filter { $0.hasSuffix(Self.helpers) }.map { String($0.dropLast(Self.helpers.count)) + "/Contents/Info.plist" }
        let given = (self.folders ?? []) + reads + programs + infos + [data, temp].compactMap { $0 }
        return given.filter { $0.hasPrefix("/") }.enumerated().map { ("READS\($0.offset)", Self.real($0.element)) }
    }

    private func writable(data: String?, temp: String, home: String) -> [(name: String, path: String)]? {
        guard self.folders?.contains(Self.home) != true else { return nil }
        var folders = [("TEMP", temp), ("USERTEMP", Self.userTemp), ("CACHE", Self.cache), ("TMP", "/private/tmp"), ("DEV", "/dev")]
        if let data { folders.insert(("DATA", data), at: 0) }
        if let writes = self.folders, !writes.isEmpty {
            folders += writes.enumerated().map { ("WRITES\($0.offset)", $0.element) } + [("TRASH", home + "/.Trash")]
        }
        if uses.contains(.screen) || uses.contains(.record) {
            folders += [("SHOTS", Self.screenshots(home: home)), ("DESKTOP", home + "/Desktop"), ("MOVIES", home + "/Movies")]
        }
        return folders.map { ($0.0, Self.real($0.1)) }
    }

    private static let helpers = "/Contents/Helpers"
    private static let cache = folder(_CS_DARWIN_USER_CACHE_DIR)
    private static let userTemp = folder(_CS_DARWIN_USER_TEMP_DIR)

    private static func folder(_ name: Int32) -> String {
        var buffer = [CChar](repeating: 0, count: Int(PATH_MAX))
        guard confstr(name, &buffer, buffer.count) > 0 else { return NSTemporaryDirectory() }
        return String(decoding: buffer.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }, as: UTF8.self)
    }

    private static func screenshots(home: String) -> String {
        guard let location = UserDefaults(suiteName: "com.apple.screencapture")?.string(forKey: "location") else { return home + "/Desktop" }
        return (location as NSString).expandingTildeInPath
    }

    private static func real(_ path: String) -> String {
        if let resolved = realpath(path, nil) {
            defer { free(resolved) }
            return String(cString: resolved)
        }
        let parent = (path as NSString).deletingLastPathComponent
        guard parent != path, !parent.isEmpty else { return path }
        return (real(parent) as NSString).appendingPathComponent((path as NSString).lastPathComponent)
    }
}
