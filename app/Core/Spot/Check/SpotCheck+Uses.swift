import Foundation

extension SpotCheck {
    static func useFaults(of script: Spot, files: [URL]) -> [Finding] {
        var seen = Set<String>()
        var found: [Finding] = []
        for file in files {
            guard let text = try? String(contentsOf: file, encoding: .utf8) else { continue }
            let calls = file.pathExtension == "js" ? scriptCalls(in: text) : shellCalls(in: text)
            for words in calls {
                guard let call = SpotUseCall(arguments: words, of: script.id), !script.uses.contains(call.use), CommandLineCall.valuedUse(of: words).map(script.uses.contains) != true else { continue }
                let name = words.prefix(2).joined(separator: " ")
                guard seen.insert("\(name) \(call.use.rawValue)").inserted else { continue }
                let fault = "\(script.name) calls `openspot \(name)`, which needs \(call.use.rawValue) in the uses of its spot.toml. Add it there, or call no such command."
                found.append(Finding(spot: script.id, file: file.path, fault: fault))
            }
        }
        return found
    }

    static func sandboxFaults(of script: Spot, files: [URL]) -> [Finding] {
        guard !SpotUse.runsOutsideTheSandbox(script.uses) else { return [] }
        let refused = SandboxDoor.shut(for: script.uses).flatMap(\.calls)
        return files.flatMap { file -> [Finding] in
            guard let code = try? String(contentsOf: file, encoding: .utf8) else { return [] }
            return refused.filter { code.contains($0.pattern) }.map { call in
                Finding(spot: script.id, file: file.path, fault: "\(script.name) calls \(call.name), which its sandbox refuses. Call `\(call.instead)` in its place.")
            }
        }
    }

    static func files(in folder: URL, endingIn endings: Set<String> = ["js", "sh"]) -> [URL] {
        let paths = (try? FileManager.default.subpathsOfDirectory(atPath: folder.path)) ?? []
        return paths.sorted().filter { !$0.hasPrefix(SpotTest.folderName + "/") }.map(folder.appendingPathComponent).filter { endings.contains($0.pathExtension) }
    }

    static func shellCalls(in text: String) -> [[String]] {
        text.split(separator: "\n").flatMap { line -> [[String]] in
            let code = line.drop { $0 == " " }
            guard !code.hasPrefix("#") else { return [] }
            return code.matches(of: /(?:^|[\s(|;&`])openspot((?: +[A-Za-z0-9._:\/@=+-]+)+)/).map { match in
                match.output.1.split(separator: " ").map(String.init)
            }
        }
    }

    static func scriptCalls(in text: String) -> [[String]] {
        text.matches(of: /\benv\.([a-z]+)(?:\.([a-z][A-Za-z0-9]*))?\(([^)]*)/).map { match in
            var words = [String(match.output.1)] + (match.output.2.map(verbWords) ?? [])
            for part in match.output.3.split(separator: ",") {
                let word = part.trimmingCharacters(in: .whitespacesAndNewlines)
                guard let quote = word.first, "\"'".contains(quote), word.count > 1, word.last == quote else { break }
                let inner = word.dropFirst().dropLast()
                guard !inner.contains("${") else { break }
                words.append(String(inner))
            }
            return words
        }
    }

    private static func verbWords(_ method: Substring) -> [String] {
        method.reduce(into: [""]) { words, letter in
            if letter.isUppercase { words.append("") }
            words[words.count - 1] += letter.lowercased()
        }
    }
}
