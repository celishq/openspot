import Foundation

@MainActor
protocol FolderCase: AnyObject {
    var folder: URL! { get }
}

extension FolderCase {
    var client: URL {
        folder.appendingPathComponent("A.app/Contents/Helpers/openspot")
    }

    func copyClient() throws {
        try BuiltClient.copy(to: client)
    }

    func path(_ name: String) -> String {
        folder.appendingPathComponent(name).path
    }

    func lines(of name: String, keepsBlank: Bool) -> [String] {
        let text = (try? String(contentsOfFile: path(name), encoding: .utf8)) ?? ""
        return keepsBlank ? text.split(separator: "\n", omittingEmptySubsequences: false).dropLast().map(String.init) : text.split(separator: "\n").map(String.init)
    }

    func releaseWait(steps: Int?) -> String {
        guard let steps else { return "while [ ! -f '\(path("release"))' ]; do sleep 0.02; done" }
        return "n=0; while [ ! -f '\(path("release"))' ] && [ $n -lt \(steps) ]; do sleep 0.02; n=$((n + 1)); done"
    }

    func openGate() {
        FileManager.default.createFile(atPath: path("release"), contents: Data())
    }
}
