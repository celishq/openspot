import Foundation

struct CallPipe: Sendable {
    let input: (any ByteStream)?
    let output: CommandOutput?
    var ended: (@Sendable (ScriptCall.End) -> Void)? = nil
}
