import Darwin
import Foundation
@testable import OpenspotCore

@MainActor
struct RunInvariants {
    struct Link: Equatable {
        let group: pid_t
        let token: String
    }

    let runs: SpotRuns
    let folder: URL

    func links() -> [Link] {
        let text = (try? String(contentsOf: folder.appendingPathComponent("links"), encoding: .utf8)) ?? ""
        return text.split(separator: "\n").compactMap { line in
            let parts = line.split(separator: " ", maxSplits: 1)
            guard parts.count == 2, let group = pid_t(parts[0]) else { return nil }
            return Link(group: group, token: String(parts[1]))
        }
    }

    func processes() -> [pid_t] {
        let groups = Set(links().map(\.group))
        let count = proc_listallpids(nil, 0)
        guard count > 0, !groups.isEmpty else { return [] }
        var ids = [pid_t](repeating: 0, count: Int(count) * 2)
        let filled = Int(proc_listallpids(&ids, Int32(ids.count * MemoryLayout<pid_t>.size)))
        return ids.prefix(max(filled, 0)).filter { $0 > 1 && groups.contains(getpgid($0)) }.sorted()
    }

    func ownerFaults() -> [String] {
        var owners: [pid_t: Set<ObjectIdentifier>] = [:]
        var faults: [String] = []
        for process in processes() {
            guard let owner = runs.callers.caller(of: process) else {
                faults.append("process \(process) has no owner")
                continue
            }
            owners[getpgid(process), default: []].insert(ObjectIdentifier(owner))
        }
        for (group, held) in owners where held.count > 1 {
            faults.append("process group \(group) has \(held.count) owners")
        }
        return faults.sorted()
    }

    var openCalls: [String] {
        let calls = runs.byID.values.flatMap { run in (run.calls + run.acts).map { "\(run.spot.id) \($0.handler)" } }
        return (calls + runs.acts.map { "\($0.id) \($0.call.handler)" }).sorted()
    }

    func groupsLeft() -> [String] {
        Set(links().map(\.group)).filter { kill(-$0, 0) == 0 }.sorted().map { "process group \($0)" }
    }

    func tokenFaults() -> [String] {
        links().compactMap { link in
            runs.callers.caller(linked: link.token, peer: link.group) == nil ? nil : "the token of process group \(link.group) is still taken"
        }
    }
}
