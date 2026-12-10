import Foundation

extension SpotRuns {
    public func hasJob(_ id: String) -> Bool {
        jobs[id] != nil
    }

    public func stopJob(of id: String) {
        jobs[id]?.process.endJob()
    }

    func took(job: ScriptProcess, of id: String) {
        guard job.holdsJob, jobs[id]?.process !== job else { return }
        jobs[id]?.process.endJob()
        jobs[id] = (job, stamps[id])
        byID[id]?.hasJob = true
    }

    func ended(job: ScriptProcess, of id: String) {
        guard jobs[id]?.process === job else { return }
        jobs[id] = nil
        byID[id]?.hasJob = false
    }
}
