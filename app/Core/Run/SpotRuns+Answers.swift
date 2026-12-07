import Foundation

extension SpotRuns {
    func ask(_ query: String) {
        let text = query.trimmingCharacters(in: .whitespaces)
        answerWaits = []
        for run in byID.values where run.spot.triggers.search {
            run.answer(text)
        }
        let waits = answerWaits ?? []
        answerWaits = nil
        let deadline = DispatchTime.now() + frameWait
        waits.forEach { $0(deadline) }
    }

    func countWait(until deadline: DispatchTime) {
        guard deadline != frameDeadline else { return }
        frameDeadline = deadline
        frameWaits += 1
        frameWaitSends = inlineSends
    }
}
