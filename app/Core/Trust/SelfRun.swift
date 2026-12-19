import Foundation

struct SelfRun: Equatable, Sendable {
    let line: String
    let sentence: String
    let warning: CanDoFact?
    let subject: String

    private static let inUse = "keeps running while it is in use"

    static func all(in scan: ScanResult) -> [SelfRun] {
        let runs: [(name: String, moments: [String], causes: [String])] = scan.scripts.compactMap { script in
            var moments: [String] = []
            var causes: [String] = []
            if script.mode == .stay {
                moments.append(script.showsAtLaunch ? "keeps running while Openspot runs" : inUse)
                causes.append(script.showsAtLaunch ? "stay.launch" : "stay")
            }
            for event in script.triggers.events where SpotEvent.named(event).map({ $0.words != nil }) ?? true {
                if event == EventName.appLaunch, script.mode == .stay, script.showsAtLaunch { continue }
                moments.append(SpotEvent.named(event)?.words ?? "on \(event)")
                causes.append(event)
            }
            moments += script.triggers.aloneEvents.map { SpotEvent.named($0)?.words ?? "on \($0)" }
            causes += script.triggers.aloneEvents
            if let every = script.triggers.every {
                moments.append("every \(every) seconds")
                causes.append("every.\(every)")
            }
            return moments.isEmpty ? nil : (script.name, moments, ["\(script.id):"] + causes)
        }
        return runs.map { run in
            let said = run.moments.joined(separator: ", ")
            let sentence = said.hasPrefix("keeps") ? said : "runs by itself \(said)"
            let alone = run.moments.filter { !$0.hasPrefix("keeps") }.joined(separator: ", ")
            let words = alone.isEmpty ? said : "runs by itself"
            let subject = run.causes[0] + run.causes.dropFirst().joined(separator: ",")
            let warning = run.moments == [inUse] ? nil : CanDoFact(
                subject, symbol: "clock.arrow.circlepath", words: runs.count > 1 ? "\(run.name) \(words)" : words.prefix(1).uppercased() + words.dropFirst(),
                detail: alone.isEmpty ? nil : alone.prefix(1).uppercased() + alone.dropFirst()
            )
            return runs.count > 1
                ? SelfRun(line: "\(run.name): \(said)", sentence: "\(run.name) \(sentence)", warning: warning, subject: subject)
                : SelfRun(line: said.prefix(1).uppercased() + said.dropFirst(), sentence: sentence.prefix(1).uppercased() + sentence.dropFirst(), warning: warning, subject: subject)
        }
    }
}
