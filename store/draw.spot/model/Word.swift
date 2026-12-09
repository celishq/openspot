import Foundation

/// One word that Openspot hands to Draw: a call with its number, its arguments and the values of its message, or a stop
/// of an earlier call.
enum Word: Equatable {
    case ask(id: Int, arguments: [String], input: [String: String])
    case stop(Int)

    /// The word of a call, with the first value of each key of its message.
    init(_ call: Call) {
        var input: [String: String] = [:]
        for line in call.input {
            guard let cut = line.firstIndex(of: "=") else { continue }
            let key = String(line[..<cut])
            if input[key] == nil { input[key] = Openspot.plain(String(line[line.index(after: cut)...])) }
        }
        self = .ask(id: Int(call.id) ?? 0, arguments: call.arguments, input: input)
    }
}
