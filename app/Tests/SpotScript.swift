import Foundation
import JavaScriptCore
@testable import OpenspotCore

enum SpotScript {
    static func load(_ spot: String, into context: JSContext) throws {
        context.evaluateScript("var openspot = globalThis.openspot ?? {}")
        let blocks: @convention(block) (String) -> [[String: Any]] = { InlineScript.blocks(in: $0) }
        context.objectForKeyedSubscript("openspot")?.setObject(blocks, forKeyedSubscript: "blocks" as NSString)
        context.evaluateScript(try String(contentsOf: Repo.root.appendingPathComponent("app/Core/Runtime/Run/InlineScript.js"), encoding: .utf8))
        let file = Repo.spot(spot).appendingPathComponent("\(spot).js")
        context.evaluateScript(try String(contentsOf: file, encoding: .utf8).replacingOccurrences(of: "export default", with: "var handlers ="))
        if let exception = context.exception { throw SpotError.fault("\(spot).js: \(exception)") }
    }
}
