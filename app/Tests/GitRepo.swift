import Foundation

struct GitRepo {
    let url: URL

    init(at url: URL) throws {
        self.url = url
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        try git(["init", "--quiet", "--initial-branch=main"])
    }

    @discardableResult
    func commit(_ files: [String: String], message: String = "change", isSigned: Bool = true) throws -> String {
        for (path, text) in files {
            let file = url.appendingPathComponent(path)
            try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            if path.hasSuffix(".sh") { try text.writeScript(to: file) } else { try text.write(to: file, atomically: true, encoding: .utf8) }
        }
        if isSigned { try url.signSpot() }
        try git(["add", "--all"])
        try git(["commit", "--quiet", "--message", message])
        return try git(["rev-parse", "HEAD"]).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    @discardableResult
    private func git(_ arguments: [String]) throws -> String {
        let call = try URL(fileURLWithPath: "/usr/bin/git").run(["-C", url.path] + arguments, environment: [
            "PATH": "/usr/bin:/bin", "GIT_CONFIG_GLOBAL": "/dev/null", "GIT_CONFIG_NOSYSTEM": "1",
            "GIT_AUTHOR_NAME": "Test", "GIT_AUTHOR_EMAIL": "test@example.com", "GIT_COMMITTER_NAME": "Test", "GIT_COMMITTER_EMAIL": "test@example.com"
        ])
        guard call.code == 0 else { throw CocoaError(.executableLoad) }
        return call.output
    }
}
