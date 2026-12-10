import Foundation

struct CallPipe: Sendable {
    let input: (@Sendable () async -> Data?)?
    let output: CommandOutput?
}
