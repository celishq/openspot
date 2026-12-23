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

    /// Runs `openspot` with words and a stdin, and gives its stdout, or nil when it fails.
    var command: (_ words: [String], _ input: Data) -> Data? = { words, input in
        let run = openspot(words, input: input)
        return run.status == 0 ? run.output : nil
    }

    /// Copies figures, and says whether the clipboard took them.
    func copy(_ figures: [Figure]) -> Bool {
        guard let data = try? JSONEncoder().encode(figures) else { return false }
        return command(["clipboard", "copy"], data) != nil
    }

    /// Copies a text, and says whether the clipboard took it.
    func copy(_ text: String) -> Bool {
        command(["clipboard", "copy"], Data(text.utf8)) != nil
    }

    /// Reads the clipboard. An image on it comes as a file that Openspot saved for Draw.
    func read() -> Copy? {
        guard let printed = command(["clipboard", "read", "--blocks"], Data()),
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
