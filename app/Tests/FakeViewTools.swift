import Foundation

struct FakeViewTools {
    static let writes = "while [ $# -gt 0 ]; do [ \"$1\" = -o ] && printf built > \"$2\"; shift; done"

    let folder: URL

    func write(selector: String = "exit 0", compiler: String = writes) throws -> URL {
        let place = folder.appendingPathComponent("tools")
        try FileManager.default.createDirectory(at: place, withIntermediateDirectories: true)
        try "#!/bin/sh\necho x >> '\(folder.appendingPathComponent("asks").path)'\n\(selector)\n".writeScript(to: place.appendingPathComponent("xcode-select"))
        try "#!/bin/sh\ncase \" $* \" in *\" -c \"*) echo x >> '\(folder.appendingPathComponent("compiles").path)' ;; esac\n\(compiler)\n".writeScript(to: place.appendingPathComponent("swiftc"))
        for name in ["nm", "xcrun"] { try "#!/bin/sh\nexit 0\n".writeScript(to: place.appendingPathComponent(name)) }
        try "#!/bin/sh\nwhile [ $# -gt 0 ]; do [ \"$1\" = -output ] && printf both > \"$2\"; shift; done\n".writeScript(to: place.appendingPathComponent("lipo"))
        return place
    }

    func count(_ name: String) -> Int {
        ((try? String(contentsOf: folder.appendingPathComponent(name), encoding: .utf8)) ?? "").split(separator: "\n").count
    }
}
