import Foundation

extension CodeFind {
    private static let removal = try! NSRegularExpression(pattern: #"(?<![\w./-])rm(?![\w-])([^;&|')\n]*)"#)
    private static let assignment = try! NSRegularExpression(pattern: #"(?<![\w$])(\w+)=("[^"]*"|'[^']*'|[^\s;]*)"#)
    private static let reference = try! NSRegularExpression(pattern: #"^\$(?:\{(\w+)(?::[^}]*)?\}|(\w+))([/.].*)?$"#)

    private static func removesOnlyOwnData(_ text: String, inFolder: Bool) -> Bool {
        func groups(of match: NSTextCheckingResult) -> [String] {
            (1..<match.numberOfRanges).map { Range(match.range(at: $0), in: text).map { String(text[$0]) } ?? "" }
        }
        let whole = NSRange(text.startIndex..., in: text)
        var values: [String: [String]] = [:]
        for match in assignment.matches(in: text, range: whole) {
            let found = groups(of: match)
            values[found[0], default: []].append(found[1])
        }
        var own: Set<String> = ["OPENSPOT_DATA"]
        func isOwn(_ word: String, also: String? = nil) -> Bool {
            let plain = word.replacingOccurrences(of: "\"", with: "")
            if plain.hasPrefix("$(mktemp") { return true }
            if inFolder, !plain.contains(".."), !"/~$".contains(plain.first ?? "/") { return true }
            guard !plain.contains(".."), let match = reference.firstMatch(in: plain, range: NSRange(plain.startIndex..., in: plain)) else { return false }
            let name = [1, 2].compactMap { Range(match.range(at: $0), in: plain).map { String(plain[$0]) } }.first
            return name.map { own.contains($0) || $0 == also } ?? false
        }
        var grew = true
        while grew {
            let added = values.filter { name, words in !own.contains(name) && words.allSatisfy { isOwn($0, also: name) } }.map(\.key)
            own.formUnion(added)
            grew = !added.isEmpty
        }
        return removal.matches(in: text, range: whole).allSatisfy { match in
            let words = groups(of: match)[0].split(whereSeparator: \.isWhitespace).map(String.init)
                .filter { !$0.hasPrefix("-") && $0.range(of: #"^\d*[<>]"#, options: .regularExpression) == nil }
            return !words.isEmpty && words.allSatisfy { isOwn($0) }
        }
    }

    static func finds(in spot: SpotPackage, uses: Set<SpotUse>, id: String) -> [CodeFind] {
        let shipped = spot.files.filter(\.runs)
        let texts = shipped.compactMap(\.text)
        func has(_ pattern: String) -> Bool {
            let found = try? NSRegularExpression(pattern: pattern)
            return texts.contains { found?.firstMatch(in: $0, range: NSRange($0.startIndex..., in: $0)) != nil }
        }
        func found(_ tools: [String]) -> [String] {
            tools.filter { tool in
                let word = try? NSRegularExpression(pattern: "(?<![\\w./-])\(tool)(?![\\w-])")
                return texts.contains { word?.firstMatch(in: $0, range: NSRange($0.startIndex..., in: $0)) != nil }
            }
        }
        var lines: [CodeFind] = []
        let network = found(["curl", "wget", "nc"])
        if !network.isEmpty, !uses.contains(.network) { lines.append(CodeFind(subject: "network", line: "Reach the network with \(listed(network.map { "`\($0)`" }))", sentence: "Any site", symbol: "network", row: .sends)) }
        if !found(["rm"]).isEmpty {
            let own = shipped.allSatisfy { file in file.text.map { removesOnlyOwnData($0, inFolder: file.path.hasSuffix("/\(Manifest.fileName)")) } ?? true }
            lines.append(own ? CodeFind(subject: "rm-own", line: "Delete only its own files with `rm`", sentence: "Deletes only its own files", symbol: "trash", isQuiet: true) : CodeFind(subject: "rm", line: "Delete files with `rm`", sentence: "Deletes files", symbol: "trash"))
        }
        if !found(["screencapture"]).isEmpty { lines.append(CodeFind(subject: "screencapture", line: "Take screenshots with `screencapture` in place of `openspot screen`", sentence: "Your screen", symbol: "camera.viewfinder", coveredBy: .screen, row: .reads)) }
        if !found(["pbcopy"]).isEmpty { lines.append(CodeFind(subject: "pbcopy", line: "Copy with `pbcopy` in place of `openspot clipboard`", sentence: "Fills your clipboard", symbol: "doc.on.clipboard", coveredBy: .clipboard)) }
        if !found(["pbpaste"]).isEmpty { lines.append(CodeFind(subject: "pbpaste", line: "Read the clipboard with `pbpaste` in place of `openspot clipboard`", sentence: "Your clipboard", symbol: "doc.on.clipboard", coveredBy: .clipboardRead, row: .reads)) }
        if has(#"\bAV(AudioEngine|AudioRecorder|CaptureDevice|CaptureSession)\b"#) { lines.append(CodeFind(subject: "capture", line: "Record from the microphone or camera", sentence: "The microphone or camera", symbol: "mic", row: .reads)) }
        if has(#"\bProcess\(\)|\bNSTask\b|\bposix_spawn\b"#) { lines.append(CodeFind(subject: "process", line: "Start other programs", sentence: "Starts other programs", symbol: "terminal")) }
        if !found(["osascript"]).isEmpty { lines.append(CodeFind(subject: "osascript", line: "Control other apps with `osascript`", sentence: "Controls your other apps", symbol: "applescript")) }
        for arguments in texts.flatMap(WrittenCalls.calls) {
            guard let needed = SpotUseCall(arguments: arguments, of: id), !uses.contains(needed.use) else { continue }
            let line = "Call `openspot \(arguments.prefix(2).joined(separator: " "))` without `\(needed.use.rawValue)` in the uses of its `spot.toml`"
            if !lines.contains(where: { $0.line == line }) { lines.append(CodeFind(subject: "undeclared.\(needed.use.rawValue)", line: line, sentence: "\(needed.use.deed) without saying so", symbol: "exclamationmark.triangle", isUndeclared: true)) }
        }
        return lines
    }

    private static func listed(_ words: [String]) -> String {
        words.count < 2 ? words.joined() : "\(words.dropLast().joined(separator: ", ")) and \(words.last ?? "")"
    }
}
