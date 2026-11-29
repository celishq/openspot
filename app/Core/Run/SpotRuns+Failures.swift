import Foundation

extension SpotRuns {
    func keepFailure(of spot: Spot, _ record: CallLog.Record, _ end: ScriptCall.End) {
        let key = "failure \(record.arguments.joined(separator: " "))"
        let place = "\(spot.id)\n\(key)"
        switch end {
        case .stopped: return
        case .ended:
            if keptFailures[place] != nil { keptFailures[place] = nil }
            return
        case .failed(let error):
            let detail = Self.detail(of: error, errors: record.errors)
            guard keptFailures[place] != detail else { return }
            keptFailures[place] = detail
            var draft = Timeline.Draft(kind: .text, values: [record.text(within: Timeline.heldText)], title: "\(spot.name) failed", icon: "exclamationmark.triangle.fill", detail: detail, key: key)
            draft.tags = [Timeline.failureTag]
            let kept = draft
            let timeline = timeline
            let at = now()
            failureWrites.async { [weak self] in
                guard (try? timeline.add(kept, of: spot.id, at: at)) != nil else { return }
                Task { @MainActor in self?.timelineChanged(spot.id, by: nil) }
            }
        }
    }

    private static func detail(of error: Error, errors: String) -> String {
        let line = errors.split(whereSeparator: \.isNewline).last { !$0.allSatisfy(\.isWhitespace) }.map(String.init)
        switch error as? SpotError {
        case .failed(let code, _, _)?: return line ?? SpotError.failed(code, "").reason
        case let error?: return error.reason
        case nil: return error.localizedDescription
        }
    }
}
