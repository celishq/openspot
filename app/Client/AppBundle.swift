import Darwin
import MachO

struct AppBundle {
    let contents: String
    let isApp: Bool

    init?() {
        var size = UInt32(PATH_MAX)
        var path = [CChar](repeating: 0, count: Int(size))
        guard _NSGetExecutablePath(&path, &size) == 0, let real = realpath(path, nil) else { return nil }
        defer { free(real) }
        self.init(contents: Self.parent(of: Self.parent(of: String(cString: real))))
    }

    init(contents: String) {
        self.contents = contents
        isApp = access(contents + "/Info.plist", F_OK) == 0
    }

    static func owner() -> AppBundle? {
        var path = [CChar](repeating: 0, count: Int(MAXPATHLEN) * 4)
        for node in ProcessTree.line(from: getpid()).dropFirst() where proc_pidpath(node.id, &path, UInt32(path.count)) > 0 {
            let program = String(cString: path)
            guard let end = program.ranges(of: "/Contents/MacOS/").last else { continue }
            let app = AppBundle(contents: String(program[..<end.lowerBound]) + "/Contents")
            if app.isApp, access(app.contents + "/Helpers/openspot", X_OK) == 0 { return app }
        }
        return nil
    }

    func readProgram() -> String {
        let name = isApp ? readPlist("CFBundleExecutable") : nil
        return contents + "/MacOS/" + (name.flatMap { $0.isEmpty ? nil : $0 } ?? "Openspot")
    }

    func configFolder() -> String? {
        if isApp, let state = readPlist("OpenspotDevState"), !state.isEmpty { return state }
        if !isApp, let named = getenv("OPENSPOT_CONFIG").map({ String(cString: $0) }), !named.isEmpty { return named }
        return getenv("HOME").map { String(cString: $0) + "/.config/openspot" }
    }

    private func readPlist(_ key: String) -> String? {
        guard let file = fopen(contents + "/Info.plist", "r") else { return nil }
        defer { fclose(file) }
        var bytes: [UInt8] = []
        var buffer = [UInt8](repeating: 0, count: 16_384)
        while case let count = fread(&buffer, 1, buffer.count, file), count > 0 { bytes += buffer[..<count] }
        let text = String(decoding: bytes, as: UTF8.self)
        guard let tag = text.firstRange(of: "<key>\(key)</key>") else { return nil }
        let rest = text[tag.upperBound...].drop { $0.isWhitespace }
        guard rest.hasPrefix("<string>"), let end = rest.firstRange(of: "</string>") else { return nil }
        return String(rest[rest.index(rest.startIndex, offsetBy: 8)..<end.lowerBound])
            .replacing("&lt;", with: "<").replacing("&gt;", with: ">").replacing("&quot;", with: "\"").replacing("&apos;", with: "'").replacing("&amp;", with: "&")
    }

    private static func parent(of path: String) -> String {
        String(path[..<(path.lastIndex(of: "/") ?? path.endIndex)])
    }
}
