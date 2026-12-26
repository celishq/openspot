import Foundation

extension SpotRuns {
    public func hasJob(_ id: String) -> Bool {
        jobs[id] != nil
    }

    public func stopJob(of id: String) {
        jobs[id]?.process.endJob()
    }

    func took(job: ScriptProcess, of id: String, stamp: FileStamp?, turn: Int) {
        noteJob(of: id, stamp: stamp, turn: turn)
        guard job.holdsJob, jobs[id]?.process !== job else { return }
        guard byID[id] != nil, stamp == stamps[id], turn > jobs[id]?.turn ?? 0 else { return clock.after(stopPause) { job.endJob() } }
        jobs[id]?.process.endJob()
        jobs[id] = (job, stamp, turn)
        byID[id]?.hasJob = true
    }

    func ended(job: ScriptProcess, of id: String) {
        if let run = byID[id], case let errors = job.lateErrors.trimmingCharacters(in: .whitespacesAndNewlines), !errors.isEmpty {
            keep(lateErrors: errors, of: run.spot)
        }
        guard jobs[id]?.process === job else { return }
        jobs[id] = nil
        byID[id]?.hasJob = false
    }

    func took(late frame: String, of id: String, stamp: FileStamp?, turn: Int) async {
        noteJob(of: id, stamp: stamp, turn: turn)
        guard turn >= newestJobs[id] ?? 0, let run = byID[id] else { return }
        let lines = await intake(frame, of: run.spot)
        guard turn >= newestJobs[id] ?? 0 else { return }
        await run.take(frame, lines)
    }

    private func noteJob(of id: String, stamp: FileStamp?, turn: Int) {
        guard byID[id] != nil, stamp == stamps[id], turn > newestJobs[id] ?? 0 else { return }
        newestJobs[id] = turn
    }

    private func keep(lateErrors errors: String, of spot: Spot) {
        let draft = Timeline.Draft(kind: .text, values: [String(errors.suffix(Timeline.heldText))], title: "\(spot.name) said", icon: "text.alignleft", key: "job errors")
        timeline.add(draft, of: spot.id, at: clock.now()) { [weak self] _ in
            Task { @MainActor in self?.timelineChanged(spot.id, by: nil) }
        }
    }
}
