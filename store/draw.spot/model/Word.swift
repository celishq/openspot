import Foundation

/// One word that Openspot hands to Draw: a call with its number, its arguments and the first value of each key of its
/// message, a stop of an earlier call, or `away` when nothing shows Draw anymore.
enum Word: Equatable {
    case ask(id: Int, arguments: [String], input: [String: String])
    case stop(Int)
    case away

    /// The word of a call of the Swift helper.
    init(_ call: Call) {
        self.init(id: Int(call.id) ?? 0, arguments: call.arguments, lines: call.input)
    }

    /// The word of a call with its number, its arguments and the lines of its message.
    init(id: Int, arguments: [String], lines: [String]) {
        var input: [String: String] = [:]
        for line in lines {
            guard let cut = line.firstIndex(of: "=") else { continue }
            let key = String(line[..<cut])
            if input[key] == nil { input[key] = Word.text(String(line[line.index(after: cut)...])) }
        }
        self = .ask(id: id, arguments: arguments, input: input)
    }

    /// The real text of a written value: `\n` is a new line, `\r` is a carriage return and `\\` is a backslash.
    static func text(_ written: String) -> String {
        var text = ""
        var escaped = false
        for sign in written {
            if escaped {
                text += sign == "n" ? "\n" : sign == "r" ? "\r" : sign == "\\" ? "\\" : "\\\(sign)"
                escaped = false
            } else if sign == "\\" {
                escaped = true
            } else {
                text.append(sign)
            }
        }
        return escaped ? text + "\\" : text
    }

    /// A text as a value of one line.
    static func written(_ text: String) -> String {
        text.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\n", with: "\\n").replacingOccurrences(of: "\r", with: "\\r")
    }
}
