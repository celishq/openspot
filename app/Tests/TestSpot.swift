import Foundation

struct TestSpot {
    static let notify = "'\(Bundle(for: FakeHost.self).bundleURL.deletingLastPathComponent().appendingPathComponent("openspot").path)' notify"
    static let command = "[actions.go]\ntitle = 'Go'"
    static let sheet = "[on]\n\"openspot.sheet.open\" = true"
    static let frame = "printf 'text=a\\nvalue=A\\n'"
    static let event = #"in=$(cat); ev=$(printf '%s\n' "$in" | \#(input("event"))); [ "$1" = show ] || ev=$1; val=$(printf '%s\n' "$in" | \#(input("value")))"#

    static func input(_ key: String) -> String {
        "sed -n 's/^input\\.openspot\\.\(key)=//p'"
    }

    let toml: String
    let body: String

    init(toml: String = "", body: String = "") {
        self.toml = toml
        self.body = body
    }

    var text: String {
        "#!/bin/sh\n\(body)\n"
    }

    func write(to url: URL) throws {
        try text.writeScript(to: url, toml: toml)
    }
}
