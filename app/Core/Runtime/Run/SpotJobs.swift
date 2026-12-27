@MainActor
struct SpotJobs {
    private struct Job {
        let process: ScriptProcess
        let stamp: FileStamp?
        let turn: Int
    }

    private var kept: [String: Job] = [:]
    private var turns: [String: Int] = [:]
    private var newest: [String: Int] = [:]

    subscript(_ id: String) -> ScriptProcess? {
        kept[id]?.process
    }

    mutating func nextTurn(of id: String) -> Int {
        turns[id, default: 0] += 1
        return turns[id, default: 0]
    }

    mutating func note(_ turn: Int, of id: String) {
        newest[id] = max(turn, newest[id] ?? 0)
    }

    func isCurrent(_ turn: Int, of id: String) -> Bool {
        turn >= newest[id] ?? 0
    }

    func isNewer(_ turn: Int, of id: String) -> Bool {
        turn > kept[id]?.turn ?? 0
    }

    mutating func keep(_ process: ScriptProcess, of id: String, stamp: FileStamp?, turn: Int) {
        kept[id]?.process.endJob()
        kept[id] = Job(process: process, stamp: stamp, turn: turn)
    }

    mutating func drop(_ id: String) {
        kept[id] = nil
    }

    mutating func forgetTurns(of id: String) {
        turns[id] = nil
        newest[id] = nil
    }

    func end(_ id: String) {
        kept[id]?.process.endJob()
    }

    func endStale(among ids: [String], stamps: [String: FileStamp]) {
        for (id, job) in kept where job.stamp != stamps[id] || !ids.contains(id) { job.process.endJob() }
    }
}
