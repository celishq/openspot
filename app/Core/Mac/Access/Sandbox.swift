import Foundation

public struct Sandbox: Equatable, Sendable {
    private static let program = "/usr/bin/sandbox-exec"
    static let anywhere = "~"
    private static let bluetoothServices = ["com.apple.server.bluetooth.le.att.xpc", "com.apple.server.bluetooth.le.pipe.xpc"]
    private static let names = "(deny network-outbound (remote unix-socket (path-literal \"/private/var/run/mDNSResponder\")))"
    private static let launch = ["(deny process-exec (literal \"/usr/bin/open\"))", "(deny mach-lookup (global-name-prefix \"com.apple.lsd.\") (global-name \"com.apple.coreservices.launchservicesd\"))"]
    private static let pasteboard = "(deny mach-lookup (global-name \"com.apple.pasteboard.1\"))"

    let uses: Set<SpotUse>
    var folders: [String]?

    func words(data: String, temp: String, home: String) -> [String] {
        var rules = ["(version 1)", "(allow default)", "(allow process-exec (literal \"/bin/ps\") (with no-sandbox))"]
        if !uses.contains(.network) {
            rules += ["(deny network-outbound (remote ip))", "(deny network-inbound (local ip))", Self.names]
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
        var rooms: [(name: String, path: String)] = []
        if Self.isOwn(temp: temp) {
            rooms = [("DATAROOT", Self.real((data as NSString).deletingLastPathComponent)), ("OWNDATA", Self.real(data)), ("TEMPROOT", Self.real((temp as NSString).deletingLastPathComponent)), ("OWNTEMP", Self.real(temp))]
            rules += ["(deny file-read* file-write* (subpath (param \"DATAROOT\")) (subpath (param \"TEMPROOT\")))", "(allow file-read* file-write* (subpath (param \"OWNDATA\")) (subpath (param \"OWNTEMP\")))", "(allow file-read-metadata (literal (param \"DATAROOT\")) (literal (param \"TEMPROOT\")))"]
        }
        return [Self.program] + ((folders ?? []) + rooms).flatMap { ["-D", "\($0.name)=\($0.path)"] } + ["-p", rules.joined(separator: "\n")]
    }

    private static func isOwn(temp: String) -> Bool {
        ((temp as NSString).deletingLastPathComponent as NSString).lastPathComponent.hasPrefix(ScriptProcess.tempPrefix)
    }

    func words(in environment: [String: String]) -> [String] {
        words(data: environment["OPENSPOT_DATA"] ?? NSTemporaryDirectory(), temp: environment["TMPDIR"] ?? NSTemporaryDirectory(), home: environment["HOME"] ?? NSHomeDirectory())
    }

    func allows(writing file: URL, data: String?, temp: String, home: String) -> Bool {
        guard let folders = writable(data: data, temp: temp, home: home) else { return true }
        let path = Self.real(file.standardizedFileURL.path)
        return folders.contains { path == $0.path || path.hasPrefix($0.path.hasSuffix("/") ? $0.path : $0.path + "/") }
    }

    private func writable(data: String?, temp: String, home: String) -> [(name: String, path: String)]? {
        guard self.folders?.contains(Self.anywhere) != true else { return nil }
        var folders = [("TEMP", temp), ("USERTEMP", Self.userTemp), ("CACHE", Self.cache), ("TMP", "/private/tmp"), ("DEV", "/dev")]
        if let data { folders.insert(("DATA", data), at: 0) }
        if let writes = self.folders, !writes.isEmpty {
            folders += writes.enumerated().map { ("WRITES\($0.offset)", $0.element) } + [("TRASH", home + "/.Trash")]
        }
        if uses.contains(.screen) {
            folders += [("SHOTS", Self.screenshots(home: home)), ("DESKTOP", home + "/Desktop"), ("MOVIES", home + "/Movies")]
        }
        return folders.map { ($0.0, Self.real($0.1)) }
    }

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
