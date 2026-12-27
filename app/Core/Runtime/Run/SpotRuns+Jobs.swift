import Foundation

extension SpotRuns {
    public func hasJob(_ id: String) -> Bool {
        jobs[id] != nil
    }

    public func stopJob(of id: String) {
        jobs.end(id)
    }

    func took(job: ScriptProcess, of id: String, stamp: FileStamp?, turn: Int) {
        noteJob(of: id, stamp: stamp, turn: turn)
        guard job.holdsJob, jobs[id] !== job else { return }
        guard byID[id] != nil, stamp == stamps[id], jobs.isNewer(turn, of: id) else { return clock.after(stopPause) { job.endJob() } }
        jobs.keep(job, of: id, stamp: stamp, turn: turn)
        byID[id]?.hasJob = true
    }

    func ended(job: ScriptProcess, of id: String) {
        if let run = byID[id], case let errors = job.lateErrors.trimmingCharacters(in: .whitespacesAndNewlines), !errors.isEmpty {
            keep(lateErrors: errors, of: run.spot)
        }
        guard jobs[id] === job else { return }
        jobs.drop(id)
        byID[id]?.hasJob = false
    }

    func took(late frame: String, of id: String, stamp: FileStamp?, turn: Int) async {
        noteJob(of: id, stamp: stamp, turn: turn)
        guard jobs.isCurrent(turn, of: id), let run = byID[id] else { return }
        let lines = await intake(frame, of: run.spot)
        guard jobs.isCurrent(turn, of: id) else { return }
        await run.take(frame, lines)
    }

    private func noteJob(of id: String, stamp: FileStamp?, turn: Int) {
        guard byID[id] != nil, stamp == stamps[id] else { return }
        jobs.note(turn, of: id)
    }

    private func keep(lateErrors errors: String, of spot: Spot) {
        let draft = Timeline.Draft(kind: .text, values: [String(errors.suffix(Timeline.heldText))], title: "\(spot.name) said", icon: "text.alignleft", key: "job errors")
        timeline.add(draft, of: spot.id, at: clock.now()) { [weak self] _ in
            Task { @MainActor in self?.timelineChanged(spot.id, by: nil) }
        }
    }
}
