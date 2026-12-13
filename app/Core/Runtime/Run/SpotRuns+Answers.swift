import Foundation

extension SpotRuns {
    func ask(_ query: String) {
        let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
        answerWaits = []
        for run in byID.values where run.spot.triggers.search {
            run.answer(text)
        }
        let waits = answerWaits ?? []
        answerWaits = nil
        let deadline = DispatchTime.now() + frameWait
        waits.forEach { $0(deadline) }
    }
}
