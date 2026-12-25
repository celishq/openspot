import Foundation
import JavaScriptCore
@testable import OpenspotCore

enum SpotScript {
    static let blocks = #"blocks: (text) => text.split("\n\n").filter((b) => b.trim()).map((b) => Object.fromEntries(b.split("\n").filter((l) => l.includes("=")).map((l) => [l.slice(0, l.indexOf("=")), l.slice(l.indexOf("=") + 1)]))),"#

    static func load(_ spot: String, into context: JSContext) throws {
        context.evaluateScript("var openspot = globalThis.openspot ?? {}")
        context.evaluateScript(try String(contentsOf: Repo.root.appendingPathComponent("app/Core/Runtime/Run/InlineScript.js"), encoding: .utf8))
        let file = Repo.spot(spot).appendingPathComponent("\(spot).js")
        context.evaluateScript(try String(contentsOf: file, encoding: .utf8).replacingOccurrences(of: "export default", with: "var handlers ="))
        if let exception = context.exception { throw SpotError.fault("\(spot).js: \(exception)") }
    }
}
