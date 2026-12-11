import Foundation

struct CallPipe: Sendable {
    let input: (any ByteStream)?
    let output: CommandOutput?
}
