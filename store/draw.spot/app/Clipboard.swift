import Foundation

/// The clipboard of the Mac, which Draw reaches only through `openspot clipboard`, since Openspot keeps every other way
/// from a spot. Figures lie on it as the text of their JSON.
struct Clipboard {
    /// What the clipboard holds, as Draw pastes it.
    enum Copy: Equatable {
        case figures([Figure])
        case file(URL)
        case text(String)
    }

    /// Why a call of `openspot` failed: the last line of its errors.
    struct Refusal: LocalizedError {
        let why: String
        var errorDescription: String? { why }

        init(errors: Data) {
            why = String(decoding: errors, as: UTF8.self).split(separator: "\n").last.map(String.init) ?? "Try again."
        }
    }

    /// Runs `openspot` with words and a stdin, and gives its stdout, or throws a `Refusal`.
    var command: (_ words: [String], _ input: Data) throws -> Data = { words, input in
        let run = openspot(words, input: input)
        guard run.status == 0 else { throw Refusal(errors: run.errors) }
        return run.output
    }

    /// Copies figures.
    func copy(_ figures: [Figure]) throws {
        _ = try command(["clipboard", "copy"], JSONEncoder().encode(figures))
    }

    /// Copies a text.
    func copy(_ text: String) throws {
        _ = try command(["clipboard", "copy"], Data(text.utf8))
    }

    /// Reads the clipboard. An image on it comes as a file that Openspot saved for Draw.
    func read() -> Copy? {
        guard let printed = try? command(["clipboard", "read", "--blocks"], Data()),
              let line = String(decoding: printed, as: UTF8.self).split(separator: "\n").first,
              let cut = line.firstIndex(of: "=") else { return nil }
        let value = Call.text(String(line[line.index(after: cut)...]))
        switch line[..<cut] {
        case "file": return .file(URL(fileURLWithPath: value))
        case "text", "url":
            let figures = try? JSONDecoder().decode([Figure].self, from: Data(value.utf8))
            return figures.flatMap { $0.isEmpty ? nil : .figures($0) } ?? .text(value)
        default: return nil
        }
    }
}
